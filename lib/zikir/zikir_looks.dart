import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../theme/castle_theme.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';
import '../widgets/glass_chip.dart';
import 'zikir_counter.dart';
import 'zikir_paint.dart';

/// All that a look draws, and all that can be done on it.
@immutable
class ZikirFace {
  const ZikirFace({
    required this.list,
    required this.zikir,
    required this.number,
    required this.place,
    required this.rounds,
    required this.today,
    required this.arabic,
    required this.onChoose,
    required this.onList,
    required this.onUndo,
    required this.onAgain,
  });

  final List<Zikir> list;
  final Zikir zikir;
  final int number;
  final int place;
  final int rounds;
  final int today;

  /// Whether the Arabic is shown.
  final bool arabic;
  final ValueChanged<Zikir> onChoose;
  final VoidCallback onList;

  /// None while there is nothing to take back.
  final VoidCallback? onUndo;
  final VoidCallback? onAgain;
}

/// The middle of the zikir page in the look the member chose. The page around it does the counting.
class ZikirLookView extends StatelessWidget {
  const ZikirLookView({super.key, required this.look, required this.face});

  final ZikirLook look;
  final ZikirFace face;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: room.maxHeight, minWidth: room.maxWidth),
        child: switch (look) {
          ZikirLook.crystal => _CrystalLook(face, room.biggest),
          ZikirLook.beads => _BeadsLook(face, room.biggest),
          ZikirLook.quiet => _QuietLook(face, room.biggest),
        },
      ),
    ),
  );
}

/// Arabic, from right to left, with its vowels.
class ArabicWords extends StatelessWidget {
  const ArabicWords(this.words, {super.key, required this.size});

  final String words;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    words,
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
    locale: const Locale('ar'),
    style: CastleTheme.of(context).arabic(size),
  );
}

/// A count that stays inside its room, however large it grows.
class _Count extends StatelessWidget {
  const _Count(this.face, {required this.size, this.of = false});

  final ZikirFace face;
  final double size;
  final bool of;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          text: '${face.place}',
          style: theme.number(size),
          children: [
            if (of)
              TextSpan(
                text: ' / ${face.number}',
                style: theme.title.copyWith(color: theme.textSoft),
              ),
          ],
        ),
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(52),
        backgroundColor: theme.cardBottom,
        disabledBackgroundColor: theme.cardBottom,
        side: BorderSide(color: theme.cardEdge),
      ),
      icon: Icon(icon, color: onPressed == null ? theme.textFaint : theme.text),
    );
  }
}

class _CrystalLook extends StatelessWidget {
  const _CrystalLook(this.face, this.room);

