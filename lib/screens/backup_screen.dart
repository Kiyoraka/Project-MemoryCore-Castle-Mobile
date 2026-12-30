import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/backup.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../files.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';

/// Everything to one file, and back from it.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key, this.files = const PhoneFiles()});

  final PhoneFiles files;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static const _lastSaved = 'backup_saved_day';
  var _busy = false;

  Backup get _backup => Backup(MemoryScope.of(context));

  /// One step at a time; whatever goes wrong is said in one plain line.
  Future<void> _run(Future<String?> Function() step) async {
    setState(() => _busy = true);
    String? line;
    try {
      line = await step();
    } on BackupProblem catch (e) {
      line = e.words;
    } on PlatformException catch (e) {
      line = e.message ?? 'The file could not be used.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (line != null) sayLine(context, line);
  }

  Future<String?> _save() async {
    final backup = _backup;
    if (!await widget.files.save(backup.fileName(), await backup.write())) return null;
    await backup.memory.preferences.set(_lastSaved, dayKey(backup.memory.now()));
    return 'Saved.';
  }

  Future<String?> _bringBack() async {
    final backup = _backup;
    final bytes = await widget.files.open();
    if (bytes == null) return null;
    final file = await backup.read(bytes);
    if (!mounted || !await askToBringBack(context, file)) return null;
    final changed = await backup.bringBack(file);
    return switch (changed) {
      0 => 'Everything in this file was already here.',
      1 => 'One thing was brought back.',
      _ => '$changed things were brought back.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    return CastlePage(
      title: 'Backup',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Save to a file', style: theme.title),
                const SizedBox(height: 4),
                Text(
                  'Your companion, chats, diary, reminders, notes, places, what you counted, your warid and your choices, in '
                  'one file you keep. '
                  'Your keys are never in it. Anyone who has the file can read it, so keep it somewhere safe.',
                  style: theme.bodySoft,
                ),
                const SizedBox(height: 16),
                AccentButton(label: 'Save a backup', onPressed: _busy ? null : () => _run(_save)),
                const SizedBox(height: 10),
                ListenableBuilder(
                  listenable: memory.preferences,
                  builder: (context, _) => Text(
                    switch (memory.preferences[_lastSaved]) {
                      null => 'Not saved yet. Everything is kept only on this phone.',
                      final day => 'Last saved: ${dayWords(day, memory.now())}',
                    },
                    style: theme.bodySoft,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Bring back from a file', style: theme.title),
                const SizedBox(height: 4),
                Text(
                  'It adds what is missing here and never replaces something newer. You see what the file holds first.',
                  style: theme.bodySoft,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy ? null : () => _run(_bringBack),
                    child: Text('Choose a file', style: theme.body.copyWith(color: theme.accent)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows what a file holds, and asks.
Future<bool> askToBringBack(BuildContext context, BackupFile file) async =>
    await showCastleSheet<bool>(context, (_) => _Holds(file: file)) ?? false;

class _Holds extends StatelessWidget {
  const _Holds({required this.file});

  final BackupFile file;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Bring this back?', style: theme.title),
        const SizedBox(height: 4),
        Text('Saved on ${fullDay(file.madeAt, year: true)}', style: theme.bodySoft),
        const SizedBox(height: 16),
        GlassGroup(
          rows: [
            for (final (table, label, icon) in const [
              ('diary_pages', 'Diary pages', Icons.menu_book_outlined),
              ('chat_lines', 'Chat lines', Icons.chat_bubble_outline_rounded),
              ('reminders', 'Reminders', Icons.event_available_outlined),
              ('notes', 'Notes', Icons.sticky_note_2_outlined),
              ('places', 'Places', Icons.place_outlined),
              ('zikir_days', 'Days of zikir', Icons.touch_app_outlined),
              ('prayers_replaced', 'Replaced prayers', Icons.mosque_outlined),
              ('lataif_days', 'Days of lataif', Icons.flare_rounded),
              ('warid', 'Warid', Icons.edit_note_rounded),
            ])
              // What not everyone uses is named only when the file has it.
              if (!const ['zikir_days', 'prayers_replaced', 'lataif_days', 'warid'].contains(table) ||
                  file.count(table) > 0)
                GlassRow(icon: icon, label: label, state: '${file.count(table)}'),
          ],
        ),
        const SizedBox(height: 20),
        AccentButton(label: 'Bring it back', onPressed: () => Navigator.pop(context, true)),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Not now', style: theme.body.copyWith(color: theme.textSoft)),
        ),
      ],
    );
  }
}
