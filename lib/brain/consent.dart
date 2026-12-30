import '../data/castle_memory.dart';
import 'brain.dart';

/// What the member allows to leave this phone for the one who thinks for the companion.
class Consent {
  const Consent(this._kept);

  final Preferences _kept;

  static const _with = '${Preferences.here}agreed_with';
  static const _diary = 'brain_reads_diary';

  /// Whether the member agreed, on this phone, that the talk and what goes with it is sent to [maker]. It holds for the
  /// one agreed to last: another company is someone else, so a change asks again.
  bool given(BrainMaker maker) => _kept[_with] == maker.name;
  Future<void> give(BrainMaker maker) => _kept.set(_with, maker.name);

  /// Whether pages of the diary may be sent too. A backup carries only a no, so it can never open the diary.
  bool get diary => _kept[_diary] != 'no';
  Future<void> setDiary(bool on) => _kept.set(_diary, on ? null : 'no');
}
