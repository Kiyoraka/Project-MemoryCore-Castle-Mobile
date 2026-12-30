import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:castlemobile/data/backup.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/data/key_vault.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Uint8List _pack(Object? whole) => Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(whole))));
Map<String, dynamic> _unpack(Uint8List bytes) => jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;

void main() {
  late CastleMemory old;
  late CastleMemory fresh;
  var clock = testNow;

  setUp(() async {
    clock = testNow;
    old = await emptyMemory(now: () => clock);
    fresh = await emptyMemory(now: () => clock);
    await old.companion.save(const Companion(name: 'Nova', memberName: 'Sam', character: 'Calm'));
    await old.preferences.set('voice', 'abc');
    await old.chat.put(ChatLine(fromMember: true, words: 'Hello, 世界 🌙', cutShort: true));
    await old.diary.put(DiaryPage(day: '2026-12-29', title: 'The lake', words: 'Quiet.\nVery quiet.'));
    await old.reminders.put(Reminder(words: 'Pay rent', dueDay: '2026-12-31', dueMinute: 600));
    await old.notes.put(Note(words: 'Milk'));
    await old.places.put(Place(name: 'Office', latitude: 3.139, longitude: 101.6869));
    final gone = await old.notes.put(Note(words: 'deleted words'));
    await old.notes.remove(gone.uid);
  });
  tearDown(() async {
    await old.close();
    await fresh.close();
  });

  Future<Map<String, List<Cells>>> rows(CastleMemory memory) async => {
    for (final table in ['companion', 'preferences', ...Backup.keptTables])
      table: [
        for (final row in await memory.db.query(table)) {...row}..remove('id'),
      ],
  };

  Future<int> carry(CastleMemory from, CastleMemory to) async {
    final backup = Backup(to);
    return backup.bringBack(await backup.read(await Backup(from).write()));
  }

  test('a clean phone gets every row, exactly', () async {
    expect(await carry(old, fresh), 8);
    expect(await rows(fresh), await rows(old));
    expect(fresh.companion.value!.name, 'Nova');
    expect(fresh.preferences['voice'], 'abc');
    expect(await carry(old, fresh), 0, reason: 'a second time changes nothing');
  });

  test('a deleted thing stays deleted, and its words are in no file', () async {
    expect(utf8.decode(gzip.decode(await Backup(old).write())), isNot(contains('deleted words')));
    await carry(old, fresh);
    expect([for (final n in await fresh.notes.all()) n.words], ['Milk']);
  });

  test('the newer words win, whichever side has them', () async {
    await carry(old, fresh);
    final note = (await old.notes.all()).single;
    final page = (await old.diary.all()).single;
    clock = clock.add(const Duration(hours: 1));
    await fresh.notes.put(Note(uid: note.uid, words: 'newer here'));
    await old.diary.put(DiaryPage(uid: page.uid, day: page.day, title: 'newer in the file', words: ''));
    await fresh.notes.put(Note(words: 'only here'));
    await carry(old, fresh);
    expect({for (final n in await fresh.notes.all()) n.words}, {'newer here', 'only here'});
    expect((await fresh.diary.all()).single.title, 'newer in the file');
  });

  test('every table is either saved or named as never saved', () async {
    final all = {
      for (final t in await old.db.query('sqlite_master', where: "type = 'table' AND name NOT LIKE 'sqlite_%'"))
        if (t['name'] != 'android_metadata') t['name']! as String,
    };
    final saved = (_unpack(await Backup(old).write())['tables'] as Map<String, dynamic>).keys.toSet();
    expect(saved.union({...Backup.neverSaved}), all);
    expect(saved.intersection({...Backup.neverSaved}), isEmpty);
  });

  test('no key and no position lent by Google is ever in a file', () async {
    await old.keys.save(KeyName.anthropic, 'sk-secret-words-1234');
    await old.places.put(Place(name: 'Cafe', googleId: 'g1', latitude: 1.5, longitude: 2.5, locatedAt: testNow));
    final text = utf8.decode(gzip.decode(await Backup(old).write()));
    expect(text, isNot(contains('secret')));
    expect(text, isNot(contains('1234')));
    expect(text, isNot(contains('box-')));
    expect(text, isNot(contains('2.5')));
    await carry(old, fresh);
    final cafe = (await fresh.places.all()).firstWhere((p) => p.name == 'Cafe');
    expect((cafe.googleId, cafe.latitude), ('g1', null));
    expect(fresh.keys.has(KeyName.anthropic), isFalse);
  });

  test('a file that is not right is refused and changes nothing', () async {
    final backup = Backup(fresh);
    final before = await rows(fresh);
    final good = _unpack(await Backup(old).write());
    Map<String, dynamic> spoil(void Function(Map<String, dynamic>) how) {
      final copy = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      how(copy);
      return copy;
    }

    final bad = {
      'empty': Uint8List(0),
      'a picture': Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]),
      'cut in half': (await Backup(old).write()).sublist(0, 100),
      'another kind': _pack({'kind': 'x'}),
      'a list': _pack([1, 2]),
      'an unknown column': _pack(spoil((g) => g['tables']['notes'][0]['x; DROP TABLE notes'] = 1)),
      'no name': _pack(spoil((g) => (g['tables']['notes'][0] as Map).remove('uid'))),
      'a nested value': _pack(spoil((g) => g['tables']['notes'][0]['words'] = {'a': 1})),
    };
    for (final MapEntry(key: what, value: bytes) in bad.entries) {
      await expectLater(backup.read(bytes), throwsA(isA<BackupProblem>()), reason: what);
    }
    // Shaped well, but the database itself refuses the last row: the first ones must not stay either.
    final half = await backup.read(_pack(spoil((g) => g['tables']['places'][0]['latitude'] = null)));
    await expectLater(backup.bringBack(half), throwsA(isA<BackupProblem>()));
    expect(await rows(fresh), before);

    final newer = _pack(spoil((g) => g['memory_version'] = 999));
    await expectLater(
      backup.read(newer),
      throwsA(isA<BackupProblem>().having((e) => e.words, 'words', contains('newer version'))),
    );
  });
}
