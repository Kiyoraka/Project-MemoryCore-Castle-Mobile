import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';
import '../widgets/glass.dart';

/// A card of rows without icons, so the line between them runs from edge to edge.
class PrayerCard extends StatelessWidget {
  const PrayerCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: CastleTheme.of(context).divider),
          row,
        ],
      ],
    ),
  );
}

/// A name on the left and [child] on the right, or below it when the letters are large.
class NameAnd extends StatelessWidget {
  const NameAnd(this.name, {super.key, this.strong = false, required this.child});

  final String name;
  final bool strong;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(name, style: strong ? theme.button.copyWith(color: theme.text) : theme.body),
        child,
      ],
    );
  }
}
