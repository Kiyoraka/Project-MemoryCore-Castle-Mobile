import '../data/kept.dart';
import '../dates.dart';

/// Everything counted so far, added up. It only adds: there is no streak in it and nothing about a day without any.
class ZikirTotals {
  ZikirTotals(List<ZikirDay> days, DateTime now) {
    final day = dayKey(now);
    final monday = dayKey(weekOf(now).first);
    final month = day.substring(0, 7);
    for (final d in days) {
      if (d.count == 0) continue;
      all += d.count;
      if (since == null || d.day.compareTo(since!) < 0) since = d.day;
      if (d.day == day) today += d.count;
      if (d.day.compareTo(monday) >= 0 && d.day.compareTo(day) <= 0) thisWeek += d.count;
      if (d.day.startsWith(month)) thisMonth += d.count;
      byZikir[d.zikir] = (byZikir[d.zikir] ?? 0) + d.count;
    }
  }

  int all = 0;
  int today = 0;
  int thisWeek = 0;
  int thisMonth = 0;

  /// The first day anything was counted; none before that.
  String? since;
  final byZikir = <String, int>{};

  /// Each of [list] that was counted, the most first, and last what belongs to those since removed.
  List<({String name, int count})> named(List<Zikir> list) {
    final names = {for (final z in list) z.uid: z.name};
    var removed = 0;
    final shares = <({String name, int count})>[];
    for (final MapEntry(key: uid, value: count) in byZikir.entries) {
      if (names[uid] case final name?) {
        shares.add((name: name, count: count));
      } else {
        removed += count;
      }
    }
    shares.sort((a, b) => a.count != b.count ? b.count - a.count : a.name.compareTo(b.name));
    return [...shares, if (removed > 0) (name: 'Removed', count: removed)];
  }
}
