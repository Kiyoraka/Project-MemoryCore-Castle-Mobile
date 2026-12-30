import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../numbers.dart';
import '../qadha/prayer_card.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';

Future<void> openEntered(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const QadhaEnteredScreen()));

/// "28 December 2026", or "1 January 2025 to 31 March 2025".
String _daysOf(MissedPrayers entry) => [
  for (final day in {entry.fromDay, entry.toDay}) dateWords(DateTime.parse(day)),
].join(' to ');

/// The missed prayers as they were entered, the newest first. A tap offers to remove one.
class QadhaEnteredScreen extends StatelessWidget {
  const QadhaEnteredScreen({super.key});

  Future<void> _open(BuildContext context, MissedPrayers entry) async {
    final shelf = MemoryScope.of(context).prayersMissed;
    final remove = await showCastleSheet<bool>(context, (_) => _EntrySheet(entry));
    if (remove != true) return;
    await shelf.remove(entry.uid);
    if (!context.mounted) return;
    sayLine(context, 'Removed.', action: 'Undo', onAction: () => unawaited(shelf.put(entry)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return CastlePage(
      title: 'What I entered',
      body: ShelfBuilder<MissedPrayers>(
        shelf: MemoryScope.of(context).prayersMissed,
        question: (shelf) => shelf.all(),
        builder: (context, entries) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (entries != null && entries.isEmpty) Text('Nothing entered.', style: theme.bodySoft),
            if (entries != null && entries.isNotEmpty)
              PrayerCard(
                rows: [
                  for (final entry in entries)
                    TapArea(
                      key: ValueKey(entry.uid),
                      onTap: () => _open(context, entry),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(entry.prayer.label, style: theme.button.copyWith(color: theme.text)),
                                  const SizedBox(height: 4),
                                  Text(_daysOf(entry), style: theme.bodySoft),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(grouped(entry.count), style: theme.number(20)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _EntrySheet extends StatelessWidget {
  const _EntrySheet(this.entry);

  final MissedPrayers entry;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${grouped(entry.count)} ${entry.prayer.label}', style: theme.title),
        const SizedBox(height: 4),
        Text(_daysOf(entry), style: theme.bodySoft),
        const SizedBox(height: 20),
        AccentButton(label: 'Remove', onPressed: () => Navigator.pop(context, true)),
      ],
    );
  }
}
