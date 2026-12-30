import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import 'today_parts.dart';

/// One search over the reminders and the notes. The diary has its own.
class TodaySearchScreen extends StatefulWidget {
  const TodaySearchScreen({super.key});

  @override
  State<TodaySearchScreen> createState() => _TodaySearchScreenState();
}

class _TodaySearchScreenState extends State<TodaySearchScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final asked = _search.text.trim();
    return CastlePage(
      title: 'Search',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          GlassField(
            controller: _search,
            hint: 'Reminders and notes',
            icon: Icons.search_rounded,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          if (asked.isNotEmpty) ...[
            ShelfBuilder<Reminder>(
              shelf: memory.reminders,
              about: asked,
              question: (shelf) => shelf.search(asked, ['words']),
              builder: (context, found) => found == null
                  ? const SizedBox.shrink()
                  : GlassGroup(
                      title: 'Reminders',
                      rows: found.isEmpty
                          ? [const EmptyLine('No reminder has these words.')]
                          : [for (final r in found) ReminderRow(reminder: r, now: memory.now(), showDay: true)],
                    ),
            ),
            const SizedBox(height: 16),
            ShelfBuilder<Note>(
              shelf: memory.notes,
              about: asked,
              question: (shelf) => shelf.search(asked, ['words']),
              builder: (context, found) => found == null
                  ? const SizedBox.shrink()
                  : GlassGroup(
                      title: 'Notes',
                      rows: found.isEmpty
                          ? [const EmptyLine('No note has these words.')]
                          : [for (final n in found) NoteRow(note: n)],
                    ),
            ),
          ] else
            Text('Type a word to look for.', style: theme.bodySoft, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
