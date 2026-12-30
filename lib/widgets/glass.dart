import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';

/// A frosted card. The backdrop is already soft, so the frost is light and edge only, with no live blur.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(theme.cardRadius),
        border: Border.all(color: theme.cardEdge),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [theme.cardTop, theme.cardBottom],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// The one strong button of a screen. With no [onPressed] it is shown resting.
class AccentButton extends StatelessWidget {
  const AccentButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shape = BorderRadius.circular(28);
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? 0.45 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: shape, gradient: theme.accentGradient),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: onPressed,
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Text(label, style: theme.button, textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rows that belong together, with a thin line between them.
class GlassGroup extends StatelessWidget {
  const GlassGroup({super.key, this.title, this.action, required this.rows});

  final String? title;

  /// Stands beside the title.
  final Widget? action;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: EdgeInsets.fromLTRB(20, action == null ? 12 : 4, action == null ? 20 : 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(title!, style: theme.title)),
                  ?action,
                ],
              ),
            ),
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 60, endIndent: 20, color: theme.divider),
            row,
          ],
        ],
      ),
    );
  }
}

/// One row of a [GlassGroup]: an icon, a name and, when it is known, its state.
class GlassRow extends StatelessWidget {
  const GlassRow({super.key, required this.icon, required this.label, this.state, this.onTap});

  final IconData icon;
  final String label;
  final String? state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return TapArea(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 24, color: theme.text),
              const SizedBox(width: 16),
              Expanded(child: Text(label, style: theme.body)),
              if (state != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(state!, style: theme.bodySoft, textAlign: TextAlign.end),
                  ),
                ),
              if (onTap != null) Icon(Icons.chevron_right_rounded, color: theme.textSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// A part of a card that is read, and tapped, as one thing of its own.
class TapArea extends StatelessWidget {
  const TapArea({super.key, required this.onTap, this.radius = 0, required this.child});

  final VoidCallback? onTap;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      container: true,
      button: onTap != null,
      child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: child),
    ),
  );
}
