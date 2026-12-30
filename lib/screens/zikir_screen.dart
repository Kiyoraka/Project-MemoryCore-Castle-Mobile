import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../zikir/tremble.dart';
import '../zikir/zikir_counter.dart';
import '../zikir/zikir_looks.dart';
import 'zikir_overall_screen.dart';
import 'zikir_sheet.dart';

Future<void> openZikir(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ZikirScreen()));

/// Counts zikir. The whole page is the button, so it can be done with closed eyes.
class ZikirScreen extends StatefulWidget {
  const ZikirScreen({super.key});

  @override
  State<ZikirScreen> createState() => _ZikirScreenState();
}

class _ZikirScreenState extends State<ZikirScreen> with WidgetsBindingObserver {
  ZikirCounter? _made;
  ZikirCounter get _counter => _made!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _made ??= ZikirCounter(MemoryScope.of(context));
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

  void _count() {
    if (_counter.count() && _counter.choices.trembles) unawaited(tremble());
  }

  void _startAgain() {
    final back = _counter.startAgain();
    sayLine(context, 'Started again', action: 'Undo', onAction: back);
  }

  void _choose(Zikir zikir) => unawaited(_counter.choices.setChosen(zikir.uid));

  Future<void> _openList() async {
    final chosen = await Navigator.push(
      context,
      MaterialPageRoute<Zikir>(builder: (_) => ZikirChooseScreen(chosen: _counter.zikir.uid)),
    );
    if (chosen != null) _choose(chosen);
  }

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'Zikir',
    actions: [
      IconButton(
        tooltip: 'Overall',
        icon: Icon(Icons.history_rounded, color: CastleTheme.of(context).textSoft),
        onPressed: () => openZikirOverall(context),
      ),
    ],
    body: ListenableBuilder(
      listenable: _counter,
      builder: (context, _) {
        if (!_counter.ready) return const SizedBox.shrink();
        final begun = _counter.place > 0;
        return Semantics(
          container: true,
          button: true,
          label: 'Count ${_counter.zikir.name}',
          value: '${_counter.place} of ${_counter.number}',
          onTap: _count,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _count,
            child: ZikirLookView(
              look: _counter.choices.look,
              face: ZikirFace(
                list: _counter.list,
                zikir: _counter.zikir,
                number: _counter.number,
                place: _counter.place,
                rounds: _counter.rounds,
                today: _counter.today,
                arabic: _counter.choices.arabic,
                onChoose: _choose,
                onList: _openList,
                onUndo: begun ? _counter.undo : null,
                onAgain: begun ? _startAgain : null,
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// The list to choose one from.
class ZikirChooseScreen extends StatelessWidget {
  const ZikirChooseScreen({super.key, required this.chosen});

  final String chosen;

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'Zikir',
    body: ShelfBuilder<Zikir>(
      shelf: MemoryScope.of(context).zikir,
      question: (shelf) => shelf.all(),
      builder: (context, list) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          GlassGroup(
            rows: [
              for (final z in list ?? const <Zikir>[])
                ZikirRow(zikir: z, chosen: z.uid == chosen, onTap: () => Navigator.pop(context, z)),
            ],
          ),
          const SizedBox(height: 16),
          AccentButton(label: 'Add my own', onPressed: () => openZikirSheet(context)),
        ],
      ),
    ),
  );
}

/// One zikir in a list: its name and meaning, and its Arabic. With [chosen] it also shows whether it is the one.
class ZikirRow extends StatelessWidget {
  const ZikirRow({super.key, required this.zikir, this.chosen, required this.onTap});

  final Zikir zikir;
  final bool? chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Semantics(
      selected: chosen,
      child: TapArea(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              if (chosen case final chosen?) ...[
                Icon(
                  chosen ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: chosen ? theme.accent : theme.textSoft,
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(zikir.name, style: theme.body.copyWith(fontWeight: FontWeight.w600)),
                    if (zikir.meaning.isNotEmpty) Text(zikir.meaning, style: theme.bodySoft),
                    if (zikir.target case final target?) Text('$target each round', style: theme.bodySoft),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: ArabicWords(zikir.arabic, size: 21)),
            ],
          ),
        ),
      ),
    );
  }
}
