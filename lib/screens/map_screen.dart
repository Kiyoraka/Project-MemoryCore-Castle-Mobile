import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';
import '../widgets/glass.dart';
import '../widgets/screen_page.dart';

/// The map, drawn with the member's own Google key. Without one, this card says so.
class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return ScreenPage(
      heading: 'Map',
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.map_outlined, size: 32, color: theme.accent),
              const SizedBox(height: 12),
              Text('Add your Google key', style: theme.title),
              const SizedBox(height: 4),
              Text('The map uses your own Google key. Everything else works without it.', style: theme.bodySoft),
            ],
          ),
        ),
      ],
    );
  }
}
