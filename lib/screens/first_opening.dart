import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brain/chosen_brain.dart';
import '../data/backup.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../files.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';
import 'backup_screen.dart';
import 'brain_screen.dart';
import 'companion_form.dart';

/// The first time the app is opened: who the companion is, and its brain, or Later.
class FirstOpening extends StatefulWidget {
  const FirstOpening({super.key, this.files = const PhoneFiles()});

  final PhoneFiles files;

  @override
  State<FirstOpening> createState() => _FirstOpeningState();
}

class _FirstOpeningState extends State<FirstOpening> with RestorationMixin {
  final _name = RestorableTextEditingController();
  final _member = RestorableTextEditingController();
  final _character = RestorableTextEditingController(text: characterStarts['Warm']);
  final _atBrain = RestorableBool(false);

  @override
  String get restorationId => 'first_opening';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_name, 'name');
    registerForRestoration(_member, 'member');
    registerForRestoration(_character, 'character');
    registerForRestoration(_atBrain, 'at_brain');
  }

  @override
  void dispose() {
    _name.dispose();
    _member.dispose();
    _character.dispose();
    _atBrain.dispose();
    super.dispose();
  }

  bool get _named => _name.value.text.trim().isNotEmpty && _member.value.text.trim().isNotEmpty;

  /// Once the companion is kept, the app opens by itself.
  Future<void> _finish() => MemoryScope.of(context).companion.save(
    Companion(
      name: _name.value.text.trim(),
      memberName: _member.value.text.trim(),
      character: _character.value.text.trim(),
    ),
  );

  Future<void> _fromBackup() async {
    final backup = Backup(MemoryScope.of(context));
    try {
      final bytes = await widget.files.open();
      if (bytes == null) return;
      final file = await backup.read(bytes);
      if (!mounted || !await askToBringBack(context, file)) return;
      await backup.bringBack(file);
    } on BackupProblem catch (e) {
      if (mounted) sayLine(context, e.words);
    } on PlatformException catch (e) {
      if (mounted) sayLine(context, e.message ?? 'The file could not be used.');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_atBrain.value,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _atBrain.value = false);
    },
    child: _atBrain.value ? _brain(context) : _companion(context),
  );

  Widget _companion(BuildContext context) {
    final theme = CastleTheme.of(context);
    return CastlePage(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          const Center(child: Crystal(size: 112)),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text('A companion of your own', style: theme.heading, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 8),
          Text(
            'Everything is kept on this phone. There is no account.',
            style: theme.bodySoft,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text('For adults, 18 and over.', style: theme.body, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          CompanionFields(
            name: _name.value,
            member: _member.value,
            character: _character.value,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 20),
          AccentButton(
            label: 'Next',
            onPressed: _named
                ? () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => _atBrain.value = true);
                  }
                : null,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _fromBackup,
            child: Text('I have a backup file', style: theme.body.copyWith(color: theme.accent)),
          ),
        ],
      ),
    );
  }

  Widget _brain(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    return CastlePage(
      body: ListenableBuilder(
        listenable: Listenable.merge([memory.keys, memory.preferences]),
        builder: (context, _) {
          final ready = ChosenBrain(memory).maker != null;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            children: [
              const Center(child: Crystal(size: 88)),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  'So that ${_name.value.text.trim()} can talk',
                  style: theme.heading,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Talking needs a key from Anthropic or OpenAI, from your own account. The diary, reminders and notes '
                'work without one.',
                style: theme.bodySoft,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              BrainChoice(memory: memory, onTap: (maker) => openBrainKeySheet(context, maker)),
              if (ready) ...[
                const SizedBox(height: 12),
                Text('The key works.', style: theme.body, textAlign: TextAlign.center),
              ],
              const SizedBox(height: 24),
              AccentButton(label: ready ? 'Come in' : 'Later', onPressed: _finish),
              TextButton(
                onPressed: () => setState(() => _atBrain.value = false),
                child: Text('Back', style: theme.body.copyWith(color: theme.textSoft)),
              ),
            ],
          );
        },
      ),
    );
  }
}
