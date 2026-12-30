import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../calendar/month_book.dart';
import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../lataif/lataif_figure.dart';
import '../numbers.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import 'warid_screens.dart';

Future<void> openCalendar(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CalendarScreen()));

/// The way to the calendar, in the bar of each page it shows.
class CalendarButton extends StatelessWidget {
  const CalendarButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Calendar',
    icon: Icon(Icons.calendar_month_outlined, color: CastleTheme.of(context).textSoft),
    onPressed: () => openCalendar(context),
  );
}

/// One calendar for zikir, qadha and the lataif. It shows what was done and says nothing about a day without any.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final CastleMemory _memory = MemoryScope.of(context);
  late final _changes = Listenable.merge([
    _memory.zikir,
    _memory.zikirDays,
    _memory.prayersReplaced,
    _memory.lataif,
    _memory.lataifDays,
    _memory.warid,
    _memory.preferences,
  ]);

  late DateTime _month = _thisMonth;
  MonthBook? _book;

  /// The one kind that is shown alone; none shows them all.
  Worship? _only;
  var _asked = 0;
  var _listening = false;

  DateTime get _thisMonth => DateTime(_memory.now().year, _memory.now().month);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    _changes.addListener(_read);
    unawaited(_read());
  }

  @override
  void dispose() {
    _changes.removeListener(_read);
    super.dispose();
  }

  Future<void> _read() async {
    final turn = ++_asked;
    final book = await MonthBook.read(_memory, _month);
    // A slower, older answer never covers a newer one.
    if (!mounted || turn != _asked) return;
    setState(() {
      _book = book;
      if (!book.kinds.contains(_only)) _only = null;
    });
  }

  void _step(int months) {
    setState(() => _month = DateTime(_month.year, _month.month + months));
    unawaited(_read());
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final book = _book;
    return CastlePage(
      title: 'Calendar',
      body: book == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  child: Column(
                    children: [
                      _MonthBar(
                        month: _month,
                        onBefore: () => _step(-1),
                        onAfter: _month.isBefore(_thisMonth) ? () => _step(1) : null,
                      ),
                      _MonthGrid(month: _month, today: _memory.now(), book: book, only: _only),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final kind in book.kinds)
                      _KindChip(
                        kind: kind,
                        selected: kind == _only,
                        onTap: () => setState(() => _only = kind == _only ? null : kind),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _only == null ? 'Tap a day to open it.' : 'Only ${_only!.label}. A brighter day has more.',
                  style: theme.bodySoft,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.month, required this.onBefore, required this.onAfter});

  final DateTime month;
  final VoidCallback onBefore;

  /// None in the month of today: there is nothing after it yet.
  final VoidCallback? onAfter;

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
    return Row(
      children: [
        arrow('The month before', Icons.chevron_left_rounded, onBefore),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(monthWords(month), style: theme.title, textAlign: TextAlign.center),
          ),
        ),
        arrow('The month after', Icons.chevron_right_rounded, onAfter),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.today, required this.book, required this.only});

  final DateTime month;
  final DateTime today;
  final MonthBook book;
  final Worship? only;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final before = month.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (final name in weekdayNames)
                  Expanded(
                    child: Text(name[0], style: theme.tab, textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (var first = 1 - before; first <= days; first += 7)
            Row(
              children: [
                for (var day = first; day < first + 7; day++)
                  Expanded(
                    child: day < 1 || day > days
                        ? const SizedBox(height: 52)
                        : _DayCell(day: DateTime(month.year, month.month, day), today: today, book: book, only: only),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A day: a dot for each kind it has, or, for one kind alone, a circle that is brighter the more there is.
class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.today, required this.book, required this.only});

  final DateTime day;
  final DateTime today;
  final MonthBook book;
  final Worship? only;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final key = dayKey(day);
    final isToday = key == dayKey(today);
    final ahead = key.compareTo(dayKey(today)) > 0;
    final here = [
      for (final kind in book.kinds)
        if (book[key].has(kind)) kind,
    ];
    final share = only == null ? 0.0 : book.shareOf(only!, key);
    final light = share == 0 ? null : theme.marks[only!.mark % theme.marks.length].withValues(alpha: 0.2 + 0.8 * share);
    final words = light == null
        ? (ahead ? theme.textFaint : theme.text)
        : theme.readableOn(Color.alphaBlend(light, theme.backdropBottom));
    return Semantics(
      container: true,
      button: !ahead,
      label: [dateWords(day), for (final kind in here) kind.label].join(', '),
      excludeSemantics: true,
      onTap: ahead ? null : () => _openDay(context, key),
      child: InkResponse(
        radius: 26,
        onTap: ahead ? null : () => _openDay(context, key),
        child: SizedBox(
          height: 52,
          child: Center(
            child: Container(
              width: 42,
              height: only == null ? 48 : 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: light,
                borderRadius: BorderRadius.circular(only == null ? 14 : 21),
                border: isToday ? Border.all(color: theme.text, width: 1.6) : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${day.day}', style: theme.bodySoft.copyWith(color: words, height: 1.2)),
                  if (only == null)
                    SizedBox(
                      height: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 3,
                        children: [for (final kind in here) _Dot(kind, size: 6)],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.kind, {required this.size});

  final Worship kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final marks = CastleTheme.of(context).marks;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: marks[kind.mark % marks.length]),
      ),
    );
  }
}

/// Names a colour, and shows that kind alone when it is tapped.
class _KindChip extends StatelessWidget {
  const _KindChip({required this.kind, required this.selected, required this.onTap});

  final Worship kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shape = BorderRadius.circular(24);
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            color: selected ? theme.cardTop : theme.cardBottom,
            border: Border.all(color: selected ? theme.text : theme.cardEdge, width: selected ? 1.6 : 1),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Dot(kind, size: 9),
                    const SizedBox(width: 9),
                    Text(kind.label, style: theme.bodySoft.copyWith(color: selected ? theme.text : theme.textSoft)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _openDay(BuildContext context, String day) async {
  final memory = MemoryScope.of(context);
  final book = await MonthBook.read(memory, DateTime.parse(day));
  if (!context.mounted) return;
  final open = await showCastleSheet<({Latifa latifa, Warid warid})>(
    context,
    (_) => _DaySheet(day: day, now: memory.now(), entry: book[day]),
  );
  if (open != null && context.mounted) await openWrittenWarid(context, open.latifa, open.warid);
}

/// Everything of one day.
class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.day, required this.now, required this.entry});

  final String day;
  final DateTime now;
  final WorshipDay entry;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final parts = [
      if (entry.zikir.isNotEmpty)
        _Part(
          kind: Worship.zikir,
          sum: grouped(entry.countOf(Worship.zikir)),
          rows: [for (final z in entry.zikir) (dot: null, name: z.name, value: grouped(z.count))],
        ),
      if (entry.prayers.isNotEmpty)
        _Part(
          kind: Worship.qadha,
          sum: '${entry.prayers.length} replaced',
          rows: [
            for (final (:prayer, :minute) in entry.prayers)
              (
                dot: null,
                name: prayer.label,
                value: TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context),
              ),
          ],
        ),
      if (entry.has(Worship.lataif))
        _Part(
          kind: Worship.lataif,
          rows: [
            for (final (:latifa, :count) in entry.lataif)
              (
                dot: LatifaDot(latifa.colour == null ? null : Color(latifa.colour!), size: 12),
                name: latifa.name,
                value: grouped(count),
              ),
          ],
          under: [for (final written in entry.warid) _WaridRow(written)],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(dayWords(day, now), style: theme.title)),
        if (parts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Nothing is kept for this day.', style: theme.bodySoft),
          ),
        for (final (i, part) in parts.indexed) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Divider(height: 1, thickness: 1, color: theme.divider),
            ),
          part,
        ],
      ],
    );
  }
}

