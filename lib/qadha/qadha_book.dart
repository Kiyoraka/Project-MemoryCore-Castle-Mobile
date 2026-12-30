import 'dart:async';

import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../dates.dart';
import 'prayer.dart';
import 'qadha_sums.dart';

/// How the member likes the Qadha page. Kept with the other small choices.
class QadhaChoices {
  const QadhaChoices(this._kept);

  final Preferences _kept;

  static const _onToday = 'qadha_on_today';

  /// Whether Today shows it. Off until the member wants it.
  bool get onToday => _kept[_onToday] == 'yes';
  Future<void> setOnToday(bool on) => _kept.set(_onToday, on ? 'yes' : null);
}

/// Writes what was missed and what was replaced.
class QadhaBook {
  QadhaBook(this.memory);

  final CastleMemory memory;

  /// Keeps what was entered together.
  Future<void> add(List<MissedPrayers> entries) async {
    // The newest stands first in the list, so the first prayer of the day is written last.
    for (final entry in entries.reversed) {
      await memory.prayersMissed.put(entry);
    }
  }

  Future<void> _last = Future.value();

  /// Records one as replaced now. None when nothing of it is left. One at a time, each looking at what the one before
  /// it left, so quick taps never record more than there is.
  Future<ReplacedPrayer?> replace(Prayer prayer) {
    final made = _last.then((_) => _replace(prayer));
    _last = made.then((_) {}, onError: (_) {});
    return made;
  }

  Future<ReplacedPrayer?> _replace(Prayer prayer) async {
    final sums = QadhaSums(await memory.prayersMissed.all(), await memory.prayersReplaced.all());
    if (sums.leftOf(prayer) == 0) return null;
    final now = memory.now();
    return memory.prayersReplaced.put(
      ReplacedPrayer(prayer: prayer, day: dayKey(now), minute: now.hour * 60 + now.minute),
    );
  }
}
