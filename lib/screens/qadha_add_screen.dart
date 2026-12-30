import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../numbers.dart';
import '../qadha/prayer.dart';
import '../qadha/prayer_card.dart';
import '../qadha/qadha_book.dart';
import '../qadha/qadha_sums.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';

/// Asks what was missed, and keeps it.
Future<void> openAddMissed(BuildContext context) async {
  final memory = MemoryScope.of(context);
  final entries = await Navigator.push(
    context,
    MaterialPageRoute<List<MissedPrayers>>(builder: (_) => const QadhaAddScreen()),
  );
  if (entries == null) return;
  await QadhaBook(memory).add(entries);
  if (!context.mounted) return;
  sayLine(
    context,
    'Added.',
    action: 'Undo',
    onAction: () async {
      for (final entry in entries) {
        await memory.prayersMissed.remove(entry.uid);
      }
    },
  );
}

const _most = 99999;

/// The prayers of one day, or how many of each over a longer time.
class QadhaAddScreen extends StatefulWidget {
  const QadhaAddScreen({super.key});

  @override
  State<QadhaAddScreen> createState() => _QadhaAddScreenState();
}

class _QadhaAddScreenState extends State<QadhaAddScreen> {
  var _longer = false;

  late DateTime _day = _today;
  final _ticked = <Prayer>{};

  DateTime? _from;
  DateTime? _to;
  final _numbers = <Prayer, int>{};

  var _given = false;

  DateTime get _today => DateUtils.dateOnly(MemoryScope.of(context).now());

  Future<DateTime?> _pick(DateTime at, {DateTime? first, DateTime? last}) => showDatePicker(
    context: context,
    initialDate: at,
    firstDate: first ?? DateTime(_today.year - 100),
    lastDate: last ?? _today,
  );

  void _step(int days) => setState(() => _day = DateTime(_day.year, _day.month, _day.day + days));

