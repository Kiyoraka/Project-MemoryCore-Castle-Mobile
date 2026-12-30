import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';
import '../widgets/castle_tab_bar.dart';
import '../widgets/companion_name.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';

/// The talk with the companion.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.viewPaddingOf(context).top + 12,
        16,
        CastleTabBar.clearance(context) - 12,
      ),
      child: Column(
        children: [
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Crystal(size: 36),
                const SizedBox(width: 14),
                Expanded(child: const CompanionName()),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Your talks will be kept here, on this phone.',
                  style: theme.bodySoft,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          const _MessageBox(),
        ],
      ),
    );
  }
}

/// Resting until there is a brain to answer.
class _MessageBox extends StatelessWidget {
  const _MessageBox();

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 6, 6, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              enabled: false,
              style: theme.body,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Message your companion',
                hintStyle: theme.bodySoft,
              ),
            ),
          ),
          Opacity(
            opacity: 0.45,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: theme.accentGradient),
              child: Icon(Icons.send_rounded, size: 20, color: theme.onAccent, semanticLabel: 'Send'),
            ),
          ),
        ],
      ),
    );
  }
}
