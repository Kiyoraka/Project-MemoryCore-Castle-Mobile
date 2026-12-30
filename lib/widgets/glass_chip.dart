import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';

/// One of a few choices beside each other. The chosen one is lit.
class GlassChip extends StatelessWidget {
  const GlassChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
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
            gradient: selected ? theme.accentGradient : null,
            color: selected ? null : theme.cardBottom,
            border: Border.all(color: selected ? const Color(0x00000000) : theme.cardEdge),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                // As wide as its words, unless its place makes it wider.
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.bodySoft.copyWith(color: selected ? theme.onAccent : theme.textSoft),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
