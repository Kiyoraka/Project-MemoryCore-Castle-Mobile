import 'dart:io';

import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/data/migrations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late CastleMemory memory;
  var clock = DateTime(2026, 12, 30, 13);

  Future<CastleMemory> open(String path) =>
      CastleMemory.open(factory: databaseFactoryFfiNoIsolate, path: path, now: () => clock);

  setUp(() async {
    clock = DateTime(2026, 12, 30, 13);
    memory = await open(inMemoryDatabasePath);
  });
  tearDown(() => memory.close());

  Future<Cells> raw(String table, String uid) async =>
      (await memory.db.query(table, where: 'uid = ?', whereArgs: [uid])).single;

  test('a uid is a version 4 UUID and never the same twice', () {
    final uids = {for (var i = 0; i < 2000; i++) newUid()};
    expect(uids, hasLength(2000));
    final shape = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    expect(uids.every(shape.hasMatch), isTrue);
  });

  test('every kept table has the unique name, the edited time and the remembered delete', () async {
    for (final table in ['chat_lines', 'diary_pages', 'reminders', 'notes', 'places']) {
      final columns = {for (final c in await memory.db.rawQuery('PRAGMA table_info($table)')) c['name']};
      expect(columns, containsAll(['uid', 'made_at', 'edited_at', 'deleted_at']), reason: table);
    }
    expect(await memory.db.getVersion(), migrations.length);
  });

  test('new words keep the name and move the edited time', () async {
    final note = await memory.notes.put(Note(words: 'Milk'));
    final before = await raw('notes', note.uid);
    clock = clock.add(const Duration(minutes: 5));
    final again = await memory.notes.put(Note(uid: note.uid, words: 'Milk, eggs'));
    final after = await raw('notes', note.uid);
    expect((again.id, again.words), (note.id, 'Milk, eggs'));
    expect(after['made_at'], before['made_at']);
    expect(after['edited_at'], greaterThan(before['edited_at']! as int));
    expect(await memory.notes.all(), hasLength(1));
  });

  test('an edit is always later than the last, even when the clock is turned back', () async {
    final note = await memory.notes.put(Note(words: 'one'));
    final first = (await raw('notes', note.uid))['edited_at']! as int;
    clock = clock.subtract(const Duration(days: 2));
    await memory.notes.put(Note(uid: note.uid, words: 'two'));
    expect((await raw('notes', note.uid))['edited_at'], first + 1);
  });

  test('a delete takes the words, remembers the name, and can be taken back', () async {
    final page = await memory.diary.put(DiaryPage(day: '2026-12-29', title: 'The lake', words: 'A quiet evening.'));
    await memory.diary.remove(page.uid);
    expect(await memory.diary.all(), isEmpty);
    final row = await raw('diary_pages', page.uid);
    expect((row['title'], row['words']), ('', ''));
    expect(row['deleted_at'], isNotNull);

    final back = await memory.diary.put(page);
    expect((back.uid, back.words), (page.uid, 'A quiet evening.'));
    expect((await raw('diary_pages', page.uid))['deleted_at'], isNull);
  });

  test('every kind can be kept, read and deleted', () async {
    await memory.chat.put(ChatLine(fromMember: false, words: 'Hello', cutShort: true));
    await memory.reminders.put(Reminder(words: 'Pay rent', dueDay: '2026-12-31', dueMinute: 570));
    await memory.places.put(Place(name: 'Office', address: 'Main road', latitude: 3.1, longitude: 101.6));
    final line = (await memory.chat.all()).single;
    final reminder = (await memory.reminders.all()).single;
    final place = (await memory.places.all()).single;
    expect((line.fromMember, line.words, line.cutShort), (false, 'Hello', true));
    expect(reminder.ringsAt, DateTime(2026, 12, 31, 9, 30));
    expect((place.latitude, place.longitude), (3.1, 101.6));
    await memory.chat.remove(line.uid);
    await memory.reminders.remove(reminder.uid);
    await memory.places.remove(place.uid);
    expect([await memory.chat.all(), await memory.reminders.all(), await memory.places.all()], everyElement(isEmpty));
  });

  test('reminders come by day and hour, the ones without a day last', () async {
    for (final (words, day, minute) in [
      ('someday', null, null),
      ('tomorrow', '2026-12-31', null),
      ('evening', '2026-12-30', 1200),
      ('morning', '2026-12-30', 480),
    ]) {
      await memory.reminders.put(Reminder(words: words, dueDay: day, dueMinute: minute));
    }
    expect([for (final r in await memory.reminders.all()) r.words], ['morning', 'evening', 'tomorrow', 'someday']);
  });

  test('search takes signs as letters', () async {
    await memory.notes.put(Note(words: '50% off'));
    await memory.notes.put(Note(words: '500 steps'));
    await memory.notes.put(Note(words: r'a\b_c'));
    expect(
      [
        for (final n in await memory.notes.search('0%', ['words'])) n.words,
      ],
      ['50% off'],
    );
    expect(await memory.notes.search('b_c', ['words']), hasLength(1));
    expect(await memory.notes.search(r'a\b', ['words']), hasLength(1));
    expect(await memory.notes.search('OFF', ['words']), hasLength(1));
  });

  test('a shelf tells its listeners', () async {
    var told = 0;
    memory.notes.addListener(() => told++);
    final note = await memory.notes.put(Note(words: 'x'));
    await memory.notes.remove(note.uid);
    expect(told, 2);
  });

  test('the companion and the choices are still there after a restart', () async {
    final folder = Directory.systemTemp.createTempSync('castle_memory');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/castle.sqlite';
    final first = await open(path);
    expect(first.companion.value, isNull);
    await first.companion.save(const Companion(name: 'Nova', memberName: 'Sam', character: 'Calm'));
    await first.companion.save(const Companion(name: 'Nova', memberName: 'Sam', character: 'Calm and funny'));
    await first.preferences.set('voice', 'abc');
    await first.preferences.set('model', 'x');
    await first.preferences.set('model', null);
    await first.close();

    final second = await open(path);
    expect(second.companion.value!.character, 'Calm and funny');
    expect((second.preferences['voice'], second.preferences['model']), ('abc', null));
    await second.db.setVersion(migrations.length + 1);
    await second.close();
    await expectLater(open(path), throwsStateError);
  });
}
