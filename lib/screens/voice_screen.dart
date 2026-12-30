import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/key_vault.dart';
import '../data/memory_scope.dart';
import '../manual.dart';
import '../theme/castle_theme.dart';
import '../voice/eleven_labs.dart';
import '../voice/her_voice.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import '../widgets/key_sheet.dart';

Future<void> openVoiceKeySheet(BuildContext context) {
  final service = VoiceScope.of(context).service;
  return openKeySheet(
    context,
    KeyName.elevenlabs,
    manualPage: Manual.voiceKey,
    about:
        'A key from your own ElevenLabs account, allowed Text to Speech and Voices: Read, with a monthly limit. '
        'Each spoken answer uses some of your credit there.',
    test: (key) async {
      try {
        await service.voices(key);
        return null;
      } on VoiceProblem catch (e) {
        return e.words;
      }
    },
  );
}

/// Her voice: the key, which voice, whether she reads her answers aloud, and what is left.
class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  static const _test = 'voice-test';

  final _search = TextEditingController();
  late HerVoice _voice;
  int? _asked;
  List<VoiceChoice>? _voices;
  String? _problem;
  String? _credit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voice = VoiceScope.of(context);
    unawaited(_ask());
  }

  @override
  void dispose() {
    unawaited(_voice.stop());
    _search.dispose();
    super.dispose();
  }

  /// Asks for the voices, once for each key.
  Future<void> _ask() async {
    final keys = _voice.memory.keys;
    if (!keys.has(KeyName.elevenlabs) || _asked == keys.version(KeyName.elevenlabs)) return;
    final asked = _asked = keys.version(KeyName.elevenlabs);
    setState(() => _voices = _problem = _credit = null);
    List<VoiceChoice>? voices;
    String? problem;
    try {
      voices = await _voice.voices();
    } on VoiceProblem catch (e) {
      problem = e.words;
    }
    if (!mounted || asked != _asked) return;
    setState(() {
      _voices = voices;
      _problem = problem;
    });
  }

  Future<void> _try(Future<void> Function() step) async {
    try {
      await step();
    } on VoiceProblem catch (e) {
      if (mounted) sayLine(context, e.words);
    }
  }

  Future<void> _askCredit() => _try(() async {
    final (:left, :of) = await _voice.credit();
    if (mounted) setState(() => _credit = '$left of $of letters');
  });

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final keys = MemoryScope.of(context).keys;
    final name = _voice.memory.companion.value?.name ?? 'your companion';
    final asked = _search.text.trim().toLowerCase();
    return CastlePage(
      title: 'Her voice',
      body: ListenableBuilder(
        listenable: keys,
        builder: (context, _) {
          final has = keys.has(KeyName.elevenlabs);
          final voices = _voices?.where((v) => '${v.name} ${v.about}'.toLowerCase().contains(asked)).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Text(
                'She can read her answers aloud, with your own ElevenLabs key. Only the words she speaks go there.',
                style: theme.bodySoft,
              ),
              const SizedBox(height: 16),
              GlassGroup(
                rows: [
                  GlassRow(
                    icon: Icons.key_rounded,
                    label: 'ElevenLabs key',
                    state: switch (keys.tail(KeyName.elevenlabs)) {
                      null => 'Add a key',
                      '' => 'Kept',
                      final tail => '...$tail',
                    },
                    onTap: () async {
                      await openVoiceKeySheet(context);
                      await _ask();
                    },
                  ),
                  if (has) ...[
                    MergeSemantics(
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                        title: Text('Speak her answers', style: theme.body),
                        subtitle: Text('Each answer as it comes. Long ones wait for your tap.', style: theme.bodySoft),
                        value: _voice.aloud && _voice.ready,
                        onChanged: _voice.voiceId == null ? null : _voice.setAloud,
                      ),
                    ),
                    GlassRow(
                      icon: _voice.speaking == _test ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      label: 'Test her voice',
                      state: _voice.voiceName,
                      onTap: _voice.voiceId == null
                          ? null
                          : () => _voice.speaking == _test
                                ? _voice.stop()
                                : _try(() => _voice.speak(_test, 'Hello, it is $name. This is how I sound.')),
                    ),
                    GlassRow(
                      icon: Icons.data_usage_rounded,
                      label: 'Credit left',
                      state: _credit ?? 'Check',
                      onTap: _askCredit,
                    ),
                  ],
                ],
              ),
              if (has) ...[
                const SizedBox(height: 24),
                Text('Voice', style: theme.title),
                const SizedBox(height: 4),
                Text('The play button is the voice\'s own sample, and costs nothing.', style: theme.bodySoft),
                const SizedBox(height: 12),
                if (_problem case final problem?)
                  GlassCard(child: Text(problem, style: theme.body))
                else if (voices == null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: CircularProgressIndicator(color: theme.accent),
                    ),
                  )
                else ...[
                  GlassField(
                    controller: _search,
                    hint: 'Search the voices',
                    icon: Icons.search_rounded,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (voices.isEmpty)
                    Text('No voice here by that name.', style: theme.bodySoft, textAlign: TextAlign.center)
                  else
                    GlassGroup(rows: [for (final v in voices) _voiceRow(theme, v)]),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _voiceRow(CastleTheme theme, VoiceChoice v) => Row(
    children: [
      Expanded(
        child: TapArea(
          onTap: () => _voice.choose(v),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
            child: Row(
              children: [
                Icon(
                  v.id == _voice.voiceId ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: theme.text,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.name, style: theme.body),
                      if (v.about.isNotEmpty) Text(v.about, style: theme.bodySoft),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (v.sample != null)
        IconButton(
          tooltip: _voice.speaking == v.id ? 'Stop' : 'Hear ${v.name}',
          icon: Icon(
            _voice.speaking == v.id ? Icons.stop_rounded : Icons.play_circle_outline_rounded,
            color: theme.accent,
          ),
          onPressed: () => _voice.speaking == v.id ? _voice.stop() : _try(() => _voice.sample(v)),
        ),
      const SizedBox(width: 8),
    ],
  );
}
