import 'dart:convert';

import 'package:castlemobile/brain/brain.dart';
import 'package:castlemobile/brain/chosen_brain.dart';
import 'package:castlemobile/brain/diary_writer.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late FakeService service;
  late DateTime clock;

  setUpAll(loadFont);
  setUp(() {
    clock = testNow;
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 1100);
    addTearDown(view.reset);
  });

  void writes(String page, {String ends = 'end_turn'}) => service.answer = (request, _) async {
    for (final e in [
      {
        'type': 'content_block_delta',
        'delta': {'type': 'text_delta', 'text': page},
      },
      {
        'type': 'message_delta',
        'delta': {'stop_reason': ends},
      },
    ]) {
      request.response.write('data: ${jsonEncode(e)}\n\n');
    }
    await request.response.close();
  };

  Future<CastleMemory> withTalk(WidgetTester tester) async {
    service = (await tester.runAsync(FakeService.open))!;
    addTearDown(() => tester.runAsync(service.close));
    final memory = (await tester.runAsync(() => emptyMemory(now: () => clock)))!;
    await tester.runAsync(() async {
      await memory.keys.save(BrainMaker.anthropic.key, 'the-secret-key-1');
      await ChosenBrain(memory).choose(BrainMaker.anthropic, const BrainModel(id: 'claude-x', name: 'X'));
      clock = testNow.subtract(const Duration(days: 1));
      await memory.chat.put(ChatLine(fromMember: true, words: 'said the day before'));
      clock = testNow;
      await memory.chat.put(ChatLine(fromMember: true, words: 'I walked to the lake'));
      await memory.chat.put(ChatLine(fromMember: false, words: 'Was it quiet?'));
    });
    await openApp(tester, memory: memory, brainOf: service.brain);
    return memory;
  }

  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await settle(tester);
    }
  }

  testWidgets('she writes, the member changes a word, and only then it is kept', (tester) async {
    final memory = await withTalk(tester);
    writes('**The lake**\n\nSam walked to the lake.\n\nIt was quiet.');
    await tester.tap(find.text('Save diary'));
    await wait(tester);
    expect(await tester.runAsync(memory.diary.all), isEmpty, reason: 'nothing is kept before it is read');
    final sent = service.bodies.single;
    expect(sent, allOf(contains('I walked to the lake'), contains('Was it quiet?')));
    expect(sent, isNot(contains('said the day before')));

    await tester.enterText(find.byType(TextField).last, 'Sam walked to the lake with me in mind.');
    await tester.pump();
    await tester.tap(find.text('Keep it'));
    await settle(tester);
    final page = (await tester.runAsync(memory.diary.all))!.single;
    expect((page.title, page.day), ('The lake', '2026-12-30'));
    expect(page.words, 'Sam walked to the lake with me in mind.');

    // A second time the same day writes the whole day anew, in the same place, and Undo brings the first one back.
    writes('Lake and rain\n\nLater it rained.');
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    await tester.tap(find.text('Save diary'));
    await wait(tester);
    expect(service.bodies.last, contains('with me in mind'));
    expect(find.textContaining('takes the place'), findsOneWidget);
    await tester.tap(find.text('Keep it'));
    await settle(tester);
    final second = (await tester.runAsync(memory.diary.all))!.single;
    expect((second.uid, second.title), (page.uid, 'Lake and rain'));
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect((await tester.runAsync(memory.diary.all))!.single.title, 'The lake');
  });

  testWidgets('a written page is not lost by going back', (tester) async {
    final memory = await withTalk(tester);
    writes('A title\n\nA page.');
    await tester.tap(find.text('Save diary'));
    await wait(tester);
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    expect(find.text('Keep this page?'), findsOneWidget);
    await tester.tap(find.text('Throw it away'));
    await settle(tester);
    expect(find.text('Welcome home.'), findsOneWidget);
    expect(await tester.runAsync(memory.diary.all), isEmpty);
  });

  testWidgets('no credit is said, and trying again writes', (tester) async {
    await withTalk(tester);
    service.says(402, {
      'error': {'type': 'billing_error'},
    });
    await tester.tap(find.text('Save diary'));
    await wait(tester);
    expect(find.textContaining('no credit'), findsOneWidget);
    writes('A title\n\nHalf a pa', ends: 'max_tokens');
    await tester.tap(find.text('Try again'));
    await wait(tester);
    expect(find.textContaining('before the last word'), findsOneWidget);
  });

  test('the day to save: today, yesterday soon after midnight, and none when nothing was said', () async {
    final memory = await emptyMemory(now: () => clock);
    addTearDown(memory.close);
    await memory.chat.put(ChatLine(fromMember: false, words: 'only hers'));
    expect(await DiaryWriter.dayToSave(memory), isNull);
    await memory.chat.put(ChatLine(fromMember: true, words: 'mine'));
    expect(await DiaryWriter.dayToSave(memory), '2026-12-30');
    clock = DateTime(2026, 12, 31, 0, 20);
    expect(await DiaryWriter.dayToSave(memory), '2026-12-30');
    clock = DateTime(2027, 1, 1, 9);
    expect(await DiaryWriter.dayToSave(memory), isNull);
  });
}
