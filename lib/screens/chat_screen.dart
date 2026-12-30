import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brain/chosen_brain.dart';
import '../brain/talk.dart';
import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../theme/castle_theme.dart';
import '../voice/eleven_labs.dart';
import '../voice/her_voice.dart';
import '../widgets/castle_page.dart';
import '../widgets/castle_tab_bar.dart';
import '../widgets/companion_name.dart';
import '../widgets/crystal.dart';
import '../widgets/glass.dart';
import 'brain_screen.dart';
import 'report_sheet.dart';
import 'save_diary_screen.dart';
import 'what_goes_screen.dart';

/// The talk with the companion.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.typing});

  /// The keyboard is up, and the bar with it gone.
  final bool typing;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _step = 100;

  final _words = TextEditingController();
  final _scroll = ScrollController();
  var _shown = _step;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // Near the oldest line shown, more are fetched.
      if (_scroll.position.extentAfter < 400 && _more) {
        _more = false;
        setState(() => _shown += _step);
      }
    });
  }

  var _more = false;

  @override
  void dispose() {
    _words.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(Talk talk) async {
    if (_words.text.trim().isEmpty || talk.busy || !await askToAgree(context)) return;
    if (!mounted || talk.busy) return;
    final said = _words.text;
    _words.clear();
    unawaited(talk.send(said));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final memory = MemoryScope.of(context);
    final talk = TalkScope.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.viewPaddingOf(context).top + 12,
        16,
        widget.typing ? 12 : CastleTabBar.clearance(context) - 12,
      ),
      child: Column(
        children: [
          const GlassCard(
            padding: EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(
              children: [
                Crystal(size: 36),
                SizedBox(width: 14),
                Expanded(child: CompanionName()),
                _SaveDiaryButton(),
              ],
            ),
          ),
          Expanded(
            child: ShelfBuilder<ChatLine>(
              shelf: memory.chat,
              about: _shown,
              question: (shelf) => shelf.all(order: 'made_at DESC, id DESC', limit: _shown),
              builder: (context, lines) {
                if (lines == null) return const SizedBox.shrink();
                _more = lines.length == _shown;
                return _Lines(lines: lines, talk: talk, scroll: _scroll, now: memory.now());
              },
            ),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([memory.keys, memory.preferences]),
            builder: (context, _) => ChosenBrain(memory).maker == null
                ? const _NoBrain()
                : _MessageBox(words: _words, talk: talk, onSend: () => unawaited(_send(talk))),
          ),
        ],
      ),
    );
  }
}

/// The day's talk becomes a diary page, from here too.
class _SaveDiaryButton extends StatelessWidget {
  const _SaveDiaryButton();

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Save diary',
    icon: Icon(Icons.menu_book_outlined, color: CastleTheme.of(context).textSoft),
    onPressed: () => openSaveDiary(context),
  );
}

/// Newest at the bottom. The list is built from there up, so it opens on what was said last.
class _Lines extends StatelessWidget {
  const _Lines({required this.lines, required this.talk, required this.scroll, required this.now});

  final List<ChatLine> lines;
  final Talk talk;
  final ScrollController scroll;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final unanswered = !talk.busy && lines.isNotEmpty && lines.first.fromMember;
    final below = <Widget>[
      if (talk.busy) talk.soFar.isEmpty ? const _Thinking() : HerWords(words: talk.soFar),
      if (!talk.busy && (talk.problem != null || unanswered)) _Trouble(talk: talk, unanswered: unanswered),
    ];
    if (lines.isEmpty && below.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Text('Your talks are kept here, on this phone.', style: theme.bodySoft, textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.builder(
      controller: scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: below.length + lines.length,
      itemBuilder: (context, i) {
        if (i < below.length) return below[below.length - 1 - i];
        final at = i - below.length;
        final line = lines[at];
        final day = dayKey(line.madeAt!);
        final older = at + 1 < lines.length ? lines[at + 1] : null;
        return Column(
          key: ValueKey(line.uid),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (older == null || dayKey(older.madeAt!) != day)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(dayWords(day, now), style: theme.tab, textAlign: TextAlign.center),
              ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () => _openLineSheet(context, line),
              child: line.fromMember ? _MyWords(words: line.words) : HerWords(words: line.words, line: line),
            ),
          ],
        );
      },
    );
  }
}

class _MyWords extends StatelessWidget {
  const _MyWords({required this.words});

  final String words;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(left: 48, top: 6, bottom: 6),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: theme.accentGradient),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Text(words, style: theme.body.copyWith(color: theme.onAccent)),
          ),
        ),
      ),
    );
  }
}

/// What the companion said, on the night itself with no bubble. [line] is none while it is still being written.
class HerWords extends StatelessWidget {
  const HerWords({super.key, required this.words, this.line});

