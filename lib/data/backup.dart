import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import 'castle_memory.dart';
import 'kept.dart';
import 'migrations.dart';

/// Something is wrong with a backup file, in words for the member.
class BackupProblem implements Exception {
  const BackupProblem(this.words);

  final String words;

  @override
  String toString() => words;
}

/// What a backup file holds, read and checked but not yet brought back.
class BackupFile {
  BackupFile._(this.madeAt, this._tables);

  final DateTime madeAt;
  final Map<String, List<Cells>> _tables;

  /// How many of a kind it holds, the deleted ones not counted.
  int count(String table) => _tables[table]!.where((row) => row['deleted_at'] == null).length;
}

/// The whole memory in one file, and back. Keys are never in it: only the tables named here are ever written.
class Backup {
  const Backup(this.memory);

  final CastleMemory memory;

  /// Every kind of kept thing, by its own unique name.
  static const keptTables = [
    'chat_lines',
    'diary_pages',
    'reminders',
    'notes',
    'places',
    'zikir',
    'zikir_days',
    'prayers_missed',
    'prayers_replaced',
    'lataif',
    'lataif_days',
    'warid',
  ];
  static const _tables = ['companion', 'preferences', ...keptTables];

  /// Tables that must never leave the phone.
  static const neverSaved = ['locked_keys', 'reports'];

  static const _kind = 'memorycore-castle-mobile-backup';

  static const _damaged = BackupProblem('This file is damaged, or is not a Castle backup. Nothing was changed.');

  String fileName() {
    final now = memory.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'castle-${now.year}-${two(now.month)}-${two(now.day)}.castlebackup';
  }

  Future<Uint8List> write() async {
    final tables = await memory.db.transaction((txn) async {
      return {
        for (final table in _tables)
          // `id` is this phone's own numbering and means nothing on another.
          table: [
            for (final row in await txn.query(table))
              if (!_onlyHere(table, row)) _outside(table, row),
          ],
      };
    });
    final text = jsonEncode({
      'kind': _kind,
      'memory_version': migrations.length,
      'made_at': memory.now().millisecondsSinceEpoch,
      'tables': tables,
    });
    return Uint8List.fromList(gzip.encode(utf8.encode(text)));
  }

  /// A choice that was made for this phone, not for the next one.
  static bool _onlyHere(String table, Cells row) =>
      table == 'preferences' && (row['name']! as String).startsWith(Preferences.here);

  /// A row as it may stand in a file: a position from Google is only lent to this phone, so it stays behind, and so
  /// does the mark that a day of zikir or of the lataif was counted here.
  static Cells _outside(String table, Cells row) => {
    ...row,
    if (table == 'places' && row['google_id'] != null) ...{'latitude': null, 'longitude': null, 'located_at': null},
  }..removeWhere((column, _) => column == 'id' || (table.endsWith('_days') && column == 'here'));

  /// Reads and checks a file. It throws a [BackupProblem] and changes nothing.
  Future<BackupFile> read(Uint8List bytes) async {
    final Object? whole;
    try {
      whole = jsonDecode(utf8.decode(gzip.decode(bytes)));
    } on Exception {
      throw _damaged;
    }
    if (whole is! Map || whole['kind'] != _kind) throw _damaged;
    final version = whole['memory_version'];
    final madeAt = whole['made_at'];
    final tables = whole['tables'];
    if (version is! int || version < 1 || madeAt is! int || tables is! Map) throw _damaged;
    if (version > migrations.length) {
      throw const BackupProblem('This backup is from a newer version of the app. Update the app, then try again.');
    }
    final read = <String, List<Cells>>{};
    for (final table in _tables) {
      final columns = {for (final c in await memory.db.rawQuery('PRAGMA table_info($table)')) c['name']! as String};
      final name = table == 'preferences' ? 'name' : 'uid';
      // An older backup may not know a newer table yet.
      final rows = tables[table] ?? const <Object?>[];
      if (rows is! List) throw _damaged;
      read[table] = [
        for (final row in rows)
          if (row is Map &&
              row[name] is String &&
              row['edited_at'] is int &&
              row.keys.every(columns.contains) &&
              row.values.every((v) => v == null || v is String || v is num))
            row.cast<String, Object?>()
          else
            throw _damaged,
      ];
    }
    return BackupFile._(DateTime.fromMillisecondsSinceEpoch(madeAt), read);
  }

  /// Adds what this phone does not have, and takes the newer words of what it has. Nothing newer here is lost.
  /// All of it is kept, or, if one row is refused, none.
  Future<int> bringBack(BackupFile file) async {
    var changed = 0;
    try {
      await memory.db.transaction((txn) async {
        for (final MapEntry(key: table, value: rows) in file._tables.entries) {
          for (final row in rows) {
            if (!_onlyHere(table, row) && await _take(txn, table, row)) changed++;
          }
        }
      });
    } on DatabaseException {
      throw _damaged;
    }
    await memory.companion.load();
    await memory.preferences.load();
    for (final shelf in [
      memory.chat,
      memory.diary,
      memory.reminders,
      memory.notes,
      memory.places,
      memory.zikir,
      memory.zikirDays,
      memory.prayersMissed,
      memory.prayersReplaced,
      memory.lataif,
      memory.lataifDays,
      memory.warid,
    ]) {
      shelf.changed();
    }
    return changed;
  }

  static Future<bool> _take(Transaction txn, String table, Cells row) async {
    final (where, args) = switch (table) {
      'companion' => ('id = 1', const <Object?>[]),
      'preferences' => ('name = ?', [row['name']]),
      _ => ('uid = ?', [row['uid']]),
    };
    final here = await txn.query(table, columns: ['edited_at'], where: where, whereArgs: args);
    if (here.isEmpty) {
      await txn.insert(table, {...row, if (table == 'companion') 'id': 1});
    } else if ((row['edited_at']! as int) > (here.single['edited_at']! as int)) {
      await txn.update(table, row, where: where, whereArgs: args);
    } else {
      return false;
    }
    return true;
  }
}
