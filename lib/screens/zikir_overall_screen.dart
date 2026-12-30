import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../numbers.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../zikir/zikir_looks.dart';
import '../zikir/zikir_totals.dart';

Future<void> openZikirOverall(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ZikirOverallScreen()));

/// Draws the totals, and again after each count and each change of the list.
class ZikirTotalsBuilder extends StatelessWidget {
  const ZikirTotalsBuilder({super.key, required this.builder});

  /// [totals] is null only until the first answer.
  final Widget Function(BuildContext context, ZikirTotals? totals, List<Zikir> list) builder;

  @override
  Widget build(BuildContext context) {
    final memory = MemoryScope.of(context);
    return ShelfBuilder<Zikir>(
      shelf: memory.zikir,
      question: (shelf) => shelf.all(),
      builder: (context, list) => ShelfBuilder<ZikirDay>(
        shelf: memory.zikirDays,
        question: (shelf) => shelf.all(),
        builder: (context, days) =>
            builder(context, days == null ? null : ZikirTotals(days, memory.now()), list ?? const []),
      ),
    );
  }
}

/// "since 1 November 2026", or that nothing was counted yet.
String sinceWords(ZikirTotals totals) => switch (totals.since) {
  final day? => 'since ${dateWords(DateTime.parse(day))}',
  null => 'Nothing counted yet',
};

/// Everything counted, and how much of it each zikir is.
class ZikirOverallScreen extends StatelessWidget {
  const ZikirOverallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return CastlePage(
      title: 'Overall',
      body: ZikirTotalsBuilder(
        builder: (context, totals, list) {
          if (totals == null) return const SizedBox.shrink();
          final shares = totals.named(list);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(grouped(totals.all), style: theme.number(56)),
              ),
              const SizedBox(height: 4),
              Text(sinceWords(totals), style: theme.bodySoft, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: NumberCard(label: 'This week', number: grouped(totals.thisWeek)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: NumberCard(label: 'This month', number: grouped(totals.thisMonth)),
                  ),
                ],
              ),
              if (shares.isNotEmpty) ...[
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      for (final share in shares)
                        MergeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(share.name, style: theme.body)),
                                    const SizedBox(width: 12),
                                    Text(grouped(share.count), style: theme.body),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                FilledBar(
                                  filled: share.count / shares.map((s) => s.count).reduce((a, b) => a > b ? a : b),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
