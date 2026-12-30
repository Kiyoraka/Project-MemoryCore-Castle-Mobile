import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../brain/chosen_brain.dart';
import '../brain/diary_writer.dart';
import '../data/castle_memory.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import 'brain_screen.dart';
import 'report_sheet.dart';
import 'what_goes_screen.dart';

/// Opens the writing of the day, or says why there is nothing to write from.
Future<void> openSaveDiary(BuildContext context) async {
  final memory = MemoryScope.of(context);
  final day = await DiaryWriter.dayToSave(memory);
  if (!context.mounted) return;
  if (day == null) {
    final name = memory.companion.value?.name ?? 'your companion';
    return sayLine(context, 'Talk with $name first, and the page is written from it.');
  }
  if (!await askToAgree(context) || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SaveDiaryScreen(day: day)));
}

/// She writes the page; the member reads it, changes it, and only then is it kept.
class SaveDiaryScreen extends StatefulWidget {
  const SaveDiaryScreen({super.key, required this.day});

  final String day;

  @override
  State<SaveDiaryScreen> createState() => _SaveDiaryScreenState();
}

class _SaveDiaryScreenState extends State<SaveDiaryScreen> {
  final _title = TextEditingController();
  final _words = TextEditingController();
  late CastleMemory _memory;
  DiaryWriter? _writer;
  var _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _memory = MemoryScope.of(context);
    if (_writer == null) {
      _writer = DiaryWriter(_memory, BrainScope.of(context), widget.day)..addListener(_heard);
      unawaited(_writer!.write());
    }
  }

  @override
  void dispose() {
    _writer?.dispose();
    _title.dispose();
    _words.dispose();
    super.dispose();
  }

  void _heard() {
    final writer = _writer!;
    setState(() {
      _title.text = writer.title;
      _words.text = writer.words;
    });
  }

  bool get _written => !_writer!.busy && (_title.text.trim().isNotEmpty || _words.text.trim().isNotEmpty);

  Future<void> _keep() async {
    final writer = _writer!;
    final earlier = writer.earlier;
    final memory = _memory;
    final page = await writer.keep(title: _title.text.trim(), words: _words.text.trim());
    if (!mounted) return;
    setState(() => _done = true);
    sayLine(
      context,
      'The page is in your diary.',
      action: 'Undo',
      onAction: () => unawaited(earlier == null ? memory.diary.remove(page.uid) : memory.diary.put(earlier)),
    );
    Navigator.pop(context);
  }

  /// A page that was written is not thrown away by a slip of the thumb.
  Future<void> _askBeforeLeaving() async {
    final keep = await showCastleSheet<bool>(context, (context) {
      final theme = CastleTheme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Keep this page?', style: theme.title),
          const SizedBox(height: 16),
          AccentButton(label: 'Keep it', onPressed: () => Navigator.pop(context, true)),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Throw it away', style: theme.body.copyWith(color: theme.textSoft)),
          ),
        ],
      );
    });
    if (keep == null || !mounted) return;
    if (keep) return _keep();
    setState(() => _done = true);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final writer = _writer!;
    return PopScope(
      canPop: _done || !_written,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_askBeforeLeaving());
      },
      child: CastlePage(
        title: 'Save diary',
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            if (writer.problem case final problem?)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(problem.words, style: theme.body),
                    const SizedBox(height: 12),
                    AccentButton(
                      label: 'Try again',
                      onPressed: () async {
                        if (await askToAgree(context) && mounted) await writer.write();
                      },
                    ),
                    if (problem.key)
                      TextButton(
                        onPressed: () =>
                            Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BrainScreen())),
                        child: Text('Her brain', style: theme.body.copyWith(color: theme.accent)),
                      ),
                  ],
                ),
              )
            else if (writer.busy)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Crystal(size: 32),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            '${_memory.companion.value?.name} is writing ${dayWords(widget.day, _memory.now()).toLowerCase()}...',
                            style: theme.bodySoft,
                          ),
                        ),
                      ],
                    ),
                    if (writer.title.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(writer.title, style: theme.title),
                    ],
                    if (writer.words.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(writer.words, style: theme.body.copyWith(height: 1.5)),
                    ],
                  ],
                ),
              )
            else ...[
              Text(
                [
                  if (writer.cutShort) 'It ended before the last word. You can finish it yourself.',
                  'Read it, and change what you like. It is kept only when you say so.',
                  if (writer.earlier != null) 'It takes the place of the earlier page of this day.',
                  if (writer.beside)
                    'This day already has a page, which was not sent. It stays as it is, and this one is kept beside '
                        'it.',
                ].join(' '),
                style: theme.bodySoft,
              ),
              const SizedBox(height: 16),
              GlassField(controller: _title, hint: 'Title', lines: 2, onChanged: (_) => setState(() {})),
              const SizedBox(height: 12),
              GlassField(controller: _words, hint: 'The day', lines: 24, onChanged: (_) => setState(() {})),
              if (writer.written.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                    // What the brain wrote, not what the member made of it.
                    onPressed: () => openAnswerReport(context, writer.written),
                    icon: Icon(Icons.flag_outlined, size: 19, color: theme.textSoft),
                    label: Text('Report', style: theme.bodySoft),
                  ),
                ),
              const SizedBox(height: 12),
              AccentButton(label: 'Keep it', onPressed: _written ? _keep : null),
            ],
          ],
        ),
      ),
    );
  }
}
