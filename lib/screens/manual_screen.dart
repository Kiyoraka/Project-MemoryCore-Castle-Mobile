import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../links.dart';
import '../manual.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';

void openManual(BuildContext context) =>
    unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ManualScreen())));

void openManualPage(BuildContext context, String id) =>
    unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ManualPageScreen(id: id))));

/// The list of chapters.
class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen> {
  final _pages = Future.wait(Manual.pages.map(Manual.read));

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'User manual',
    body: FutureBuilder(
      future: _pages,
      builder: (context, pages) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          if (pages.data case final pages?)
            GlassGroup(
              rows: [
                for (final page in pages)
                  GlassRow(
                    icon: page.title.startsWith('How to') ? Icons.key_rounded : Icons.menu_book_outlined,
                    label: page.title,
                    onTap: () => openManualPage(context, page.id),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

class ManualPageScreen extends StatefulWidget {
  const ManualPageScreen({super.key, required this.id});

  final String id;

  @override
  State<ManualPageScreen> createState() => _ManualPageScreenState();
}

class _ManualPageScreenState extends State<ManualPageScreen> {
  late final _page = Manual.read(widget.id);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _page,
    builder: (context, page) => CastlePage(
      title: page.data?.title ?? '',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          for (final part in page.data?.parts ?? const <ManualPart>[])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _Part(part: part),
            ),
        ],
      ),
    ),
  );
}

class _Part extends StatelessWidget {
  const _Part({required this.part});

  final ManualPart part;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final body = theme.body.copyWith(height: 1.5);
    return switch (part) {
      ManualText(:final words) => _Marked(words, style: body),
      ManualStep(:final number, :final words) => _marked(
        CircleAvatar(
          radius: 13,
          backgroundColor: theme.accentStart,
          child: Text('$number', style: theme.tab.copyWith(color: theme.onAccent)),
        ),
        words,
        body,
      ),
      ManualPoint(:final words) => _marked(
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 9, right: 9),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: theme.accent),
            child: const SizedBox.square(dimension: 8),
          ),
        ),
        words,
        body,
      ),
      ManualTip(:final words) => GlassCard(
        padding: const EdgeInsets.all(16),
        child: _marked(Icon(Icons.info_outline_rounded, size: 22, color: theme.accent), words, theme.bodySoft),
      ),
      ManualPicture(:final file, :final about) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.cardEdge),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset('${Manual.folder}/pictures/$file', semanticLabel: about),
            ),
          ),
        ),
      ),
      ManualLink(:final address, :final label) => GlassGroup(
        rows: [
          GlassRow(
            icon: Icons.open_in_new_rounded,
            label: label,
            onTap: () async {
              if (!await openLink(address) && context.mounted) sayLine(context, 'No browser could open $address');
            },
          ),
        ],
      ),
    };
  }

  Widget _marked(Widget mark, String words, TextStyle style) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      mark,
      const SizedBox(width: 14),
      Expanded(child: _Marked(words, style: style)),
    ],
  );
}

/// Words with `**strong**` and `*said*` parts.
class _Marked extends StatelessWidget {
  const _Marked(this.words, {required this.style});

  final String words;
  final TextStyle style;

  static final _marks = RegExp(r'\*\*(.+?)\*\*|\*(.+?)\*');

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in _marks.allMatches(words)) {
      spans.add(TextSpan(text: words.substring(at, m.start)));
      spans.add(
        m[1] != null
            ? TextSpan(
                text: m[1],
                style: const TextStyle(fontWeight: FontWeight.w700, fontVariations: [FontVariation.weight(700)]),
              )
            : TextSpan(
                text: m[2],
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
      );
      at = m.end;
    }
    spans.add(TextSpan(text: words.substring(at)));
    return Text.rich(TextSpan(children: spans), style: style);
  }
}
