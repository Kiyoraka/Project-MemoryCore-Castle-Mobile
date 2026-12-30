import 'package:material_ui/material_ui.dart';

import '../brain/chosen_brain.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_tab_bar.dart';
import '../widgets/companion_name.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';
import '../widgets/screen_page.dart';
import 'diary_screens.dart';
import 'save_diary_screen.dart';

/// The companion, the newest diary page, and what is next.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpen});

  final ValueChanged<CastleTab> onOpen;

  @override
  Widget build(BuildContext context) {
    final memory = MemoryScope.of(context);
    final now = memory.now();
    return ScreenPage(
      overline: greetingFor(now),
      heading: 'Welcome home.',
      children: [
        GlassCard(
          child: Column(
            children: [
              const SizedBox(height: 8),
              const Crystal(size: 128),
              const SizedBox(height: 20),
              const CompanionName(),
            ],
          ),
        ),
        ShelfBuilder<DiaryPage>(
          shelf: memory.diary,
          question: (shelf) => shelf.all(limit: 1),
          builder: (context, newest) => _DiaryHomeCard(page: newest?.firstOrNull, now: now),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ShelfBuilder<Reminder>(
                  shelf: memory.reminders,
                  question: (shelf) => shelf.all(where: 'done_at IS NULL', limit: 1),
                  builder: (context, next) => _SmallCard(
                    icon: Icons.event_available_outlined,
                    title: 'Next',
                    line: next?.firstOrNull?.words ?? 'Nothing waiting',
                    onTap: () => onOpen(CastleTab.today),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ShelfBuilder<Note>(
                  shelf: memory.notes,
                  question: (shelf) => shelf.all(limit: 1),
                  builder: (context, newest) => _SmallCard(
                    icon: Icons.sticky_note_2_outlined,
                    title: 'Note',
                    line: newest?.firstOrNull?.words ?? 'No notes yet',
                    onTap: () => onOpen(CastleTab.today),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DiaryHomeCard extends StatelessWidget {
  const _DiaryHomeCard({required this.page, required this.now});

  final DiaryPage? page;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final page = this.page;
    return GlassCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(theme.cardRadius),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DiaryListScreen())),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Diary', style: theme.title)),
                  Icon(Icons.chevron_right_rounded, color: theme.textSoft),
                ],
              ),
              const SizedBox(height: 4),
              if (page == null)
                Text('No pages yet.', style: theme.bodySoft)
              else ...[
                Text(dayWords(page.day, now), style: theme.bodySoft),
                Text(
                  page.title.isEmpty ? page.words : page.title,
                  style: theme.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 16),
              // With a brain, she writes the day from the talk; without one, the member writes it.
              ListenableBuilder(
                listenable: Listenable.merge([memory.keys, memory.preferences]),
                builder: (context, _) => ChosenBrain(memory).maker == null
                    ? AccentButton(label: 'Write a page', onPressed: () => openDiaryEditor(context))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AccentButton(label: 'Save diary', onPressed: () => openSaveDiary(context)),
                          TextButton(
                            onPressed: () => openDiaryEditor(context),
                            child: Text('Write a page myself', style: theme.body.copyWith(color: theme.accent)),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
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
      child: TapArea(
        radius: theme.cardRadius,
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
              Text(line, style: theme.bodySoft, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
