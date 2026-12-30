import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../dates.dart';

/// Counts. A tap shows at once and is written right behind it, so a closed app loses nothing.
abstract class DayCounter<T extends Kept> extends ChangeNotifier {
  DayCounter(this.memory, this._shelf, this._days) {
    _shelf.addListener(_readList);
    memory.preferences.addListener(notifyListeners);
    unawaited(_readAll());
  }

  final CastleMemory memory;
  final Shelf<T> _shelf;
  final Shelf<ZikirDay> _days;

  /// The name of the one the member chose; none means the first.
  String? get chosen;

  /// The number of a round; none counts on without an end.
  int? get number;

  /// A first row for the chosen one on [day].
  ZikirDay begin(String day);

  List<T> _list = const [];
  late String _day = dayKey(memory.now());

  /// Today's rows this phone counts in, by what is counted.
  final _mine = <String, ZikirDay>{};

  /// What today's other rows hold, such as those a backup brought.
  final _others = <String, int>{};
  var _ready = false;
  var _gone = false;

  /// False only until the first answer of the memory.
  bool get ready => _ready && _list.isNotEmpty;
  List<T> get list => _list;

  /// The day that is counted on (`YYYY-MM-DD`).
  String get day => _day;

  /// The one that is counted now.
  T get counted => _list.firstWhere((one) => one.uid == chosen, orElse: () => _list.first);
  int get today => (_others[counted.uid] ?? 0) + (_mine[counted.uid]?.count ?? 0);
  int get rounds => _mine[counted.uid]?.rounds ?? 0;

  /// How far this round has come. A number made smaller than that begins the round again.
  int get place {
    final kept = _mine[counted.uid]?.place ?? 0;
    final number = this.number;
    return number != null && kept > number ? 0 : kept;
  }

  /// One more. True when it was the one that reached the number.
  bool count() {
    turnDay();
    final old = _mine[counted.uid] ?? begin(_day);
    final number = this.number;
    final next = number != null && place >= number ? 1 : place + 1;
    final reached = next == number;
    _keep(old.at(count: old.count + 1, rounds: old.rounds + (reached ? 1 : 0), place: next));
    return reached;
  }

  /// Adds [many] at once, for one who counted on beads. Whole rounds in it are rounds, and then the round stands at its
  /// number, finished, as it does after the last tap. The answer takes them back; it does nothing once something else
  /// was counted.
  VoidCallback add(int many) {
    turnDay();
    final old = _mine[counted.uid] ?? begin(_day);
    final number = this.number;
    final from = number != null && place >= number ? 0 : place;
    final total = from + many;
    final rounds = number == null ? 0 : total ~/ number;
    final made = old.at(count: old.count + many, rounds: old.rounds + rounds, place: rounds > 0 ? number! : total);
    _keep(made);
    return () {
      if (!_gone && identical(_mine[made.zikir], made)) _keep(old);
    };
  }

  /// Takes the last one back, within the round.
  void undo() {
    turnDay();
    final from = place;
    if (from == 0) return;
    final old = _mine[counted.uid]!;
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
    final old = _mine[counted.uid];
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
        await _days.put(_unwritten.remove(_unwritten.keys.first)!);
      }
    } finally {
      _writing = null;
    }
  }

  /// Waits until every tap so far is written.
  @visibleForTesting
  Future<void> settled() => _writing ?? Future.value();

  Future<void> _readAll() async {
    for (final row in await _days.all(where: 'day = ?', args: [_day])) {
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
    final list = await _shelf.all();
    if (_gone) return;
    _list = list;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _shelf.removeListener(_readList);
    memory.preferences.removeListener(notifyListeners);
    super.dispose();
  }
}
