import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';

/// A small round button of glass. It rests when there is nothing to do.
class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(52),
        backgroundColor: theme.cardBottom,
        disabledBackgroundColor: theme.cardBottom,
        side: BorderSide(color: theme.cardEdge),
      ),
      icon: Icon(icon, color: onPressed == null ? theme.textFaint : theme.text),
    );
  }
}
