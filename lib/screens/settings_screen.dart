import 'package:material_ui/material_ui.dart';

import '../app_lock.dart';
import '../data/key_vault.dart';
import '../data/memory_scope.dart';
import '../lataif/lataif_counter.dart';
import '../manual.dart';
import '../theme/castle_theme.dart';
import '../version.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/screen_page.dart';
import 'backup_screen.dart';
import 'brain_screen.dart';
import 'calendar_screen.dart';
import 'companion_form.dart';
import 'lataif_screen.dart';
import 'manual_screen.dart';
import 'map_screen.dart';
import 'qadha_screen.dart';
import 'report_sheet.dart';
import 'voice_screen.dart';
import 'zikir_settings_screen.dart';

/// The companion, the member's own keys, the backup, and help.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final memory = MemoryScope.of(context);
    return ScreenPage(
      heading: 'Settings',
      children: [
        GlassGroup(
          rows: [
            ListenableBuilder(
              listenable: memory.companion,
              builder: (context, _) => GlassRow(
                icon: Icons.person_outline_rounded,
                label: 'Companion',
                state: memory.companion.value?.name,
                onTap: () => _go(context, const CompanionScreen()),
              ),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([memory.keys, memory.preferences]),
              builder: (context, _) => GlassRow(
                icon: Icons.psychology_outlined,
                label: 'Her brain',
                state: brainLine(memory),
                onTap: () => _go(context, const BrainScreen()),
              ),
            ),
            _KeyRow(
              icon: Icons.graphic_eq_rounded,
              label: 'Her voice',
              names: const [KeyName.elevenlabs],
              onTap: () => _go(context, const VoiceScreen()),
            ),
            _KeyRow(
              icon: Icons.map_outlined,
              label: 'Map key',
              names: const [KeyName.google],
              onTap: () => openMapKeySheet(context),
            ),
            GlassRow(icon: Icons.save_alt_rounded, label: 'Backup', onTap: () => _go(context, const BackupScreen())),
            const _LockRow(),
          ],
        ),
        GlassGroup(
          title: 'Worship',
          rows: [
            GlassRow(
              icon: Icons.calendar_month_outlined,
              label: 'Calendar',
              onTap: () => _go(context, const CalendarScreen()),
            ),
            GlassRow(
              icon: Icons.touch_app_outlined,
              label: 'Zikir',
              onTap: () => _go(context, const ZikirSettingsScreen()),
            ),
            GlassRow(icon: Icons.mosque_outlined, label: 'Qadha', onTap: () => openQadha(context)),
            ListenableBuilder(
              listenable: memory.preferences,
              builder: (context, _) => GlassRow(
                icon: Icons.flare_rounded,
                label: 'Lataif',
                state: LataifChoices(memory.preferences).on ? null : 'Off',
                onTap: () => openLataif(context),
              ),
            ),
          ],
        ),
        GlassGroup(
          title: 'Help',
          rows: [
            GlassRow(icon: Icons.menu_book_outlined, label: 'User manual', onTap: () => openManual(context)),
            GlassRow(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy policy',
              onTap: () => openManualPage(context, Manual.privacyPolicy),
            ),
            GlassRow(
              icon: Icons.report_gmailerrorred_rounded,
              label: 'Report a problem',
              onTap: () => openProblemReport(context),
            ),
          ],
        ),
        Text(
          'MemoryCore Castle, version $appVersion',
          style: CastleTheme.of(context).bodySoft,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  static void _go(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
}

/// A row that says which key is kept, by its last four characters.
class _KeyRow extends StatelessWidget {
  const _KeyRow({required this.icon, required this.label, required this.names, required this.onTap});

  final IconData icon;
  final String label;
  final List<KeyName> names;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final keys = MemoryScope.of(context).keys;
    return ListenableBuilder(
      listenable: keys,
      builder: (context, _) {
        final kept = names.where(keys.has).firstOrNull;
        final tail = kept == null ? null : keys.tail(kept);
        return GlassRow(
          icon: icon,
          label: label,
          state: switch (tail) {
            null => 'No key',
            '' => 'Kept',
            _ => '...$tail',
          },
          onTap: onTap,
        );
      },
    );
  }
}

/// The lock over the whole app. The switch moves only after the phone's own question was answered.
class _LockRow extends StatelessWidget {
  const _LockRow();

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final lock = AppLockScope.of(context);
    return MergeSemantics(
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        horizontalTitleGap: 16,
        secondary: Icon(Icons.fingerprint_rounded, color: theme.text),
        title: Text('App lock', style: theme.body),
        subtitle: Text('Your thumbprint or PIN opens it', style: theme.bodySoft),
        value: lock.on,
        onChanged: (wanted) async {
          final problem = await lock.set(wanted);
          if (problem != null && context.mounted) sayLine(context, problem);
        },
      ),
    );
  }
}
