import 'package:material_ui/material_ui.dart';

import '../brain/brain.dart';
import '../brain/chosen_brain.dart';
import '../brain/consent.dart';
import '../data/castle_memory.dart';
import '../data/memory_scope.dart';
import '../manual.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/key_sheet.dart';
import 'what_goes_screen.dart';

/// Asks for a brain's key, tries it once, and chooses its first model.
Future<void> openBrainKeySheet(BuildContext context, BrainMaker maker) {
  final brain = BrainScope.of(context)(maker);
  final chosen = ChosenBrain(MemoryScope.of(context));
  return openKeySheet(
    context,
    maker.key,
    manualPage: Manual.aiKey,
    about:
        'A key from your own ${maker.label} account. Each message uses a little of your credit there. '
        'A chat subscription is not a key.',
    test: (key) async {
      try {
        final models = await brain.models(key);
        final before = chosen.model;
        // A new key for the same brain keeps the model that was chosen, when it may still be used.
        final same = models.where((m) => m.id == before?.id).firstOrNull;
        await chosen.choose(maker, same ?? models.first);
        return null;
      } on BrainProblem catch (e) {
        return e.words;
      }
    },
  );
}

/// The two brains to choose from. A tap asks for a key when there is none yet, and changes to it when there is.
class BrainChoice extends StatelessWidget {
  const BrainChoice({super.key, required this.memory, required this.onTap});

  final CastleMemory memory;
  final ValueChanged<BrainMaker> onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([memory.keys, memory.preferences]),
    builder: (context, _) {
      final now = ChosenBrain(memory).maker;
      return GlassGroup(
        rows: [
          for (final maker in BrainMaker.values)
            GlassRow(
              icon: maker == now ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              label: maker.label,
              state: switch (memory.keys.tail(maker.key)) {
                null => 'Add a key',
                '' => 'Key kept',
                final tail => '...$tail',
              },
              onTap: () => onTap(maker),
            ),
        ],
      );
    },
  );
}

/// Her brain: whose, which model, and the key.
class BrainScreen extends StatefulWidget {
  const BrainScreen({super.key});

  @override
  State<BrainScreen> createState() => _BrainScreenState();
}

class _BrainScreenState extends State<BrainScreen> {
  late CastleMemory _memory;
  List<BrainModel>? _models;
  String? _problem;
  (BrainMaker, int)? _asked;

  bool get _diary => Consent(_memory.preferences).diary;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _memory = MemoryScope.of(context);
    _ask();
  }

  /// Asks for the live list, once for each brain and key.
  Future<void> _ask() async {
    final maker = ChosenBrain(_memory).maker;
    if (maker == null) return;
    final about = (maker, _memory.keys.version(maker.key));
    if (about == _asked) return;
    _asked = about;
    final brain = BrainScope.of(context)(maker);
    setState(() => _models = _problem = null);
    List<BrainModel>? models;
    String? problem;
    try {
      final key = await _memory.keys.read(maker.key);
      if (key == null) throw const BrainProblem('This phone cannot open the key any more. Add it again.', key: true);
      models = await brain.models(key);
    } on BrainProblem catch (e) {
      problem = e.words;
    }
    if (!mounted || about != _asked) return;
    setState(() {
      _models = models;
      _problem = problem;
    });
  }

  Future<void> _tap(BrainMaker maker) async {
    final chosen = ChosenBrain(_memory);
    if (!_memory.keys.has(maker.key) || maker == chosen.maker) {
      await openBrainKeySheet(context, maker);
    } else {
      final brain = BrainScope.of(context)(maker);
      try {
        final key = await _memory.keys.read(maker.key);
        if (key == null) throw const BrainProblem('Add the key again: this phone cannot open it any more.');
        await chosen.choose(maker, (await brain.models(key)).first);
      } on BrainProblem catch (e) {
        if (mounted) sayLine(context, e.words);
      }
    }
    if (mounted) await _ask();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final chosen = ChosenBrain(_memory);
    return CastlePage(
      title: 'Her brain',
      body: ListenableBuilder(
        listenable: Listenable.merge([_memory.keys, _memory.preferences]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              'Your companion thinks with your own key. With each message, the newest part of your talk, its name and '
              'yours, its character, ${_diary ? 'your three newest diary pages ' : ''}and your open reminders go from '
              'this phone to the one you choose. Saving the diary sends that day\'s talk there too'
              '${_diary ? ', and the page it wrote before' : ''}. You are asked before the first time.',
              style: theme.bodySoft,
            ),
            const SizedBox(height: 16),
            BrainChoice(memory: _memory, onTap: _tap),
            const SizedBox(height: 16),
            const GlassGroup(rows: [DiarySwitch()]),
            if (chosen.maker != null) ...[
              const SizedBox(height: 24),
              Text('Model', style: theme.title),
              const SizedBox(height: 4),
              Text('A stronger model costs more for each answer.', style: theme.bodySoft),
              const SizedBox(height: 12),
              if (_problem case final problem?)
                GlassCard(child: Text(problem, style: theme.body))
              else if (_models == null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: CircularProgressIndicator(color: theme.accent),
                  ),
                )
              else
                GlassGroup(
                  rows: [
                    for (final model in _models!)
                      GlassRow(
                        icon: model.id == chosen.model?.id
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        label: model.name,
                        onTap: () => chosen.choose(chosen.maker!, model),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// How the row in Settings says it.
String brainLine(CastleMemory memory) {
  final chosen = ChosenBrain(memory);
  return chosen.maker == null ? 'No key' : chosen.model?.name ?? chosen.maker!.label;
}