  final ZikirFace face;
  final Size room;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final ring = math.min(room.width * 0.69, room.height * 0.42);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            children: [
              if (face.arabic && face.zikir.arabic.isNotEmpty) ArabicWords(face.zikir.arabic, size: 34),
              Text(face.zikir.name, style: theme.title, textAlign: TextAlign.center),
              if (face.zikir.meaning.isNotEmpty)
                Text(face.zikir.meaning, style: theme.bodySoft, textAlign: TextAlign.center),
            ],
          ),
        ),
        SizedBox.square(
          dimension: ring,
          child: CustomPaint(
            painter: RingPainter(theme, face.place / face.number),
            child: Padding(
              padding: EdgeInsets.all(ring * 0.13),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Crystal(size: ring * 0.36),
                  SizedBox(height: ring * 0.05),
                  _Count(face, size: ring * 0.2, of: true),
                ],
              ),
            ),
          ),
        ),
        Column(
          children: [
            Text('Tap anywhere to count', style: theme.bodySoft),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  _RoundButton(tooltip: 'Undo', icon: Icons.undo_rounded, onPressed: face.onUndo),
                  Expanded(
                    child: Text('Today ${face.today}', style: theme.bodySoft, textAlign: TextAlign.center),
                  ),
                  _RoundButton(tooltip: 'Start again', icon: Icons.refresh_rounded, onPressed: face.onAgain),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  for (final (i, z) in face.list.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    GlassChip(label: z.name, selected: z.uid == face.zikir.uid, onTap: () => face.onChoose(z)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BeadsLook extends StatelessWidget {
  const _BeadsLook(this.face, this.room);

  final ZikirFace face;
  final Size room;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final ring = math.min(room.width, room.height * 0.56);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: GlassCard(
            padding: EdgeInsets.zero,
            child: TapArea(
              radius: theme.cardRadius,
              onTap: face.onList,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(face.zikir.name, style: theme.title),
                          if (face.zikir.meaning.isNotEmpty) Text(face.zikir.meaning, style: theme.bodySoft),
                        ],
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, color: theme.accent, size: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox.square(
          dimension: ring,
          child: CustomPaint(
            painter: BeadsPainter(theme, BeadsPainter.litAt(face.place, face.number)),
            child: Center(
              child: SizedBox(
                width: ring * 0.62,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (face.arabic && face.zikir.arabic.isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: ring * 0.32),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: ring * 0.62),
                            child: ArabicWords(face.zikir.arabic, size: 28),
                          ),
                        ),
                      ),
                    _Count(face, size: ring * 0.165),
                    Text('of ${face.number}', style: theme.bodySoft, textScaler: TextScaler.noScaling),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Row(
            children: [
              _RoundButton(tooltip: 'Undo', icon: Icons.undo_rounded, onPressed: face.onUndo),
              const SizedBox(width: 10),
              Expanded(
                child: NumberCard(label: 'Rounds', number: '${face.rounds}'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NumberCard(label: 'Today', number: '${face.today}'),
              ),
              const SizedBox(width: 10),
              _RoundButton(tooltip: 'Start again', icon: Icons.refresh_rounded, onPressed: face.onAgain),
            ],
          ),
        ),
      ],
    );
  }
}

/// A small card with one number and what it is.
class NumberCard extends StatelessWidget {
  const NumberCard({super.key, required this.label, required this.number});

  final String label;
  final String number;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return MergeSemantics(
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: theme.bodySoft),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(number, style: theme.title),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuietLook extends StatefulWidget {
  const _QuietLook(this.face, this.room);

  final ZikirFace face;
  final Size room;

  @override
  State<_QuietLook> createState() => _QuietLookState();
}

class _QuietLookState extends State<_QuietLook> {
  late final _cards = PageController(viewportFraction: 0.78, initialPage: math.max(0, _at));

  int get _at => widget.face.list.indexWhere((z) => z.uid == widget.face.zikir.uid);

  @override
  void didUpdateWidget(_QuietLook old) {
    super.didUpdateWidget(old);
    // Chosen elsewhere, or the list changed: the cards follow. A swipe has brought them there already.
    if (_cards.hasClients && _at >= 0 && _cards.page!.round() != _at && !_cards.position.isScrollingNotifier.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _cards.hasClients) _cards.jumpToPage(_at);
      });
    }
  }

  @override
  void dispose() {
    _cards.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final face = widget.face;
    final left = face.number - face.place;
    final cardHeight = MediaQuery.textScalerOf(context).scale(face.arabic ? 196 : 104).clamp(0.0, 320.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          children: [
            const SizedBox(height: 8),
            SizedBox(
              height: cardHeight,
              child: PageView(
                controller: _cards,
                onPageChanged: (i) => face.onChoose(face.list[i]),
                children: [
                  for (final z in face.list)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: GlassCard(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: widget.room.width * 0.68),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (face.arabic && z.arabic.isNotEmpty) ArabicWords(z.arabic, size: 32),
                                  Text(z.name, style: theme.title, textAlign: TextAlign.center),
                                  if (z.meaning.isNotEmpty)
                                    Text(z.meaning, style: theme.bodySoft, textAlign: TextAlign.center),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final z in face.list)
                    CircleAvatar(radius: 3, backgroundColor: z.uid == face.zikir.uid ? theme.accent : theme.cardEdge),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: Column(
            children: [
              _Count(face, size: math.min(150, widget.room.height * 0.22)),
              const SizedBox(height: 20),
              FilledBar(filled: face.place / face.number),
              const SizedBox(height: 10),
              Text(
                left == 0 ? '${face.number} reached' : '$left more to ${face.number}',
                style: theme.bodySoft,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        Column(
          children: [
            Text(
              'The whole page counts, eyes closed.',
              style: theme.bodySoft.copyWith(color: theme.textFaint),
              textAlign: TextAlign.center,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                children: [
                  for (final (label, does) in [('Undo', face.onUndo), ('Start again', face.onAgain)])
                    TextButton(
                      onPressed: does,
                      style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                      child: Text(
                        label,
                        style: theme.body.copyWith(color: does == null ? theme.textFaint : theme.textSoft),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A thin line that fills from the left. [filled] goes from 0 to 1.
class FilledBar extends StatelessWidget {
  const FilledBar({super.key, required this.filled});

  final double filled;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shape = BorderRadius.circular(3);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: shape, color: theme.divider),
      child: SizedBox(
        height: 6,
        width: double.infinity,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: filled.clamp(0, 1).toDouble(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              gradient: LinearGradient(colors: [theme.accent, theme.accentEnd]),
            ),
          ),
        ),
      ),
    );
  }
}
