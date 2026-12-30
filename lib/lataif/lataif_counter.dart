import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../zikir/day_counter.dart';

/// Whether Lataif is on, and how the member likes it. Kept with the other small choices.
class LataifChoices {
  const LataifChoices(this._kept);

  final Preferences _kept;

  static const _on = '${Preferences.here}lataif_on';
  static const _still = 'lataif_still';
  static const _chosen = 'lataif_chosen';

  /// Whether the member accepted the warning on this phone. A backup does not carry it, so another phone asks again.
  bool get on => _kept[_on] == 'yes';
  Future<void> setOn(bool on) => _kept.set(_on, on ? 'yes' : null);

  bool get trembles => _kept[_still] != 'yes';
  Future<void> setTrembles(bool on) => _kept.set(_still, on ? null : 'yes');

  String? get chosen => _kept[_chosen];
  Future<void> setChosen(String uid) => _kept.set(_chosen, uid);
}

/// Counts the latifa the member chose. One with no number is counted on without an end.
class LataifCounter extends DayCounter<Latifa> {
  LataifCounter(CastleMemory memory) : super(memory, memory.lataif, memory.lataifDays);

  late final choices = LataifChoices(memory.preferences);

  Latifa get latifa => counted;

  @override
  String? get chosen => choices.chosen;

  @override
  int? get number => latifa.target;

  @override
  LatifaDay begin(String day) => LatifaDay(latifa: latifa.uid, day: day);
}
