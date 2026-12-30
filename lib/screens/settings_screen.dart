import 'package:material_ui/material_ui.dart';

import '../widgets/glass.dart';
import '../widgets/screen_page.dart';
import 'backup_screen.dart';

/// The companion, the member's own keys, the backup, and help.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ScreenPage(
    heading: 'Settings',
    children: [
      GlassGroup(
        rows: [
          const GlassRow(icon: Icons.person_outline_rounded, label: 'Companion'),
          const GlassRow(icon: Icons.psychology_outlined, label: 'Her brain', state: 'No key'),
          const GlassRow(icon: Icons.graphic_eq_rounded, label: 'Her voice', state: 'No key'),
          const GlassRow(icon: Icons.map_outlined, label: 'Map key', state: 'No key'),
          GlassRow(
            icon: Icons.save_alt_rounded,
            label: 'Backup',
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BackupScreen())),
          ),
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
