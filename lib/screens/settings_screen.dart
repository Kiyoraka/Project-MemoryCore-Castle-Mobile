import 'package:material_ui/material_ui.dart';

import '../widgets/glass.dart';
import '../widgets/screen_page.dart';

/// The companion, the member's own keys, the backup, and help.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => const ScreenPage(
    heading: 'Settings',
    children: [
      GlassGroup(
        rows: [
          GlassRow(icon: Icons.person_outline_rounded, label: 'Companion'),
          GlassRow(icon: Icons.psychology_outlined, label: 'Her brain', state: 'No key'),
          GlassRow(icon: Icons.graphic_eq_rounded, label: 'Her voice', state: 'No key'),
          GlassRow(icon: Icons.map_outlined, label: 'Map key', state: 'No key'),
          GlassRow(icon: Icons.cloud_upload_outlined, label: 'Backup'),
        ],
      ),
      GlassGroup(
        title: 'Help',
        rows: [
          GlassRow(icon: Icons.menu_book_outlined, label: 'User manual'),
          GlassRow(icon: Icons.report_gmailerrorred_rounded, label: 'Report a problem'),
        ],
      ),
      Opacity(
        opacity: 0.6,
        child: GlassGroup(
          rows: [GlassRow(icon: Icons.castle_outlined, label: 'Castle', state: 'Coming later')],
        ),
      ),
    ],
  );
}