/// The beginning of a warid. A tap opens it.
class _WaridRow extends StatelessWidget {
  const _WaridRow(this.written);

  final ({Latifa latifa, Warid warid}) written;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return TapArea(
      radius: 12,
      onTap: () => Navigator.pop(context, written),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.only(left: 19, top: 8, bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Warid, ${written.latifa.name}', style: theme.bodySoft),
                  Text(written.warid.words, style: theme.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: theme.textSoft),
          ],
        ),
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({required this.kind, this.sum, required this.rows, this.under = const []});

  final Worship kind;
  final String? sum;
  final List<({Widget? dot, String name, String value})> rows;
  final List<Widget> under;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final strong = theme.button.copyWith(color: theme.text);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          MergeSemantics(
            child: Row(
              children: [
                _Dot(kind, size: 9),
                const SizedBox(width: 10),
                Expanded(child: Text(kind.label, style: strong)),
                if (sum case final sum?) Text(sum, style: strong),
              ],
            ),
          ),
          for (final row in rows)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(left: 19, top: 8),
                child: Row(
                  children: [
                    if (row.dot case final dot?) ...[dot, const SizedBox(width: 10)],
                    Expanded(child: Text(row.name, style: theme.bodySoft)),
                    const SizedBox(width: 12),
                    Text(row.value, style: theme.body),
                  ],
                ),
              ),
            ),
          ...under,
        ],
      ),
    );
  }
}
