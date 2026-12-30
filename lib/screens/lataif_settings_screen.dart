import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../lataif/lataif_counter.dart';
import '../lataif/lataif_figure.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import 'lataif_sheet.dart';
import 'warid_screens.dart';

/// The member's own colour and number for each latifa, and the way out. It closes with true when Lataif was left.
class LataifSettingsScreen extends StatelessWidget {
  const LataifSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final choices = LataifChoices(memory.preferences);
    return CastlePage(
      title: 'Lataif',
      body: ShelfBuilder<Latifa>(
        shelf: memory.lataif,
        question: (shelf) => shelf.all(),
        builder: (context, list) {
          if (list == null) return const SizedBox.shrink();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Center(child: LataifFigure(list: list, chosen: null, size: 200)),
              const SizedBox(height: 12),
              Text(
                'Set what your own mursyid gave you. The app suggests nothing.',
                style: theme.bodySoft,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  for (final latifa in list) _LatifaRow(latifa: latifa, onTap: () => openLatifaSheet(context, latifa)),
                ],
              ),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  MergeSemantics(
                    child: ListenableBuilder(
                      listenable: memory.preferences,
                      builder: (context, _) => SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                        title: Text('Vibrate at my number', style: theme.body),
                        value: choices.trembles,
                        onChanged: (on) => unawaited(choices.setTrembles(on)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  GlassRow(
                    icon: Icons.edit_note_rounded,
                    label: 'My warid',
                    onTap: () =>
                        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MyWaridScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                onPressed: () async {
                  await choices.setOn(false);
                  if (context.mounted) Navigator.pop(context, true);
                },
                child: Text('Leave Lataif', style: theme.body.copyWith(color: theme.textSoft)),
              ),
              Text(
                'It switches Lataif off and hides it. What you counted and wrote stays.',
                style: theme.bodySoft,
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LatifaRow extends StatelessWidget {
  const _LatifaRow({required this.latifa, required this.onTap});

  final Latifa latifa;
  final VoidCallback onTap;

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
              LatifaDot(latifa.colour == null ? null : Color(latifa.colour!), size: 24),
              const SizedBox(width: 16),
              Expanded(child: Text(latifa.name, style: theme.body)),
              const SizedBox(width: 12),
              Text(latifa.target == null ? 'Not set' : '${latifa.target}', style: theme.bodySoft),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: theme.textSoft),
            ],
          ),
        ),
      ),
    );
  }
}
