import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../dates.dart';

enum ZikirLook {
  crystal('Crystal'),
  beads('Beads'),
  quiet('Quiet');

  const ZikirLook(this.label);

  final String label;
}

/// How the member likes the zikir page. Kept with the other small choices.
class ZikirChoices {
  const ZikirChoices(this._kept);

  final Preferences _kept;

  static const defaultNumber = 33;

  /// The most digits a number may have, so it always fits its place.
  static const numberLength = 5;
  static const mostNumber = 99999;

  static const _look = 'zikir_look';
  static const _number = 'zikir_number';
  static const _still = 'zikir_still';
  static const _noArabic = 'zikir_no_arabic';
  static const _chosen = 'zikir_chosen';
  static const _onToday = 'zikir_on_today';

  ZikirLook get look => ZikirLook.values.asNameMap()[_kept[_look]] ?? ZikirLook.crystal;
  Future<void> setLook(ZikirLook look) => _kept.set(_look, look.name);

  /// The number for every zikir that has none of its own.
  int get number => int.tryParse(_kept[_number] ?? '') ?? defaultNumber;
  Future<void> setNumber(int number) => _kept.set(_number, '$number');

  bool get trembles => _kept[_still] != 'yes';
  Future<void> setTrembles(bool on) => _kept.set(_still, on ? null : 'yes');

  bool get arabic => _kept[_noArabic] != 'yes';
  Future<void> setArabic(bool on) => _kept.set(_noArabic, on ? null : 'yes');

  /// Whether Today shows it. Off until the member wants it.
  bool get onToday => _kept[_onToday] == 'yes';
  Future<void> setOnToday(bool on) => _kept.set(_onToday, on ? 'yes' : null);

  String? get chosen => _kept[_chosen];
  Future<void> setChosen(String uid) => _kept.set(_chosen, uid);
}

/// A number for a round as it was typed; none when it is not one.
int? readNumber(String typed) => switch (int.tryParse(typed.trim())) {
  final n? when n > 0 && n <= ZikirChoices.mostNumber => n,
  _ => null,
};

/// Counts. A tap shows at once and is written right behind it, so a closed app loses nothing.
class ZikirCounter extends ChangeNotifier {
  ZikirCounter(this.memory) {
    memory.zikir.addListener(_readList);
    memory.preferences.addListener(notifyListeners);
    unawaited(_readAll());
  }

  final CastleMemory memory;
  late final choices = ZikirChoices(memory.preferences);

  List<Zikir> _list = const [];
  late String _day = dayKey(memory.now());

  /// Today's rows this phone counts in, by zikir.
  final _mine = <String, ZikirDay>{};

  /// What today's other rows hold, such as those a backup brought.
  final _others = <String, int>{};
  var _ready = false;
  var _gone = false;

  /// False only until the first answer of the memory.
  bool get ready => _ready && _list.isNotEmpty;
  List<Zikir> get list => _list;

  Zikir get zikir => _list.firstWhere((z) => z.uid == choices.chosen, orElse: () => _list.first);
  int get number => zikir.target ?? choices.number;
  int get today => (_others[zikir.uid] ?? 0) + (_mine[zikir.uid]?.count ?? 0);
  int get rounds => _mine[zikir.uid]?.rounds ?? 0;

  /// How far this round has come. A number made smaller than that begins the round again.
  int get place {
    final kept = _mine[zikir.uid]?.place ?? 0;
    return kept > number ? 0 : kept;
  }

  /// One more. True when it was the one that reached the number.
  bool count() {
    turnDay();
    final old = _mine[zikir.uid] ?? ZikirDay(zikir: zikir.uid, day: _day);
    final next = place >= number ? 1 : place + 1;
    final reached = next == number;
    _keep(old.at(count: old.count + 1, rounds: old.rounds + (reached ? 1 : 0), place: next));
    return reached;
  }

  /// Takes the last one back, within the round.
  void undo() {
    turnDay();
    final from = place;
    if (from == 0) return;
    final old = _mine[zikir.uid]!;
    _keep(
      old.at(
        count: math.max(0, old.count - 1),
        rounds: from == number ? math.max(0, old.rounds - 1) : old.rounds,
        place: from - 1,
      ),
    );
  }

  /// Begins the round again. What was said today stays counted. The answer puts the round back, unless a new one began.
  VoidCallback startAgain() {
    turnDay();
    final from = place;
    final old = _mine[zikir.uid];
    if (from == 0 || old == null) return () {};
    _keep(old.at(place: 0));
    return () {
      final now = _mine[old.zikir];
      if (!_gone && now?.uid == old.uid && now?.place == 0) _keep(now!.at(place: from));
    };
  }

  /// Begins a new day when midnight has passed.
  void turnDay() {
    final today = dayKey(memory.now());
    if (today == _day) return;
    _day = today;
    _mine.clear();
    _others.clear();
    notifyListeners();
  }

  final _unwritten = <String, ZikirDay>{};
  Future<void>? _writing;

  void _keep(ZikirDay row) {
    _mine[row.zikir] = row;
    _unwritten[row.uid] = row;
    notifyListeners();
    _writing ??= _write();
  }

  /// One write at a time, and only the newest words of each row.
  Future<void> _write() async {
    try {
      while (_unwritten.isNotEmpty) {
        await memory.zikirDays.put(_unwritten.remove(_unwritten.keys.first)!);
      }
    } finally {
      _writing = null;
    }
  }

  /// Waits until every tap so far is written.
  @visibleForTesting
  Future<void> settled() => _writing ?? Future.value();

  Future<void> _readAll() async {
    for (final row in await memory.zikirDays.all(where: 'day = ?', args: [_day])) {
      // Only one row is counted on in; the rest are added to it.
      if (row.here && !_mine.containsKey(row.zikir)) {
        _mine[row.zikir] = row;
      } else {
        _others[row.zikir] = (_others[row.zikir] ?? 0) + row.count;
      }
    }
    _ready = true;
    await _readList();
  }

  Future<void> _readList() async {
    final list = await memory.zikir.all();
    if (_gone) return;
    _list = list;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    memory.zikir.removeListener(_readList);
    memory.preferences.removeListener(notifyListeners);
    super.dispose();
  }
}
