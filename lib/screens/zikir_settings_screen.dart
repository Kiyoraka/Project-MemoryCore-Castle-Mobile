import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../numbers.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_chip.dart';
import '../zikir/zikir_counter.dart';
import '../zikir/zikir_looks.dart';
import '../zikir/zikir_totals.dart';
import 'zikir_overall_screen.dart';
import 'zikir_screen.dart';
import 'zikir_sheet.dart';

/// What was counted, and how the zikir page looks and counts.
class ZikirSettingsScreen extends StatelessWidget {
  const ZikirSettingsScreen({super.key});

  static const _usual = [33, 100];

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final kept = MemoryScope.of(context).preferences;
    final choices = ZikirChoices(kept);
    return CastlePage(
      title: 'Zikir',
      body: ZikirTotalsBuilder(
        builder: (context, totals, list) => ListenableBuilder(
          listenable: kept,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              if (totals != null) _OverallCard(totals: totals, list: list),
              const SizedBox(height: 16),
              AccentButton(label: 'Open Zikir', onPressed: () => openZikir(context)),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  _Switch(label: 'Show on Today', value: choices.onToday, onChanged: choices.setOnToday),
                  GlassRow(
                    icon: Icons.format_list_bulleted_rounded,
                    label: 'My zikir',
                    state: '${list.length}',
                    onTap: () =>
                        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MyZikirScreen())),
                  ),
                ],
              ),
              _Heading('Look', theme),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, look) in ZikirLook.values.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _LookCard(
                        look: look,
                        list: list,
                        selected: look == choices.look,
                        onTap: () => unawaited(choices.setLook(look)),
                      ),
                    ),
                  ],
                ],
              ),
              _Heading('My number', theme),
              Row(
                children: [
                  for (final number in _usual) ...[
                    Expanded(
                      child: GlassChip(
                        label: '$number',
                        selected: choices.number == number,
                        onTap: () => unawaited(choices.setNumber(number)),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: GlassChip(
                      label: _usual.contains(choices.number) ? 'Own' : 'Own: ${choices.number}',
                      selected: !_usual.contains(choices.number),
                      onTap: () async {
                        final number = await askNumber(context, choices.number);
                        if (number != null) await choices.setNumber(number);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  _Switch(label: 'Vibrate at my number', value: choices.trembles, onChanged: choices.setTrembles),
                  _Switch(label: 'Show the Arabic', value: choices.arabic, onChanged: choices.setArabic),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.words, this.theme);

  final String words;
  final CastleTheme theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
    child: Semantics(header: true, child: Text(words, style: theme.title)),
  );
}

class _Switch extends StatelessWidget {
  const _Switch({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final Future<void> Function(bool on) onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Text(label, style: CastleTheme.of(context).body),
      value: value,
      onChanged: (on) => unawaited(onChanged(on)),
    ),
  );
}

/// All that was counted, with today and this month beside it, and a line that shows each zikir's share.
class _OverallCard extends StatelessWidget {
  const _OverallCard({required this.totals, required this.list});

  final ZikirTotals totals;
  final List<Zikir> list;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shares = totals.named(list);
    return GlassCard(
      padding: EdgeInsets.zero,
      child: TapArea(
        radius: theme.cardRadius,
        onTap: () => openZikirOverall(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Overall', style: theme.title)),
                  Icon(Icons.chevron_right_rounded, color: theme.textSoft),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(grouped(totals.all), style: theme.number(40)),
              ),
              const SizedBox(height: 4),
              Text(sinceWords(totals), style: theme.bodySoft),
              const SizedBox(height: 8),
              Wrap(
                spacing: 20,
                children: [
                  for (final (label, count) in [('Today', totals.today), ('This month', totals.thisMonth)])
                    Text.rich(
                      TextSpan(
                        text: '$label ',
                        style: theme.bodySoft,
                        children: [TextSpan(text: grouped(count), style: theme.body)],
                      ),
                    ),
                ],
              ),
              if (shares.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Row(
                      spacing: 2,
                      children: [
                        for (final (i, share) in shares.indexed)
                          Expanded(
                            flex: share.count,
                            child: ColoredBox(
                              color: theme.marks[i % theme.marks.length],
                              child: const SizedBox(height: 8),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A look as it truly is, drawn small.
class _LookCard extends StatelessWidget {
  const _LookCard({required this.look, required this.list, required this.selected, required this.onTap});

  final ZikirLook look;
  final List<Zikir> list;
  final bool selected;
  final VoidCallback onTap;

  static const _page = Size(360, 600);

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final (at, place, number) = switch (look) {
      ZikirLook.crystal => (0, 12, 33),
      ZikirLook.beads => (1, 21, 33),
      ZikirLook.quiet => (3, 64, 100),
    };
    return Semantics(
      selected: selected,
      child: TapArea(
        radius: 20,
        onTap: onTap,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: _page.aspectRatio,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: theme.backdropBottom),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: selected ? theme.accent : theme.cardEdge, width: selected ? 2 : 1),
                ),
                child: list.isEmpty
                    ? null
                    : ExcludeFocus(
                        child: ExcludeSemantics(
                          child: IgnorePointer(
                            child: FittedBox(
                              child: SizedBox.fromSize(
                                size: _page,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 18),
                                  child: MediaQuery.withNoTextScaling(
                                    child: ZikirLookView(
                                      look: look,
                                      face: ZikirFace(
                                        list: list,
                                        zikir: list[at % list.length],
                                        number: number,
                                        place: place,
                                        rounds: 2,
                                        today: number * 2 + place,
                                        arabic: true,
                                        onChoose: (_) {},
                                        onList: () {},
                                        onUndo: () {},
                                        onAgain: () {},
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              look.label,
              style: theme.bodySoft.copyWith(color: selected ? theme.accent : theme.textSoft),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

/// The five and the member's own. A tap changes one.
class MyZikirScreen extends StatelessWidget {
  const MyZikirScreen({super.key});

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'My zikir',
    body: ShelfBuilder<Zikir>(
      shelf: MemoryScope.of(context).zikir,
      question: (shelf) => shelf.all(),
      builder: (context, list) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          GlassGroup(
            rows: [
              for (final z in list ?? const <Zikir>[])
                ZikirRow(
                  zikir: z,
                  onTap: () => openZikirSheet(context, zikir: z),
                ),
            ],
          ),
          const SizedBox(height: 16),
          AccentButton(label: 'Add my own', onPressed: () => openZikirSheet(context)),
        ],
      ),
    ),
  );
}
