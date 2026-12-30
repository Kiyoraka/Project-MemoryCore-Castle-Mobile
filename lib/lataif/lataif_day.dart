import '../data/kept.dart';

/// What was counted on one [day] (`YYYY-MM-DD`), in the order of [list]. One that was not counted is left out.
List<({Latifa latifa, int count})> lataifOn(String day, List<Latifa> list, List<LatifaDay> days) {
  final counts = <String, int>{};
  for (final d in days) {
    if (d.day == day) counts[d.latifa] = (counts[d.latifa] ?? 0) + d.count;
  }
  return [
    for (final latifa in list)
      if (counts[latifa.uid] case final count? when count > 0) (latifa: latifa, count: count),
  ];
}
