import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:castlemobile/brain/brain.dart';
import 'package:castlemobile/brain/chosen_brain.dart';
import 'package:castlemobile/brain/consent.dart';
import 'package:castlemobile/brain/letter.dart';
import 'package:castlemobile/brain/talk.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _opus = BrainModel(id: 'claude-opus-5-6', name: 'Claude Opus 5.6', effort: true);
const _sol = BrainModel(id: 'gpt-6.2-sol', name: 'gpt-6.2-sol');

Map<String, Object?> _claude(String words) => {
  'type': 'content_block_delta',
  'index': 0,
  'delta': {'type': 'text_delta', 'text': words},
};
Map<String, Object?> _claudeEnd(String reason) => {
  'type': 'message_delta',
  'delta': {'stop_reason': reason},
};

void main() {
  late FakeService service;
  late CastleMemory memory;
  late Talk talk;
  late DateTime clock;

  setUpAll(loadFont);
  setUp(() async {
    clock = testNow;
    service = await FakeService.open();
    memory = await emptyMemory(now: () => clock = clock.add(const Duration(seconds: 1)));
    await memory.companion.save(testCompanion);
    await memory.keys.save(BrainMaker.anthropic.key, 'the-secret-key-1');
    await memory.keys.save(BrainMaker.openai.key, 'the-secret-key-2');
    await ChosenBrain(memory).choose(BrainMaker.anthropic, _opus);
    await Consent(memory.preferences).give(BrainMaker.anthropic);
    talk = Talk(memory, service.brain);
  });
  tearDown(() async {
    talk.dispose();
    await service.close();
    await memory.close();
  });

  /// Streams [events]. It ends properly, or, when it [breaks], the line is cut with more promised.
  void streams(List<Object?> events, {bool breaks = false, Future<void>? hold}) => service.answer = (request, _) async {
    final lines = [for (final e in events) 'event: x\ndata: ${jsonEncode(e)}\n\n'].join();
    if (breaks) {
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\ncontent-length: 99999\r\n\r\n$lines');
      await socket.flush();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      return socket.destroy();
    }
    request.response
      ..headers.contentType = ContentType('text', 'event-stream', charset: 'utf-8')
      ..bufferOutput = false
      ..write(lines);
    await request.response.flush();
    await hold;
    await request.response.close().catchError((_) {});
  };

  Future<void> quiet() async {
    for (var i = 0; talk.busy && i < 300; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(talk.busy, isFalse);
  }

  Future<List<(bool, String, bool)>> kept() async => [
    for (final l in await memory.chat.all()) (l.fromMember, l.words, l.cutShort),
  ];

  test('Claude: words come as they are written and the whole answer is kept', () async {
    final hold = Completer<void>();
    streams([
      {'type': 'message_start'},
      {'type': 'ping'},
      {
        'type': 'content_block_delta',
        'delta': {'type': 'thinking_delta', 'thinking': 'hidden'},
      },
      _claude('Hello '),
      _claude('Sam 🌙'),
    ], hold: hold.future);
    unawaited(talk.send('  Hi  '));
    for (var i = 0; talk.soFar != 'Hello Sam 🌙' && i < 200; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect((talk.busy, talk.soFar), (true, 'Hello Sam 🌙'));

    await talk.stop();
    hold.complete();
    expect(await kept(), [(true, 'Hi', false), (false, 'Hello Sam 🌙', true)]);

    streams([_claude('All '), _claude('of it.'), _claudeEnd('end_turn')]);
    await talk.send('Again');
    await quiet();
    expect((await kept()).last, (false, 'All of it.', false));
    expect(talk.problem, isNull);

    final body = jsonDecode(service.bodies.last) as Map<String, dynamic>;
    expect(body['model'], 'claude-opus-5-6');
    expect(body['stream'], isTrue);
    expect(body['output_config'], {'effort': 'low'});
    expect(body['fallbacks'], 'default');
    expect([for (final m in body['messages'] as List) (m as Map)['role']], ['user', 'assistant', 'user']);
    expect(body['system'], allOf(contains('You are Nova'), contains('Calm and kind.')));
    expect(service.bodies.join(), isNot(contains('secret-key')));
    expect(service.asked.last.headers.value('anthropic-beta'), isNotNull);
  });

  test('OpenAI: the same talk in its own shape, and it is asked not to keep it', () async {
    await ChosenBrain(memory).choose(BrainMaker.openai, _sol);
    await Consent(memory.preferences).give(BrainMaker.openai);
    streams([
      {'type': 'response.created'},
      {'type': 'response.output_text.delta', 'delta': 'Good '},
      {'type': 'response.output_text.delta', 'delta': 'day.'},
      {'type': 'response.completed', 'response': <String, Object?>{}},
    ]);
    await talk.send('Hi');
    await quiet();
    expect((await kept()).last, (false, 'Good day.', false));
    final body = jsonDecode(service.bodies.last) as Map<String, dynamic>;
    expect((body['store'], body['model']), (false, 'gpt-6.2-sol'));
    expect(body['input'], [
      {'role': 'user', 'content': 'Hi'},
    ]);
  });

  test('a line lost in the middle loses no words', () async {
    streams([_claude('Half an '), _claude('answer')], breaks: true);
    await talk.send('Hi');
    await quiet();
    expect((await kept()).last, (false, 'Half an answer', true));
  });

  test('an answer that ends too early, and one that was declined', () async {
    streams([_claude('A long story'), _claudeEnd('max_tokens')]);
    await talk.send('One');
    await quiet();
    expect((await kept()).last, (false, 'A long story', true));

    streams([_claude('I will'), _claudeEnd('refusal')]);
    await talk.send('Two');
    await quiet();
    expect((await kept()).last, (true, 'Two', false), reason: 'a declined part is not kept');
    expect(talk.problem!.words, contains('Nova'));
  });

  test('a refused key, no credit and no connection each say so, and trying again answers', () async {
    service.says(401, {
      'error': {'type': 'authentication_error'},
    });
    await talk.send('Hi');
    await quiet();
    expect(talk.problem!.key, isTrue);
    expect(talk.problem!.words, contains('did not accept'));
    service.says(402, {
      'error': {'type': 'billing_error'},
    });
    await talk.again();
    await quiet();
    expect(talk.problem!.words, contains('no credit'));
    streams([
      {
        'type': 'error',
        'error': {'type': 'overloaded_error'},
      },
    ]);
    await talk.again();
    await quiet();
    expect(talk.problem!.words, contains('busy'));
    streams([], breaks: true);
    await talk.again();
    await quiet();
    expect(talk.problem, BrainProblem.offline);

    streams([_claude('Here.'), _claudeEnd('end_turn')]);
    await talk.again();
    await quiet();
    expect(await kept(), [(true, 'Hi', false), (false, 'Here.', false)]);
  });

  test('the letter holds the newest pages and what is open, under a fixed size', () async {
    for (var i = 1; i <= 9; i++) {
      await memory.diary.put(DiaryPage(day: '2026-12-0$i', title: 'Page $i', words: 'w$i ${'long ' * 2000}'));
    }
    for (var i = 0; i < 60; i++) {
      await memory.reminders.put(Reminder(words: 'thing $i ${'x' * 480}', dueDay: '2026-12-31'));
    }
    await memory.reminders.put(Reminder(words: 'already done', doneAt: testNow));
    await memory.notes.put(Note(words: 'a private note'));
    final letter = await writeLetter(memory);
    expect(letter, allOf(contains('Page 9'), contains('Page 7'), isNot(contains('Page 6'))));
    expect(letter, isNot(contains('already done')));
    expect(letter, isNot(contains('a private note')), reason: 'notes are not among what is sent');
    expect(letter.length, lessThan(12000));
    expect(letter, contains('Wednesday, 30 December 2026'));
  });

  test('the talk that is sent begins with the member, joins lines of one side, and stays under its size', () {
    ChatLine line(bool member, String words) => ChatLine(fromMember: member, words: words);
    expect(turnsOf([line(false, 'a'), line(true, 'b'), line(true, 'c'), line(false, 'd'), line(true, 'e')]), [
      (fromMember: true, words: 'b\n\nc'),
      (fromMember: false, words: 'd'),
      (fromMember: true, words: 'e'),
    ]);
    final long = [for (var i = 0; i < 80; i++) line(i.isEven, '$i ${'y' * 1000}'), line(true, 'last')];
    final sent = turnsOf(long);
    expect(sent.first.fromMember, isTrue);
    expect(sent.last.words, 'last');
    expect(sent.fold(0, (n, t) => n + t.words.length), lessThanOrEqualTo(Sizes.talk));
    expect(turnsOf([line(true, 'z' * 90000)]).single.words.length, 90000, reason: 'the last message is never cut');
  });

  testWidgets('on the screen: a message, its answer, delete and undo, and where a key is missing', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    Future<void> toChat() async {
      await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Chat')));
      await settle(tester);
    }

    final empty = await openApp(tester, brainOf: service.brain);
    await toChat();
    expect(find.text('Add a key'), findsOneWidget);
    await tester.runAsync(() async {
      await empty.keys.save(BrainMaker.anthropic.key, 'the-secret-key-1');
      await ChosenBrain(empty).choose(BrainMaker.anthropic, _opus);
    });
    await settle(tester);

    streams([_claude('A good evening to you.'), _claudeEnd('end_turn')]);
    await tester.enterText(find.byType(TextField), 'Good evening');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('A good evening to you.'), findsOneWidget);
    expect(find.text('Today'), findsNWidgets(2), reason: 'the tab, and the day over the talk');

    await tester.longPress(find.text('A good evening to you.'));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('A good evening to you.'), findsNothing);
    expect(find.text('This has no answer yet.'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('A good evening to you.'), findsOneWidget);
  });
}
