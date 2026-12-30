import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../lataif/lataif_counter.dart';
import '../lataif/lataif_figure.dart';
import '../numbers.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass_chip.dart';
import '../widgets/round_button.dart';
import '../zikir/tremble.dart';
import 'calendar_screen.dart';
import 'lataif_settings_screen.dart';
import 'lataif_sheet.dart';
import 'lataif_warning.dart';
import 'warid_screens.dart';

/// The one way to the page. It asks first, until the member has accepted the warning on this phone.
Future<void> openLataif(BuildContext context) async {
  final choices = LataifChoices(MemoryScope.of(context).preferences);
  if (!choices.on) {
    if (!await askToEnterLataif(context)) return;
    await choices.setOn(true);
  }
  if (!context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const _LataifScreen()));
}

/// Counts zikir of the lataif. As on the zikir page, the whole page is the button.
class _LataifScreen extends StatefulWidget {
  const _LataifScreen();

  @override
  State<_LataifScreen> createState() => _LataifScreenState();
}

class _LataifScreenState extends State<_LataifScreen> with WidgetsBindingObserver {
  LataifCounter? _made;
  LataifCounter get _counter => _made!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _made ??= LataifCounter(MemoryScope.of(context));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _counter.turnDay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _made?.dispose();
    super.dispose();
  }

  Future<void> _addMany([int? own]) async {
    final many = own ?? await askHowMany(context);
    if (many == null || !mounted) return;
    final name = _counter.latifa.name;
    final back = _counter.add(many);
    sayLine(context, '${grouped(many)} added to $name.', action: 'Undo', onAction: back);
  }

  void _count() {
    // An Undo of something older is of no use once a new one is counted.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (_counter.count() && _counter.choices.trembles) unawaited(tremble());
  }

  void _startAgain() {
    final back = _counter.startAgain();
    sayLine(context, 'Started again', action: 'Undo', onAction: back);
  }

  void _choose(Latifa latifa) => unawaited(_counter.choices.setChosen(latifa.uid));

  Future<void> _openSettings() async {
    final left = await Navigator.push(context, MaterialPageRoute<bool>(builder: (_) => const LataifSettingsScreen()));
    if (!(left ?? false) || !mounted) return;
    sayLine(context, 'Lataif is off. What you counted stays.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'Lataif',
    actions: [
      const CalendarButton(),
      IconButton(
        tooltip: 'Settings',
        icon: Icon(Icons.tune_rounded, color: CastleTheme.of(context).textSoft),
        onPressed: _openSettings,
      ),
    ],
    body: ListenableBuilder(
      listenable: _counter,
      builder: (context, _) {
        if (!_counter.ready) return const SizedBox.shrink();
        final number = _counter.number;
        return Semantics(
          container: true,
          button: true,
          label: 'Count ${_counter.latifa.name}',
          value: number == null ? '${_counter.place}' : '${_counter.place} of $number',
          onTap: _count,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _count,
            child: LayoutBuilder(
              builder: (context, room) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: room.maxHeight, minWidth: room.maxWidth),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      LataifFigure(
                        list: _counter.list,
                        chosen: _counter.latifa.uid,
                        size: math.min(room.maxWidth, math.max(280, room.maxHeight * 0.5)),
                        onLight: _choose,
                        onElsewhere: _count,
                      ),
                      _Count(_counter),
                      _After(_counter, onAdd: _addMany),
                      _Under(_counter, onChoose: _choose, onAgain: _startAgain),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Adds many at once, and, when the counting is done, the way to write what came of it.
class _After extends StatelessWidget {
  const _After(this.counter, {required this.onAdd});

  final LataifCounter counter;
  final Future<void> Function([int? own]) onAdd;

  @override
  Widget build(BuildContext context) {
    final number = counter.number;
    final done = number == null ? counter.today > 0 : counter.rounds > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (number != null)
            GlassChip(label: 'Add ${grouped(number)}', selected: false, onTap: () => unawaited(onAdd(number))),
          GlassChip(label: number == null ? 'Add many' : 'Add other', selected: false, onTap: () => unawaited(onAdd())),
          if (done)
            GlassChip(
              label: 'Write warid',
              selected: true,
              onTap: () => unawaited(openWarid(context, latifa: counter.latifa, day: counter.day)),
            ),
        ],
      ),
    );
  }
}

/// The chosen latifa's name, and its count.
class _Count extends StatelessWidget {
  const _Count(this.counter);

  final LataifCounter counter;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final colour = counter.latifa.colour;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LatifaDot(colour == null ? null : Color(colour), size: 14),
              const SizedBox(width: 10),
              Flexible(child: Text(counter.latifa.name, style: theme.title)),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: grouped(counter.place),
                style: theme.number(56),
                children: [
                  if (counter.number case final number?)
                    TextSpan(
                      text: ' / ${grouped(number)}',
                      style: theme.title.copyWith(color: theme.textSoft),
                    ),
                ],
              ),
              textScaler: TextScaler.noScaling,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's count between the two ways back, the seven to choose from, and whose word comes first.
class _Under extends StatelessWidget {
  const _Under(this.counter, {required this.onChoose, required this.onAgain});

  final LataifCounter counter;
  final ValueChanged<Latifa> onChoose;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final begun = counter.place > 0;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Row(
            children: [
              RoundButton(tooltip: 'Undo', icon: Icons.undo_rounded, onPressed: begun ? counter.undo : null),
              Expanded(
                child: Text('Today ${grouped(counter.today)}', style: theme.bodySoft, textAlign: TextAlign.center),
              ),
              RoundButton(tooltip: 'Start again', icon: Icons.refresh_rounded, onPressed: begun ? onAgain : null),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              for (final (i, latifa) in counter.list.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                GlassChip(
                  label: latifa.name,
                  selected: latifa.uid == counter.latifa.uid,
                  onTap: () => onChoose(latifa),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Text(
            'For guidance only. Your mursyid\'s word comes first.',
            style: theme.tab,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