  Future<void> _pickDay() async {
    final day = await _pick(_day);
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _pickFrom() async {
    final day = await _pick(_from ?? _to ?? _today, last: _to);
    if (day != null && mounted) _between(day, _to);
  }

  Future<void> _pickTo() async {
    final day = await _pick(_to ?? _today, first: _from);
    if (day != null && mounted) _between(_from, day);
  }

  /// New days fill the five numbers again.
  void _between(DateTime? from, DateTime? to) {
    if (from == _from && to == _to) return;
    setState(() {
      _from = from;
      _to = to;
      if (from == null || to == null) return;
      final days = daysFromTo(from, to);
      for (final prayer in Prayer.values) {
        _numbers[prayer] = days;
      }
    });
  }

  Future<void> _type(Prayer prayer) async {
    final number = await showCastleSheet<int>(context, (_) => _NumberForm(prayer, _numbers[prayer]!));
    if (number != null && mounted) setState(() => _numbers[prayer] = number);
  }

  void _give(List<MissedPrayers> entries) {
    if (_given) return;
    _given = true;
    Navigator.pop(context, entries);
  }

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'Add missed prayers',
    body: ShelfBuilder<MissedPrayers>(
      shelf: MemoryScope.of(context).prayersMissed,
      question: (shelf) => shelf.all(where: 'from_day = to_day'),
      builder: (context, single) {
        if (single == null) return const SizedBox.shrink();
        Set<Prayer> addedOn(DateTime day) => {
          for (final m in single)
            if (m.fromDay == dayKey(day)) m.prayer,
        };
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _TwoWays(longer: _longer, onChanged: (longer) => setState(() => _longer = longer)),
            const SizedBox(height: 16),
            if (_longer) ..._longerTime(addedOn) else ..._oneDay(addedOn(_day)),
          ],
        );
      },
    ),
  );

  List<Widget> _oneDay(Set<Prayer> added) {
    final day = dayKey(_day);
    final entries = [
      for (final prayer in Prayer.values)
        if (_ticked.contains(prayer) && !added.contains(prayer))
          MissedPrayers(prayer: prayer, count: 1, fromDay: day, toDay: day),
    ];
    return [
      _DayCard(day: _day, today: _today, onStep: _step, onPick: _pickDay),
      const _Words('Which did you miss?'),
      PrayerCard(
        rows: [
          for (final prayer in Prayer.values)
            _TickRow(
              prayer: prayer,
              ticked: _ticked.contains(prayer),
              added: added.contains(prayer),
              onChanged: (on) => setState(() => on ? _ticked.add(prayer) : _ticked.remove(prayer)),
            ),
        ],
      ),
      const SizedBox(height: 16),
      _AddButton(entries: entries, onAdd: _give),
    ];
  }

  List<Widget> _longerTime(Set<Prayer> Function(DateTime day) addedOn) {
    final (from, to) = (_from, _to);
    final days = [
      PrayerCard(
        rows: [
          _DateRow(label: 'From', day: from, onTap: _pickFrom),
          _DateRow(label: 'To', day: to, onTap: _pickTo),
        ],
      ),
    ];
    if (from == null || to == null) return [...days, const _Words('Choose the first and the last day.')];
    final count = daysFromTo(from, to);
    // A time of one day is that single day, so what was entered for it is not entered again.
    final added = count == 1 ? addedOn(from) : const <Prayer>{};
    return [
      ...days,
      _Words(
        '${count == 1 ? '1 day' : '${grouped(count)} days'}. '
        'Change any number, for the ones you did pray or the days that do not count.',
      ),
      PrayerCard(
        rows: [
          for (final prayer in Prayer.values)
            if (added.contains(prayer))
              _TickRow(prayer: prayer, ticked: true, added: true, onChanged: (_) {})
            else
              _NumberRow(
                prayer: prayer,
                number: _numbers[prayer]!,
                onChanged: (number) => setState(() => _numbers[prayer] = number),
                onType: () => _type(prayer),
              ),
        ],
      ),
      const SizedBox(height: 16),
      _AddButton(
        entries: [
          for (final prayer in Prayer.values)
            if (_numbers[prayer]! > 0 && !added.contains(prayer))
              MissedPrayers(prayer: prayer, count: _numbers[prayer]!, fromDay: dayKey(from), toDay: dayKey(to)),
        ],
        onAdd: _give,
      ),
    ];
  }
}

/// Says how many will be added. It rests while there is nothing to add.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.entries, required this.onAdd});

  final List<MissedPrayers> entries;
  final void Function(List<MissedPrayers> entries) onAdd;

  @override
  Widget build(BuildContext context) {
    final sum = entries.fold(0, (sum, entry) => sum + entry.count);
    return AccentButton(
      label: switch (sum) {
        0 => 'Add prayers',
        1 => 'Add 1 prayer',
        _ => 'Add ${grouped(sum)} prayers',
      },
      onPressed: sum == 0 ? null : () => onAdd(entries),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 12),
    child: Text(words, style: CastleTheme.of(context).bodySoft),
  );
}

/// The two ways to enter, in one frame. The chosen one is lit.
class _TwoWays extends StatelessWidget {
  const _TwoWays({required this.longer, required this.onChanged});