  final String words;
  final ChatLine? line;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 32, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(words, style: theme.body.copyWith(height: 1.5)),
          if (line?.cutShort ?? false)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('It ended here, before the last word.', style: theme.tab),
            ),
          if (line case final line?)
            Row(
              children: [
                _SpeakButton(line: line),
                _SmallButton(
                  icon: Icons.flag_outlined,
                  tooltip: 'Report',
                  onPressed: () => openAnswerReport(context, line.words),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Reads one answer aloud, or stops it. Only there once there is a key and a voice.
class _SpeakButton extends StatelessWidget {
  const _SpeakButton({required this.line});

  final ChatLine line;

  Future<void> _speak(BuildContext context, HerVoice voice) async {
    final length = line.words.length;
    if (length > HerVoice.longAnswer) {
      final theme = CastleTheme.of(context);
      final yes = await showCastleSheet<bool>(
        context,
        (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('A long answer', style: theme.title),
            const SizedBox(height: 4),
            Text(
              'It has $length letters, and speaking it uses about as much of your ElevenLabs credit.',
              style: theme.bodySoft,
            ),
            const SizedBox(height: 16),
            AccentButton(label: 'Speak it', onPressed: () => Navigator.pop(context, true)),
          ],
        ),
      );
      if (yes != true) return;
    }
    try {
      await voice.speak(line.uid, line.words);
    } on VoiceProblem catch (e) {
      if (context.mounted) sayLine(context, e.words);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = VoiceScope.of(context);
    return ListenableBuilder(
      listenable: voice.memory.keys,
      builder: (context, _) {
        if (!voice.ready) return const SizedBox.shrink();
        final speaking = voice.speaking == line.uid;
        return _SmallButton(
          icon: speaking ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
          tooltip: speaking ? 'Stop speaking' : 'Speak',
          onPressed: () => speaking ? voice.stop() : _speak(context, voice),
        );
      },
    );
  }
}

/// What can be done with an answer, quiet under its words but wide enough for a thumb.
class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    alignment: Alignment.centerLeft,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 48, height: 40),
    icon: Icon(icon, size: 19, color: CastleTheme.of(context).textFaint),
    onPressed: onPressed,
  );
}

/// Before the first word: the crystal breathes.
class _Thinking extends StatefulWidget {
  const _Thinking();

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _breath.value = 1 : _breath.repeat(reverse: true);
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Thinking',
    liveRegion: true,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.35, end: 1).animate(_breath),
          child: const Crystal(size: 28),
        ),
      ),
    ),
  );
}

/// Why there is no answer, and the way on.
class _Trouble extends StatelessWidget {
  const _Trouble({required this.talk, required this.unanswered});

  final Talk talk;
  final bool unanswered;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final problem = talk.problem;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(problem?.words ?? 'This has no answer yet.', style: theme.bodySoft),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                if (problem?.key ?? false)
                  TextButton(
                    onPressed: () =>
                        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BrainScreen())),
                    child: Text('Her brain', style: theme.body.copyWith(color: theme.accent)),
                  ),
                if (unanswered)
                  TextButton(
                    onPressed: () async {
                      if (await askToAgree(context)) await talk.again();
                    },
                    child: Text('Try again', style: theme.body.copyWith(color: theme.accent)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _openLineSheet(BuildContext context, ChatLine line) async {
  final memory = MemoryScope.of(context);
  final theme = CastleTheme.of(context);
  final copy = await showCastleSheet<bool>(
    context,
    (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(line.words, style: theme.bodySoft, maxLines: 3, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        GlassGroup(
          rows: [
            GlassRow(icon: Icons.copy_rounded, label: 'Copy', onTap: () => Navigator.pop(context, true)),
            GlassRow(icon: Icons.delete_outline_rounded, label: 'Delete', onTap: () => Navigator.pop(context, false)),
          ],
        ),
      ],
    ),
  );
  if (copy == null || !context.mounted) return;
  if (copy) {
    await Clipboard.setData(ClipboardData(text: line.words));
  } else {
    _delete(context, memory, line);
  }
}

void _delete(BuildContext context, CastleMemory memory, ChatLine line) {
  unawaited(memory.chat.remove(line.uid));
  unawaited(VoiceScope.of(context).forget(line.uid));
  sayLine(context, 'Deleted.', action: 'Undo', onAction: () => unawaited(memory.chat.put(line)));
}

/// Without a key the companion cannot answer, and the way to one is here.
class _NoBrain extends StatelessWidget {
  const _NoBrain();

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Talking needs a key from your own Anthropic or OpenAI account.', style: theme.bodySoft),
          const SizedBox(height: 12),
          AccentButton(
            label: 'Add a key',
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BrainScreen())),
          ),
        ],
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.words, required this.talk, required this.onSend});

  final TextEditingController words;
  final Talk talk;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final name = MemoryScope.of(context).companion.value?.name ?? '';
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 4, 4, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: words,
              style: theme.body,
              cursorColor: theme.accent,
              minLines: 1,
              maxLines: 5,
              inputFormatters: [LengthLimitingTextInputFormatter(8000)],
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Message $name',
                hintStyle: theme.bodySoft,
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: words,
            builder: (context, now, _) {
              final ready = talk.busy || now.text.trim().isNotEmpty;
              return Opacity(
                opacity: ready ? 1 : 0.45,
                child: IconButton(
                  tooltip: talk.busy ? 'Stop' : 'Send',
                  onPressed: !ready ? null : (talk.busy ? talk.stop : onSend),
                  icon: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: theme.accentGradient),
                    child: Icon(talk.busy ? Icons.stop_rounded : Icons.send_rounded, size: 20, color: theme.onAccent),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
