import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/glass.dart';
import '../widgets/screen_page.dart';

/// The week, the reminders of the chosen day, and the notes.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  /// The day he tapped; none means today, so the page is right after midnight too.
  DateTime? _chosen;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final day = _chosen ?? DateTime.now();
    return ScreenPage(
      heading: weekdayName(day),
      children: [
        Row(
          children: [
            for (final d in weekOf(DateTime.now()))
              Expanded(
                child: _DayDot(day: d, selected: d.day == day.day, onTap: () => setState(() => _chosen = d)),
              ),
          ],
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Reminders', style: theme.title),
              const SizedBox(height: 4),
              Text('Nothing to remember.', style: theme.bodySoft),
            ],
          ),
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Notes', style: theme.title),
              const SizedBox(height: 4),
              Text('No notes yet.', style: theme.bodySoft),
            ],
          ),
        ),
      ],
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