  final bool longer;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shape = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: theme.cardEdge),
        color: theme.cardBottom,
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (way, label) in const [(false, 'One day'), (true, 'A longer time')])
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    container: true,
                    button: true,
                    selected: way == longer,
                    inMutuallyExclusiveGroup: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: shape,
                        gradient: way == longer ? theme.accentGradient : null,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: shape,
                          onTap: () => onChanged(way),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: theme.bodySoft.copyWith(color: way == longer ? theme.onAccent : theme.textSoft),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One day, with the day before and the day after beside it. A tap on it opens the calendar.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.today, required this.onStep, required this.onPick});

  final DateTime day;
  final DateTime today;
  final ValueChanged<int> onStep;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    Widget arrow(String tooltip, IconData icon, VoidCallback? onPressed) => IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      color: theme.textSoft,
      disabledColor: theme.divider,
      onPressed: onPressed,
    );
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          arrow('The day before', Icons.chevron_left_rounded, () => onStep(-1)),
          Expanded(
            child: TapArea(
              radius: 20,
              onTap: onPick,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  fullDay(day, year: day.year != today.year),
                  textAlign: TextAlign.center,
                  style: theme.button.copyWith(color: theme.text),
                ),
              ),
            ),
          ),
          arrow('The day after', Icons.chevron_right_rounded, day.isBefore(today) ? () => onStep(1) : null),
        ],
      ),
    );
  }
}

/// A prayer to tick. One that was entered before says so, and cannot be ticked again.
class _TickRow extends StatelessWidget {
  const _TickRow({required this.prayer, required this.ticked, required this.added, required this.onChanged});

  final Prayer prayer;
  final bool ticked;
  final bool added;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return CheckboxListTile(
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
      title: Text(prayer.label, style: ticked && !added ? theme.button.copyWith(color: theme.text) : theme.body),
      subtitle: added ? Text('Already added', style: theme.bodySoft) : null,
      value: ticked || added,
      checkboxShape: const CircleBorder(),
      activeColor: theme.accentEnd,
      checkColor: theme.onAccent,
      side: BorderSide(color: theme.textSoft, width: 1.6),
      onChanged: added ? null : (on) => onChanged(on!),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.day, required this.onTap});

  final String label;
  final DateTime? day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return TapArea(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: NameAnd(
          label,
          child: Text(
            day == null ? 'Choose a day' : dateWords(day!),
            style: day == null ? theme.body.copyWith(color: theme.accent) : theme.body,
          ),
        ),
      ),
    );
  }
}

/// A prayer and how many of it, with one less and one more beside the number. A tap on the number lets it be typed.
class _NumberRow extends StatelessWidget {
  const _NumberRow({required this.prayer, required this.number, required this.onChanged, required this.onType});

  final Prayer prayer;
  final int number;
  final ValueChanged<int> onChanged;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    Widget button(String tooltip, IconData icon, int to) => IconButton(
      tooltip: tooltip,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: to < 0 || to > _most ? null : () => onChanged(to),
      icon: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.cardBottom,
          border: Border.all(color: theme.cardEdge),
        ),
        child: Icon(icon, size: 20, color: to < 0 || to > _most ? theme.textFaint : theme.text),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
      child: NameAnd(
        prayer.label,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button('One ${prayer.label} less', Icons.remove_rounded, number - 1),
            Semantics(
              label: prayer.label,
              hint: 'Type the number',
              child: TapArea(
                radius: 16,
                onTap: onType,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 52, minHeight: 48),
                  alignment: Alignment.center,
                  child: Text(grouped(number), style: theme.title),
                ),
              ),
            ),
            button('One ${prayer.label} more', Icons.add_rounded, number + 1),
          ],
        ),
      ),
    );
  }
}

class _NumberForm extends StatefulWidget {
  const _NumberForm(this.prayer, this.now);

  final Prayer prayer;
  final int now;

  @override
  State<_NumberForm> createState() => _NumberFormState();
}

class _NumberFormState extends State<_NumberForm> {
  late final _number = TextEditingController(text: '${widget.now}')
    ..selection = TextSelection(baseOffset: 0, extentOffset: '${widget.now}'.length);

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final number = int.tryParse(_number.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.prayer.label, style: CastleTheme.of(context).title),
        const SizedBox(height: 16),
        GlassField(
          controller: _number,
          hint: 'How many you missed',
          autofocus: true,
          digits: true,
          maxLength: '$_most'.length,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        AccentButton(label: 'Save', onPressed: number == null ? null : () => Navigator.pop(context, number)),
      ],
    );
  }
}
