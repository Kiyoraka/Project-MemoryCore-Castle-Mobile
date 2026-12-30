import 'package:material_ui/material_ui.dart';

import '../bells.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../numbers.dart';
import '../theme/castle_theme.dart';
import '../widgets/glass.dart';
import '../widgets/screen_page.dart';
import '../zikir/zikir_counter.dart';
import 'note_editor.dart';
import 'qadha_screen.dart';
import 'reminder_sheet.dart';
import 'search_screen.dart';
import 'today_parts.dart';
import 'zikir_overall_screen.dart';
import 'zikir_screen.dart';

/// The week, the reminders of the chosen day, what is coming, and the notes.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  /// The day that was tapped; none means today, so the page is right after midnight too.
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final now = memory.now();
    final today = dayKey(now);
    final day = _chosen ?? today;
    return ScreenPage(
      heading: weekdayName(DateTime.parse(day)),
      action: IconButton(
        tooltip: 'Search',
        icon: Icon(Icons.search_rounded, color: theme.text),
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const TodaySearchScreen())),
      ),
      children: [
        Row(
          children: [
            for (final d in weekOf(now))
              Expanded(
                child: _DayDot(
                  day: d,
                  selected: dayKey(d) == day,
                  onTap: () => setState(() => _chosen = dayKey(d) == today ? null : dayKey(d)),
                ),
              ),
          ],
        ),
        ShelfBuilder<Reminder>(
          shelf: memory.reminders,
          about: day,
          question: (shelf) => day == today
              // Today also carries what is late and what has no day, until it is done.
              ? shelf.all(
                  where:
                      'due_day = ? OR (done_at IS NULL AND (due_day < ? OR due_day IS NULL)) OR '
                      '(due_day IS NULL AND done_at >= ?)',
                  args: [today, today, DateTime(now.year, now.month, now.day).millisecondsSinceEpoch],
                )
              : shelf.all(where: 'due_day = ?', args: [day]),
          builder: (context, list) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassGroup(
                title: 'Reminders',
                action: _AddButton(
                  tooltip: 'Add reminder',
                  onPressed: () => openReminderSheet(context, day: day),
                ),
                rows: [
                  if (list != null && list.isEmpty) const EmptyLine('Nothing to remember.'),
                  for (final r in list ?? const <Reminder>[]) ReminderRow(key: ValueKey(r.uid), reminder: r, now: now),
                ],
              ),
              const _BellLine(),
              if (day == today) const _ZikirCard(),
              if (day == today) const QadhaTodayCard(),
              if (day == today) _ComingUp(today: today, now: now),
            ],
          ),
        ),
        ShelfBuilder<Note>(
          shelf: memory.notes,
          question: (shelf) => shelf.all(),
          builder: (context, list) => GlassGroup(
            title: 'Notes',
            action: _AddButton(tooltip: 'Add note', onPressed: () => openNoteEditor(context)),
            rows: [
              if (list != null && list.isEmpty) const EmptyLine('No notes yet.'),
              for (final n in list ?? const <Note>[]) NoteRow(key: ValueKey(n.uid), note: n),
            ],
          ),
        ),
      ],
    );
  }
}

/// The way to the zikir page and today's count, when the member wants it here.
class _ZikirCard extends StatelessWidget {
  const _ZikirCard();

  @override
  Widget build(BuildContext context) {
    final kept = MemoryScope.of(context).preferences;
    return ListenableBuilder(
      listenable: kept,
      builder: (context, _) => !ZikirChoices(kept).onToday
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 16),
              child: ZikirTotalsBuilder(
                builder: (context, totals, _) => GlassGroup(
                  rows: [
                    GlassRow(
                      icon: Icons.touch_app_outlined,
                      label: 'Zikir',
                      state: totals == null ? null : '${grouped(totals.today)} today',
                      onTap: () => openZikir(context),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// What is still ahead, after today. Nothing at all when there is nothing.
class _ComingUp extends StatelessWidget {
  const _ComingUp({required this.today, required this.now});

  final String today;
  final DateTime now;

  @override
  Widget build(BuildContext context) => ShelfBuilder<Reminder>(
    shelf: MemoryScope.of(context).reminders,
    about: today,
    question: (shelf) => shelf.all(where: 'done_at IS NULL AND due_day > ?', args: [today]),
    builder: (context, list) => list == null || list.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 16),
            child: GlassGroup(
              title: 'Coming up',
              rows: [for (final r in list) ReminderRow(key: ValueKey(r.uid), reminder: r, now: now, showDay: true)],
            ),
          ),
  );
}

/// Says it plainly when Android would keep a reminder silent or late. Shown only while there is a bell to ring.
class _BellLine extends StatelessWidget {
  const _BellLine();

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final keeper = BellScope.of(context);
    final status = keeper.status;
    if (status == null || (status.allowed && status.exact)) return const SizedBox.shrink();
    return ShelfBuilder<Reminder>(
      shelf: memory.reminders,
      question: (shelf) => shelf.all(
        where: 'done_at IS NULL AND due_minute IS NOT NULL AND due_day >= ?',
        args: [dayKey(memory.now())],
        limit: 1,
      ),
      builder: (context, waiting) {
        if (waiting == null || waiting.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: GlassCard(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.allowed
                      ? 'A reminder may ring some minutes late. Android can let it ring on time.'
                      : 'Notifications are off for this app, so reminders stay silent.',
                  style: theme.bodySoft,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: status.allowed ? keeper.bells.openExactSettings : keeper.bells.openSettings,
                    child: Text(
                      status.allowed ? 'Ring on time' : 'Turn on',
                      style: theme.body.copyWith(color: theme.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: theme.accentGradient),
        child: Icon(Icons.add_rounded, size: 22, color: theme.onAccent),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.day, required this.selected, required this.onTap});

  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final name = weekdayName(day);
    return Semantics(
      button: true,
      selected: selected,
      label: '$name ${day.day}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(
            children: [
              Text(name[0], style: theme.tab),
              const SizedBox(height: 6),
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: selected ? theme.accentGradient : null,
                  color: selected ? null : theme.cardBottom,
                ),
                child: Text(
                  '${day.day}',
                  style: theme.body.copyWith(color: selected ? theme.onAccent : theme.textSoft, height: 1),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }
}
