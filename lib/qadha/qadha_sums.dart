import 'dart:math' as math;

import '../data/kept.dart';
import 'prayer.dart';

/// How many days there are from one to another, both included. Counted on the calendar, so a day that is an hour
/// shorter or longer is still one day.
int daysFromTo(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays + 1;

/// What was missed, what was replaced and what is left, of each prayer and in all.
class QadhaSums {
  QadhaSums(List<MissedPrayers> missed, List<ReplacedPrayer> replaced) {
    for (final m in missed) {
      _missed[m.prayer] = missedOf(m.prayer) + m.count;
    }
    for (final r in replaced) {
      _replaced[r.prayer] = (_replaced[r.prayer] ?? 0) + 1;
      (byDay[r.day] ??= []).add((prayer: r.prayer, minute: r.minute));
    }
    for (final day in byDay.values) {
      day.sort((a, b) => a.minute != b.minute ? a.minute - b.minute : a.prayer.index - b.prayer.index);
    }
  }

  final _missed = <Prayer, int>{};
  final _replaced = <Prayer, int>{};

  /// The prayers replaced on a day (`YYYY-MM-DD`) and the minute after midnight of each, the earliest first.
  final byDay = <String, List<({Prayer prayer, int minute})>>{};

  int missedOf(Prayer prayer) => _missed[prayer] ?? 0;

  /// Never more than was missed: an entry may be removed after some of it was replaced.
  int replacedOf(Prayer prayer) => math.min(_replaced[prayer] ?? 0, missedOf(prayer));

  int leftOf(Prayer prayer) => missedOf(prayer) - replacedOf(prayer);

  int get missed => _all(missedOf);
  int get replaced => _all(replacedOf);
  int get left => _all(leftOf);

  static int _all(int Function(Prayer prayer) of) => Prayer.values.fold(0, (sum, prayer) => sum + of(prayer));
}
