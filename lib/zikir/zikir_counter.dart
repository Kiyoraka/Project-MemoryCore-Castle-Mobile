import '../data/castle_memory.dart';
import '../data/kept.dart';
import 'day_counter.dart';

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

/// Counts the zikir the member chose.
class ZikirCounter extends DayCounter<Zikir> {
  ZikirCounter(CastleMemory memory) : super(memory, memory.zikir, memory.zikirDays);

  late final choices = ZikirChoices(memory.preferences);

  Zikir get zikir => counted;

  @override
  String? get chosen => choices.chosen;

  @override
  int get number => zikir.target ?? choices.number;

  @override
  ZikirDay begin(String day) => ZikirDay(zikir: zikir.uid, day: day);
}
