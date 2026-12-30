import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../lataif/lataif_figure.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import 'keeps_on_leave.dart';

/// Opens the warid of a latifa on a day: the one already written, or an empty page.
Future<void> openWarid(BuildContext context, {required Latifa latifa, required String day}) async {
  final kept = await MemoryScope.of(context).warid.all(where: 'latifa = ? AND day = ?', args: [latifa.uid, day]);
  if (!context.mounted) return;
  await openWrittenWarid(context, latifa, kept.lastOrNull ?? Warid(latifa: latifa.uid, day: day, words: ''));
}

Future<void> openWrittenWarid(BuildContext context, Latifa latifa, Warid warid) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => WaridScreen(latifa: latifa, warid: warid),
  ),
);

/// What came to the member's heart, in their own words. It is kept when it is left. The app says nothing about it.
class WaridScreen extends StatefulWidget {
  const WaridScreen({super.key, required this.latifa, required this.warid});

  final Latifa latifa;
  final Warid warid;

  @override
  State<WaridScreen> createState() => _WaridScreenState();
}

class _WaridScreenState extends State<WaridScreen> with KeepsOnLeave {
  late final _words = TextEditingController(text: widget.warid.words);

  /// As it is kept now; none while nothing is.
  late Warid? _kept = widget.warid.words.isEmpty ? null : widget.warid;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Future<void> keep() async {
    final words = _words.text.trim();
    if (words.isEmpty) {
      if (_kept != null) await memory.warid.remove(widget.warid.uid);
      _kept = null;
    } else if (words != _kept?.words) {
      final warid = _kept = Warid(
        uid: widget.warid.uid,
        latifa: widget.warid.latifa,
        day: widget.warid.day,
        words: words,
      );
      await memory.warid.put(warid);
    }
  }

  Future<void> _delete() async {
    final kept = _kept;
    final memory = this.memory;
    leaveWithoutKeeping();
    if (kept == null) return;
    sayLine(context, 'Warid deleted.', action: 'Undo', onAction: () => unawaited(memory.warid.put(kept)));
    await memory.warid.remove(kept.uid);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return keepingScope(
      CastlePage(
        title: 'Warid',
        actions: [
          if (_kept != null)
            IconButton(
              tooltip: 'Delete warid',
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
            WaridHead(latifa: widget.latifa, day: widget.warid.day),
            const SizedBox(height: 12),
            GlassCard(
              child: TextField(
                controller: _words,
                style: theme.body,
                minLines: 8,
                maxLines: null,
                autofocus: _kept == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write your warid',
                  hintStyle: theme.body.copyWith(color: theme.textFaint),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Only for you, and for your mursyid if you wish to tell him. It is never sent to the AI.',
              style: theme.bodySoft,
            ),
          ],
        ),
      ),
    );
  }
}

/// Whose warid it is, and of which day.
class WaridHead extends StatelessWidget {
  const WaridHead({super.key, required this.latifa, required this.day});

  final Latifa latifa;
  final String day;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Row(
      children: [
        LatifaDot(latifa.colour == null ? null : Color(latifa.colour!), size: 14),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: latifa.name,
              style: theme.button.copyWith(color: theme.text),
              children: [TextSpan(text: '  ${dayWords(day, MemoryScope.of(context).now())}', style: theme.bodySoft)],
            ),
          ),
        ),
      ],
    );
  }
}

/// Every warid that was written, the newest day first.
class MyWaridScreen extends StatelessWidget {
  const MyWaridScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    return CastlePage(
      title: 'My warid',
      body: ShelfBuilder<Latifa>(
        shelf: memory.lataif,
        question: (shelf) => shelf.all(),
        builder: (context, lataif) => ShelfBuilder<Warid>(
          shelf: memory.warid,
          question: (shelf) => shelf.all(),
          builder: (context, written) {
            if (lataif == null || written == null) return const SizedBox.shrink();
            final byUid = {for (final latifa in lataif) latifa.uid: latifa};
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (written.isEmpty)
                  Text('Nothing written yet. When you finish counting, you can write it there.', style: theme.bodySoft),
                for (final warid in written)
                  if (byUid[warid.latifa] case final latifa?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GlassCard(
                        padding: EdgeInsets.zero,
                        child: TapArea(
                          radius: theme.cardRadius,
                          onTap: () => openWrittenWarid(context, latifa, warid),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                WaridHead(latifa: latifa, day: warid.day),
                                const SizedBox(height: 8),
                                Text(warid.words, style: theme.body, maxLines: 4, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}
