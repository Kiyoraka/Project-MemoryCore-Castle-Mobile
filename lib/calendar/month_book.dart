import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../lataif/lataif_counter.dart';
import '../lataif/lataif_day.dart';
import '../qadha/prayer.dart';
import '../qadha/qadha_sums.dart';
import '../zikir/zikir_totals.dart';

/// What the one calendar shows, each in its own colour ([mark], a place in the look's marks).
enum Worship {
  zikir('Zikir', 0),
  qadha('Qadha', 2),
  lataif('Lataif', 1);

  const Worship(this.label, this.mark);

  final String label;
  final int mark;
}

/// What was done on one day.
class WorshipDay {
  const WorshipDay({this.zikir = const [], this.prayers = const [], this.lataif = const [], this.warid = const []});

  final List<({String name, int count})> zikir;
  final List<({Prayer prayer, int minute})> prayers;
  final List<({Latifa latifa, int count})> lataif;
  final List<({Latifa latifa, Warid warid})> warid;

  bool has(Worship kind) => countOf(kind) > 0 || (kind == Worship.lataif && warid.isNotEmpty);

  int countOf(Worship kind) => switch (kind) {
    Worship.zikir => zikir.fold(0, (sum, z) => sum + z.count),
    Worship.qadha => prayers.length,
    Worship.lataif => lataif.fold(0, (sum, l) => sum + l.count),
  };
}

/// One month, read from the memory. Lataif is in it only while the member has it switched on.
class MonthBook {
  const MonthBook._(this.kinds, this._days);

  static Future<MonthBook> read(CastleMemory memory, DateTime month) async {
    final start = '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}-';
    Future<List<T>> of<T extends Kept>(Shelf<T> shelf) => shelf.all(where: 'day LIKE ?', args: ['$start%']);

    final zikir = await memory.zikir.all();
    final zikirDays = _byDay(await of(memory.zikirDays));
    final prayers = QadhaSums(const [], await of(memory.prayersReplaced)).byDay;
    final on = LataifChoices(memory.preferences).on;
    final lataif = on ? await memory.lataif.all() : const <Latifa>[];
    final lataifDays = on ? _byDay(await of(memory.lataifDays)) : const <String, List<LatifaDay>>{};
    final written = on ? await of(memory.warid) : const <Warid>[];
    return MonthBook._(
      [
        for (final kind in Worship.values)
          if (kind != Worship.lataif || on) kind,
      ],
      {
        for (final day in {...zikirDays.keys, ...prayers.keys, ...lataifDays.keys, for (final w in written) w.day})
          day: WorshipDay(
            zikir: ZikirTotals(zikirDays[day] ?? const [], memory.now()).named(zikir),
            prayers: prayers[day] ?? const [],
            lataif: lataifOn(day, lataif, lataifDays[day] ?? const []),
            warid: [
              for (final latifa in lataif)
                for (final w in written)
                  if (w.day == day && w.latifa == latifa.uid) (latifa: latifa, warid: w),
            ],
          ),
      },
    );
  }

  static Map<String, List<T>> _byDay<T extends ZikirDay>(List<T> days) {
    final sorted = <String, List<T>>{};
    for (final day in days) {
      (sorted[day.day] ??= []).add(day);
    }
    return sorted;
  }

  final List<Worship> kinds;
  final Map<String, WorshipDay> _days;

  WorshipDay operator [](String day) => _days[day] ?? const WorshipDay();

  /// How much of [kind] a day has beside the fullest day of the month, from 0 to 1.
  double shareOf(Worship kind, String day) {
    final most = _days.values.fold(0, (most, d) => d.countOf(kind) > most ? d.countOf(kind) : most);
    return most == 0 ? 0 : this[day].countOf(kind) / most;
  }
}
