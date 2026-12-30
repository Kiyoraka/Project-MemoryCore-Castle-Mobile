import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

/// The keys a member may bring. Each is their own, from their own account.
enum KeyName {
  anthropic('Anthropic', 'platform.claude.com'),
  openai('OpenAI', 'platform.openai.com'),
  elevenlabs('ElevenLabs', 'elevenlabs.io'),
  google('Google Maps', 'console.cloud.google.com');

  const KeyName(this.from, this.site);

  final String from;

  /// Where the member makes a key, and cancels one.
  final String site;
}

/// Android's lock. The words go in and come out; what is stored is only the locked box.
class PhoneLock {
  const PhoneLock();

  static const _phone = MethodChannel('castle/vault');

  Future<String> lock(String name, String words) async =>
      (await _phone.invokeMethod<String>('lock', {'name': name, 'words': words}))!;

  /// None when the box was locked on another phone, or its lock is gone.
  Future<String?> open(String name, String locked) async {
    try {
      return await _phone.invokeMethod<String>('open', {'name': name, 'locked': locked});
    } on PlatformException {
      return null;
    }
  }
}

/// The member's keys, locked in the database. Only [read] ever gives one back, to the one place that uses it.
class KeyVault extends ChangeNotifier {
  KeyVault(this._db, this._now, {this.phone = const PhoneLock()});

  final Database _db;
  final DateTime Function() _now;
  final PhoneLock phone;
  final _tails = <KeyName, String>{};
  final _versions = <KeyName, int>{};

  bool has(KeyName name) => _tails.containsKey(name);

  /// The last four characters, for telling one key from another.
  String? tail(KeyName name) => _tails[name];

  /// Another number each time the key is changed, so what was built with the old one knows.
  int version(KeyName name) => _versions[name] ?? 0;

  Future<void> load() async {
    final rows = await _db.query('locked_keys', columns: ['name', 'tail']);
    _tails.clear();
    for (final row in rows) {
      final name = KeyName.values.asNameMap()[row['name']];
      if (name != null) _tails[name] = row['tail']! as String;
    }
    notifyListeners();
  }

  Future<void> save(KeyName name, String key) async {
    final words = key.trim();
    if (words.isEmpty) throw ArgumentError('empty key');
    await _db.insert('locked_keys', {
      'name': name.name,
      'locked': await phone.lock(name.name, words),
      // A very short key would be half told by four characters.
      'tail': words.length < 12 ? '' : words.substring(words.length - 4),
      'edited_at': _now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    _versions[name] = version(name) + 1;
    await load();
  }

  Future<String?> read(KeyName name) async {
    final rows = await _db.query('locked_keys', columns: ['locked'], where: 'name = ?', whereArgs: [name.name]);
    return rows.isEmpty ? null : phone.open(name.name, rows.single['locked']! as String);
  }

  Future<void> remove(KeyName name) async {
    await _db.delete('locked_keys', where: 'name = ?', whereArgs: [name.name]);
    await load();
  }
}
