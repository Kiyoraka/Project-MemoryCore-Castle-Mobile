import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/castle_memory.dart';
import '../data/kept.dart';
import 'brain.dart';
import 'chosen_brain.dart';
import 'consent.dart';
import 'letter.dart';
import 'talking.dart';

/// The talk itself: sends, listens, stops. It lives above the screens, so an answer goes on while another tab is open.
class Talk extends ChangeNotifier {
  Talk(this.memory, this.brainOf, {this.onAnswered});

  /// Told of each answer that came whole.
  final void Function(ChatLine line)? onAnswered;

  final CastleMemory memory;
  final Brain Function(BrainMaker maker) brainOf;

  StreamSubscription<BrainNews>? _listening;
  var _turn = 0;
  var _gone = false;

  bool _busy = false;
  bool get busy => _busy;

  /// The answer so far, while it is being written.
  String _soFar = '';
  String get soFar => _soFar;

  /// Why the last message has no answer, or not a whole one.
  BrainProblem? _problem;
  BrainProblem? get problem => _problem;

  Future<void> send(String words) async {
    final said = words.trim();
    if (said.isEmpty || _busy) return;
    _busy = true;
    _problem = null;
    _tell();
    await memory.chat.put(ChatLine(fromMember: true, words: said));
    await _answer(++_turn);
  }

  /// Asks again for an answer to what was said last.
  Future<void> again() async {
    if (_busy) return;
    _busy = true;
    _problem = null;
    _tell();
    await _answer(++_turn);
  }

  /// Ends the answer here. What was already written is kept.
  Future<void> stop() async {
    if (!_busy) return;
    _turn++;
    unawaited(_listening?.cancel());
    await _finish(BrainEnding.cutShort);
  }

  Future<void> _answer(int turn) async {
    try {
      final chosen = ChosenBrain(memory);
      final (maker, model) = (chosen.maker, chosen.model);
      if (maker == null || model == null) throw const BrainProblem('Add a key first.', key: true);
      final key = await memory.keys.read(maker.key);
      if (key == null) throw const BrainProblem('This phone cannot open the key any more. Add it again.', key: true);
      final letter = await writeLetter(memory);
      final lines = await memory.chat.all(order: 'made_at DESC, id DESC', limit: Sizes.lines);
      final turns = turnsOf(lines.reversed.toList());
      if (turn != _turn || _gone) return;
      if (turns.isEmpty) return await _finish(BrainEnding.whole);
      _listening = brainOf(maker)
          .talk(consent: Consent(memory.preferences), key: key, model: model, letter: letter, turns: turns)
          .listen(
            (news) {
              if (turn != _turn) return;
              switch (news) {
                case BrainWords(:final words):
                  _soFar += words;
                  _tell();
                case BrainEnd(:final ending):
                  unawaited(_finish(ending));
              }
            },
            onError: (Object e) {
              if (turn == _turn) unawaited(_fail(e));
            },
          );
    } on BrainProblem catch (e) {
      if (turn == _turn) await _fail(e);
    }
  }

  Future<void> _fail(Object e) async {
    _problem = e is BrainProblem ? e : BrainProblem.offline;
    await _finish(BrainEnding.cutShort);
  }

  Future<void> _finish(BrainEnding ending) async {
    final words = _soFar.trim();
    if (ending == BrainEnding.declined) {
      _problem = BrainProblem('${memory.companion.value?.name ?? 'The brain'} was not able to answer that one.');
    } else if (words.isNotEmpty) {
      // Kept before the page lets go of the words, so they never blink away.
      final line = await memory.chat.put(
        ChatLine(fromMember: false, words: words, cutShort: ending == BrainEnding.cutShort),
      );
      if (ending == BrainEnding.whole) onAnswered?.call(line);
    }
    _soFar = '';
    _busy = false;
    _tell();
  }

  void _tell() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    unawaited(_listening?.cancel());
    super.dispose();
  }
}

/// Hands the talk down the tree.
class TalkScope extends InheritedNotifier<Talk> {
  const TalkScope({super.key, required Talk talk, required super.child}) : super(notifier: talk);

  static Talk of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TalkScope>()!.notifier!;
}
