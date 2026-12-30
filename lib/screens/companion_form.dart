import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';

/// Ways to begin a character. Each is only a first sentence; the member writes on.
const characterStarts = {
  'Warm': 'Warm and gentle. Listens first, and remembers the small things.',
  'Playful': 'Playful and light. Likes a joke, and is serious when it matters.',
  'Calm': 'Calm and quiet. Says little, and says it well.',
  'Direct': 'Honest and direct. Tells me plainly when I am wrong, and stays kind.',
};

const longestCharacter = 1500;

/// Her name, the member's name and her character, in the first opening and in Settings.
class CompanionFields extends StatelessWidget {
  const CompanionFields({super.key, required this.name, required this.member, required this.character, this.onChanged});

  final TextEditingController name;
  final TextEditingController member;
  final TextEditingController character;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('What is your companion called?', style: theme.body),
              const SizedBox(height: 8),
              GlassField(
                controller: name,
                hint: 'A name',
                maxLength: 40,
                capitalize: TextCapitalization.words,
                onChanged: (_) => onChanged?.call(),
              ),
              const SizedBox(height: 16),
              Text('And what should it call you?', style: theme.body),
              const SizedBox(height: 8),
              GlassField(
                controller: member,
                hint: 'Your name',
                maxLength: 40,
                capitalize: TextCapitalization.words,
                onChanged: (_) => onChanged?.call(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Character', style: theme.title),
              const SizedBox(height: 4),
              Text('Begin with one of these, then change it in your own words.', style: theme.bodySoft),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final MapEntry(key: label, value: words) in characterStarts.entries)
                    ActionChip(
                      label: Text(label, style: theme.bodySoft.copyWith(color: theme.text)),
                      backgroundColor: theme.cardBottom,
                      side: BorderSide(color: theme.cardEdge),
                      shape: const StadiumBorder(),
                      onPressed: () {
                        character.text = words;
                        onChanged?.call();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              GlassField(
                controller: character,
                hint: 'How is your companion?',
                lines: 8,
                maxLength: longestCharacter,
                onChanged: (_) => onChanged?.call(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The companion, changed later from Settings.
class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key});

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  final _name = TextEditingController();
  final _member = TextEditingController();
  final _character = TextEditingController();
  var _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final card = MemoryScope.of(context).companion.value;
    if (_filled || card == null) return;
    _filled = true;
    _name.text = card.name;
    _member.text = card.memberName;
    _character.text = card.character;
  }

  @override
  void dispose() {
    _name.dispose();
    _member.dispose();
    _character.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await MemoryScope.of(context).companion
        .save(Companion(name: _name.text.trim(), memberName: _member.text.trim(), character: _character.text.trim()));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CastlePage(
    title: 'Companion',
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        CompanionFields(name: _name, member: _member, character: _character, onChanged: () => setState(() {})),
        const SizedBox(height: 20),
        AccentButton(label: 'Save', onPressed: _name.text.trim().isEmpty || _member.text.trim().isEmpty ? null : _save),
      ],
    ),
  );
}
