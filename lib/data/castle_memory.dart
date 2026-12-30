import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'kept.dart';
import 'key_vault.dart';
import 'migrations.dart';

/// The phone's own memory: one SQLite file, no server.
class CastleMemory {
  CastleMemory._(this.db, this.now, PhoneLock lock)
    : chat = Shelf(db, now, 'chat_lines', ChatLine.fromRow, wiped: const {'words': ''}, order: 'made_at, id'),
      diary = Shelf(
        db,
        now,
        'diary_pages',
        DiaryPage.fromRow,
        wiped: const {'title': '', 'words': ''},
        order: 'day DESC, made_at DESC, id DESC',
      ),
      reminders = Shelf(
        db,
        now,
        'reminders',
        Reminder.fromRow,
        wiped: const {'words': '', 'due_minute': null, 'due_day': null},
        order: 'due_day IS NULL, due_day, due_minute IS NULL, due_minute, id',
      ),
      notes = Shelf(db, now, 'notes', Note.fromRow, wiped: const {'words': ''}, order: 'edited_at DESC, id DESC'),
      places = Shelf(
        db,
        now,
        'places',
        Place.fromRow,
        wiped: const {'name': '', 'google_id': null, 'latitude': null, 'longitude': null, 'located_at': null},
        order: 'name COLLATE NOCASE, id',
      ),
      zikir = Shelf(
        db,
        now,
        'zikir',
        Zikir.fromRow,
        wiped: const {'name': '', 'meaning': '', 'arabic': '', 'target': null},
        order: 'position, id',
      ),
      zikirDays = Shelf(
        db,
        now,
        'zikir_days',
        ZikirDay.fromRow,
        wiped: const {'count': 0, 'rounds': 0, 'place': 0},
        order: 'day, id',
      ),
      prayersMissed = Shelf(
        db,
        now,
        'prayers_missed',
        MissedPrayers.fromRow,
        wiped: const {'count': 0},
        order: 'made_at DESC, id DESC',
      ),
      prayersReplaced = Shelf(
        db,
        now,
        'prayers_replaced',
        ReplacedPrayer.fromRow,
        wiped: const {'minute': 0},
        order: 'day, minute, id',
      ),
      lataif = Shelf(
        db,
        now,
        'lataif',
        Latifa.fromRow,
        wiped: const {'name': '', 'colour': null, 'target': null},
        order: 'position, id',
      ),
      lataifDays = Shelf(
        db,
        now,
        'lataif_days',
        LatifaDay.fromRow,
        wiped: const {'count': 0, 'rounds': 0, 'place': 0},
        order: 'day, id',
      ),
      warid = Shelf(
        db,
        now,
        'warid',
        Warid.fromRow,
        wiped: const {'words': ''},
        order: 'day DESC, made_at DESC, id DESC',
      ),
      companion = CompanionCard(db, now),
      preferences = Preferences(db, now),
      keys = KeyVault(db, now, phone: lock);

  static const fileName = 'castle.sqlite';

  final Database db;
  final DateTime Function() now;

  final Shelf<ChatLine> chat;
  final Shelf<DiaryPage> diary;
  final Shelf<Reminder> reminders;
  final Shelf<Note> notes;
  final Shelf<Place> places;
  final Shelf<Zikir> zikir;
  final Shelf<ZikirDay> zikirDays;
  final Shelf<MissedPrayers> prayersMissed;
  final Shelf<ReplacedPrayer> prayersReplaced;
  final Shelf<Latifa> lataif;
  final Shelf<LatifaDay> lataifDays;
  final Shelf<Warid> warid;
  final CompanionCard companion;
  final Preferences preferences;
  final KeyVault keys;

  static Future<CastleMemory> open({
    DatabaseFactory? factory,
    String? path,
    bool single = true,
    DateTime Function()? now,
    PhoneLock lock = const PhoneLock(),
  }) async {
    final from = factory ?? databaseFactory;
    final db = await from.openDatabase(
      path ?? p.join(await from.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(
        version: migrations.length,
        singleInstance: single,
        onCreate: (db, version) => _migrate(db, 0, version),
        onUpgrade: _migrate,
        // An older app must not write into a newer memory.
        onDowngrade: (_, from, to) => throw StateError('This memory is from a newer version of the app ($from > $to).'),
      ),
    );
    final memory = CastleMemory._(db, now ?? DateTime.now, lock);
    await memory.companion.load();
    await memory.preferences.load();
    await memory.keys.load();
    await memory.forgetOldPositions();
    return memory;
  }

  /// Runs inside sqflite's own transaction: every step of an upgrade is kept, or none.
  static Future<void> _migrate(Database db, int from, int to) async {
    for (var version = from; version < to; version++) {
      for (final step in migrations[version]) {
        await db.execute(step);
      }
    }
  }

  /// How long a position that came from Google may stay. Google allows 30 days.
  static const googlePositionLife = Duration(days: 29);

  /// Forgets the positions Google no longer lets the phone keep. The place stays, and is asked for again on the map.
  /// This is not an edit: the member changed nothing.
  Future<void> forgetOldPositions() async {
    final old = now().subtract(googlePositionLife).millisecondsSinceEpoch;
    final changed = await db.update(
      'places',
      {'latitude': null, 'longitude': null, 'located_at': null},
      where: 'google_id IS NOT NULL AND latitude IS NOT NULL AND (located_at IS NULL OR located_at < ?)',
      whereArgs: [old],
    );
    if (changed > 0) places.changed();
  }

  /// Keeps a position Google just gave for a place already here.
  Future<void> located(String uid, double latitude, double longitude) async {
    await db.update(
      'places',
      {'latitude': latitude, 'longitude': longitude, 'located_at': now().millisecondsSinceEpoch},
      where: 'uid = ? AND google_id IS NOT NULL AND deleted_at IS NULL',
      whereArgs: [uid],
    );
    places.changed();
  }

  Future<void> close() => db.close();
}

/// One kind of kept thing. It tells its listeners after every change.
class Shelf<T extends Kept> extends ChangeNotifier {
  Shelf(this._db, this._now, this.table, this._read, {required this._wiped, required this._order});

