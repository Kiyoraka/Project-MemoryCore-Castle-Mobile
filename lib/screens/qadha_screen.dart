import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../numbers.dart';
import '../qadha/prayer.dart';
import '../qadha/prayer_card.dart';
import '../qadha/qadha_book.dart';
import '../qadha/qadha_sums.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../zikir/zikir_looks.dart' show FilledBar;
import 'calendar_screen.dart';
import 'qadha_add_screen.dart';
import 'qadha_entered_screen.dart';

Future<void> openQadha(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const QadhaScreen()));

/// Draws the sums, and again after each change.
class QadhaSumsBuilder extends StatelessWidget {
  const QadhaSumsBuilder({super.key, required this.builder});

  /// [sums] is null only until the first answer.
  final Widget Function(BuildContext context, QadhaSums? sums) builder;

  @override
  Widget build(BuildContext context) {
    final memory = MemoryScope.of(context);
    return ShelfBuilder<MissedPrayers>(
      shelf: memory.prayersMissed,
      question: (shelf) => shelf.all(),
      builder: (context, missed) => ShelfBuilder<ReplacedPrayer>(
        shelf: memory.prayersReplaced,
        question: (shelf) => shelf.all(),
        builder: (context, replaced) =>
            builder(context, missed == null || replaced == null ? null : QadhaSums(missed, replaced)),
      ),
    );
  }
}

/// The prayers left to replace. It only counts: it gives no ruling and says nothing about a day without any.
class QadhaScreen extends StatefulWidget {
  const QadhaScreen({super.key});

  @override
  State<QadhaScreen> createState() => _QadhaScreenState();
}

class _QadhaScreenState extends State<QadhaScreen> {
  late final _book = QadhaBook(MemoryScope.of(context));

  Future<void> _done(Prayer prayer) async {
    final made = await _book.replace(prayer);
    if (made == null || !mounted) return;
    sayLine(
      context,
      '${prayer.label} replaced.',
      action: 'Undo',
      onAction: () => unawaited(_book.memory.prayersReplaced.remove(made.uid)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kept = MemoryScope.of(context).preferences;
    final choices = QadhaChoices(kept);
    return CastlePage(
      title: 'Qadha',
      actions: const [CalendarButton()],
      body: QadhaSumsBuilder(
        builder: (context, sums) {
          if (sums == null) return const SizedBox.shrink();
          final any = sums.missed > 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              if (any) _LeftCard(sums) else const _NothingYet(),
              if (any)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: PrayerCard(
                    rows: [
                      for (final prayer in Prayer.values)
                        _PrayerRow(
                          prayer: prayer,
                          left: sums.leftOf(prayer),
                          onDone: sums.leftOf(prayer) == 0 ? null : () => _done(prayer),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              AccentButton(label: 'Add missed prayers', onPressed: () => openAddMissed(context)),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  MergeSemantics(
                    child: ListenableBuilder(
                      listenable: kept,
                      builder: (context, _) => SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                        title: Text('Show on Today', style: CastleTheme.of(context).body),
                        value: choices.onToday,
                        onChanged: (on) => unawaited(choices.setOnToday(on)),
                      ),
                    ),
                  ),
                  if (any)
                    GlassRow(
                      icon: Icons.format_list_bulleted_rounded,
                      label: 'What I entered',
                      onTap: () => openEntered(context),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NothingYet extends StatelessWidget {
  const _NothingYet();

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('A place to keep count', style: theme.title),
          const SizedBox(height: 8),
          Text(
            'Enter the prayers you missed, and tap Done each time you replace one. '
            'The page remembers how many are left.',
            style: theme.bodySoft,
          ),
        ],
      ),
    );
  }
}

/// How many are left in all, and how far the member has come.
class _LeftCard extends StatelessWidget {
  const _LeftCard(this.sums);

  final QadhaSums sums;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return MergeSemantics(
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: grouped(sums.left),
                  style: theme.number(46),
                  children: [TextSpan(text: ' left to replace', style: theme.bodySoft)],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledBar(filled: sums.replaced / sums.missed),
            const SizedBox(height: 8),
            Text('${grouped(sums.replaced)} of ${grouped(sums.missed)} replaced', style: theme.bodySoft),
            if (sums.left == 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('All that you entered is replaced. May it be accepted.', style: theme.body),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.prayer, required this.left, required this.onDone});

  final Prayer prayer;
  final int left;

  /// None when nothing is left; then the button rests.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 7, 14, 7),
        child: Row(
          children: [
            Expanded(
              child: NameAnd(
                prayer.label,
                strong: true,
                child: Text.rich(
                  TextSpan(
                    text: grouped(left),
                    style: theme.number(20),
                    children: [TextSpan(text: ' left', style: theme.bodySoft)],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _DoneButton(onPressed: onDone),
          ],
        ),
      ),
    );
  }
}

class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shape = BorderRadius.circular(24);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? 0.45 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: shape, gradient: theme.accentGradient),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: shape,
              onTap: onPressed,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_rounded, size: 20, color: theme.onAccent),
                    const SizedBox(width: 6),
                    Text('Done', style: theme.button),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The way to the page and what is left, when the member wants it on Today.
class QadhaTodayCard extends StatelessWidget {
  const QadhaTodayCard({super.key});

  @override
  Widget build(BuildContext context) {
    final kept = MemoryScope.of(context).preferences;
    return ListenableBuilder(
      listenable: kept,
      builder: (context, _) => !QadhaChoices(kept).onToday
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: 16),
              child: QadhaSumsBuilder(
                builder: (context, sums) => GlassGroup(
                  rows: [
                    GlassRow(
                      icon: Icons.mosque_outlined,
                      label: 'Qadha',
                      state: sums == null ? null : '${grouped(sums.left)} left',
                      onTap: () => openQadha(context),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
