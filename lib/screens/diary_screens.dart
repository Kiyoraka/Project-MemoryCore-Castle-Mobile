import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import 'keeps_on_leave.dart';

/// Every diary page, newest day first, with a search over their words.
class DiaryListScreen extends StatefulWidget {
  const DiaryListScreen({super.key});

  @override
  State<DiaryListScreen> createState() => _DiaryListScreenState();
}

class _DiaryListScreenState extends State<DiaryListScreen> {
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
      title: 'Diary',
      actions: [
        IconButton(
          tooltip: 'Write a page',
          icon: Icon(Icons.edit_outlined, color: theme.accent),
          onPressed: () => openDiaryEditor(context),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: GlassField(
              controller: _search,
              hint: 'Search the diary',
              icon: Icons.search_rounded,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: ShelfBuilder<DiaryPage>(
              shelf: memory.diary,
              about: asked,
              question: (diary) => asked.isEmpty ? diary.all() : diary.search(asked, ['title', 'words']),
              builder: (context, pages) {
                if (pages == null) return const SizedBox.shrink();
                if (pages.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        asked.isEmpty ? 'No pages yet.' : 'No page has these words.',
                        style: theme.bodySoft,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: pages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => DiaryCard(page: pages[i], now: memory.now()),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A page as it looks from outside: its day, its title and its first lines.
class DiaryCard extends StatelessWidget {
  const DiaryCard({super.key, required this.page, required this.now});

  final DiaryPage page;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(theme.cardRadius),
        onTap: () => openDiaryEditor(context, page: page),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(dayWords(page.day, now), style: theme.bodySoft),
              if (page.title.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(page.title, style: theme.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              if (page.words.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(page.words, style: theme.body, maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> openDiaryEditor(BuildContext context, {DiaryPage? page}) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DiaryEditorScreen(page: page)));

/// One diary page, read and written in the same place. It is kept when it is left.
class DiaryEditorScreen extends StatefulWidget {
  const DiaryEditorScreen({super.key, this.page});

  final DiaryPage? page;

  @override
  State<DiaryEditorScreen> createState() => _DiaryEditorScreenState();
}

class _DiaryEditorScreenState extends State<DiaryEditorScreen> with KeepsOnLeave {
  late final _uid = widget.page?.uid ?? newUid();
  late final _title = TextEditingController(text: widget.page?.title);
  late final _words = TextEditingController(text: widget.page?.words);
  late String _day = widget.page?.day ?? dayKey(MemoryScope.of(context).now());
  late DiaryPage? _kept = widget.page;

  @override
  void dispose() {
    _title.dispose();
    _words.dispose();
    super.dispose();
  }

  @override
  Future<void> keep() async {
    final page = DiaryPage(uid: _uid, day: _day, title: _title.text.trim(), words: _words.text.trim());
    final kept = _kept;
    if (page.title.isEmpty && page.words.isEmpty) {
      if (kept != null) await memory.diary.remove(_uid);
      _kept = null;
    } else if (kept == null || (kept.day, kept.title, kept.words) != (page.day, page.title, page.words)) {
      _kept = page;
      await memory.diary.put(page);
    }
  }

  Future<void> _delete() async {
    final kept = _kept;
    final memory = this.memory;
    leaveWithoutKeeping();
    if (kept == null) return;
    sayLine(context, 'Page deleted.', action: 'Undo', onAction: () => unawaited(memory.diary.put(kept)));
    await memory.diary.remove(_uid);
  }

  Future<void> _pickDay() async {
    final now = memory.now();
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (day != null && mounted) setState(() => _day = dayKey(day));
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    InputDecoration bare(String hint, TextStyle style) => InputDecoration(
      border: InputBorder.none,
      hintText: hint,
      hintStyle: style.copyWith(color: theme.textFaint),
    );
    return keepingScope(
      CastlePage(
        title: 'Diary',
        actions: [
          if (_kept != null)
            IconButton(
              tooltip: 'Delete page',
              icon: Icon(Icons.delete_outline_rounded, color: theme.textSoft),
              onPressed: _delete,
            ),
          IconButton(
            tooltip: 'Done',
            icon: Icon(Icons.check_rounded, color: theme.accent),
            onPressed: () => Navigator.maybePop(context),
          ),
        ],
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _pickDay,
                      icon: Icon(Icons.calendar_today_outlined, size: 18, color: theme.accent),
                      label: Text(dayWords(_day, memory.now()), style: theme.bodySoft.copyWith(color: theme.accent)),
                    ),
                  ),
                  TextField(
                    controller: _title,
                    style: theme.title,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: bare('Title', theme.title),
                  ),
                  TextField(
                    controller: _words,
                    style: theme.body,
                    minLines: 10,
                    maxLines: null,
                    autofocus: widget.page == null,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: bare('How was the day?', theme.body),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