  final Database _db;
  final DateTime Function() _now;
  final String table;
  final T Function(Cells) _read;
  final Cells _wiped;
  final String _order;

  Future<List<T>> all({String? where, List<Object?>? args, int? limit, String? order}) async {
    final rows = await _db.query(
      table,
      where: where == null ? 'deleted_at IS NULL' : 'deleted_at IS NULL AND ($where)',
      whereArgs: args,
      orderBy: order ?? _order,
      limit: limit,
    );
    return [for (final row in rows) _read(row)];
  }

  /// Those with [words] in one of [columns], as typed: `%` and `_` are only letters here.
  Future<List<T>> search(String words, List<String> columns) {
    final like = '%${words.trim().replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}')}%';
    return all(where: columns.map((c) => "$c LIKE ? ESCAPE '\\'").join(' OR '), args: [for (final _ in columns) like]);
  }

  /// Keeps a new thing, or the new words of one already here. Keeping a deleted one brings it back.
  Future<T> put(T item) async {
    final kept = await _db.transaction((txn) async {
      final old = await txn.query(table, where: 'uid = ?', whereArgs: [item.uid]);
      final row = {...item.toRow(), 'edited_at': _nextEdit(old), 'deleted_at': null};
      if (old.isEmpty) {
        await txn.insert(table, {'uid': item.uid, 'made_at': _now().millisecondsSinceEpoch, ...row});
      } else {
        await txn.update(table, row, where: 'uid = ?', whereArgs: [item.uid]);
      }
      return (await txn.query(table, where: 'uid = ?', whereArgs: [item.uid])).single;
    });
    notifyListeners();
    return _read(kept);
  }

  /// The words go; the name and the moment stay.
  Future<void> remove(String uid) async {
    await _db.transaction((txn) async {
      final old = await txn.query(table, where: 'uid = ? AND deleted_at IS NULL', whereArgs: [uid]);
      if (old.isEmpty) return;
      final at = _nextEdit(old);
      await txn.update(table, {..._wiped, 'edited_at': at, 'deleted_at': at}, where: 'uid = ?', whereArgs: [uid]);
    });
    notifyListeners();
  }

  /// Says that rows changed by another road, such as a backup brought back.
  void changed() => notifyListeners();

  /// Always later than the last edit, even when the phone's clock was turned back.
  int _nextEdit(List<Cells> old) {
    final now = _now().millisecondsSinceEpoch;
    if (old.isEmpty) return now;
    final last = old.single['edited_at']! as int;
    return now > last ? now : last + 1;
  }
}

/// The companion's name and character, held in hand because every screen says them.
class CompanionCard extends ChangeNotifier {
  CompanionCard(this._db, this._now);

  final Database _db;
  final DateTime Function() _now;

  Companion? _value;

  /// None until the first opening is done.
  Companion? get value => _value;

  Future<void> load() async {
    final rows = await _db.query('companion');
    _value = rows.isEmpty ? null : Companion.fromRow(rows.single);
    notifyListeners();
  }

  Future<void> save(Companion card) async {
    final at = _now().millisecondsSinceEpoch;
    final row = {'name': card.name, 'member_name': card.memberName, 'character': card.character, 'edited_at': at};
    final changed = await _db.update('companion', row);
    if (changed == 0) await _db.insert('companion', {'id': 1, 'uid': newUid(), 'made_at': at, ...row});
    await load();
  }
}

/// Small choices: the voice, the model, the last place on the map. Never a key.
class Preferences extends ChangeNotifier {
  Preferences(this._db, this._now);

  final Database _db;
  final DateTime Function() _now;
  final _values = <String, String>{};

  /// How the name of a choice begins that holds for this phone only. Such a choice is in no backup.
  static const here = 'here_';

  String? operator [](String name) => _values[name];

  Future<void> load() async {
    _values
      ..clear()
      ..addEntries([
        for (final row in await _db.query('preferences')) MapEntry(row['name']! as String, row['value']! as String),
      ]);
    notifyListeners();
  }

  Future<void> set(String name, String? value) async {
    if (value == null) {
      await _db.delete('preferences', where: 'name = ?', whereArgs: [name]);
      _values.remove(name);
    } else {
      await _db.insert('preferences', {
        'name': name,
        'value': value,
        'edited_at': _now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      _values[name] = value;
    }
    notifyListeners();
  }
}
