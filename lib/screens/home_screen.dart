import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_tab_bar.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';
import '../widgets/screen_page.dart';

/// The companion, the newest diary page, and what is next.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpen});

  final ValueChanged<CastleTab> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return ScreenPage(
      overline: greetingFor(DateTime.now()),
      heading: 'Welcome home.',
      children: [
        GlassCard(
          child: Column(
            children: [
              const SizedBox(height: 8),
              const Crystal(size: 128),
              const SizedBox(height: 20),
              Text('Your companion', style: theme.title),
            ],
          ),
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Diary', style: theme.title),
              const SizedBox(height: 4),
              Text('No pages yet.', style: theme.bodySoft),
              const SizedBox(height: 16),
              const AccentButton(label: 'Save diary', onPressed: null),
            ],
          ),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _SmallCard(
                  icon: Icons.event_available_outlined,
                  title: 'Next',
                  line: 'Nothing waiting',
                  onTap: () => onOpen(CastleTab.today),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _SmallCard(
                  icon: Icons.sticky_note_2_outlined,
                  title: 'Note',
                  line: 'No notes yet',
                  onTap: () => onOpen(CastleTab.today),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SmallCard extends StatelessWidget {
  const _SmallCard({required this.icon, required this.title, required this.line, required this.onTap});

  final IconData icon;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(theme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 24, color: theme.text),
              const SizedBox(height: 12),
              Text(title, style: theme.title),
              const SizedBox(height: 2),
              Text(line, style: theme.bodySoft),
            ],
          ),
        ),
      ),
    );
  }
}
