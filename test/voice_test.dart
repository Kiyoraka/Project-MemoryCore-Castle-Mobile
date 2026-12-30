import 'dart:convert';
import 'dart:io' show File;

import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/data/key_vault.dart';
import 'package:castlemobile/voice/eleven_labs.dart';
import 'package:castlemobile/voice/her_voice.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const VoiceChoice _anna = (id: 'v1', name: 'Anna', about: 'female', sample: 'https://x/anna.mp3');

void main() {
  late FakeService service;
  late CastleMemory memory;

  setUpAll(loadFont);
  setUp(() async {
    service = await FakeService.open();
    memory = await emptyMemory();
    await memory.keys.save(KeyName.elevenlabs, 'eleven-key-1234');
  });
  tearDown(() async {
    await service.close();
    if (memory.db.isOpen) await memory.close();
  });

  void sings() => service.answer = (request, _) async {
    request.response.add([1, 2, 3]);
    await request.response.close();
  };

  HerVoice voice(FakePlayer player) => HerVoice(
    memory,
    service: ElevenLabs(connect: service.connect),
    player: player,
  );

  Matcher says(String words) => throwsA(isA<VoiceProblem>().having((e) => e.words, 'words', contains(words)));

  test('the voices come by name, page after page', () async {
    service.answer = (request, _) async {
      final second = request.uri.queryParameters['next_page_token'] == 'p2';
      request.response.write(
        jsonEncode({
          'voices': [
            if (second)
              {'voice_id': 'a', 'name': 'anna', 'preview_url': 'http://not-safe', 'labels': null}
            else
              {
                'voice_id': 'z',
                'name': 'Zoe',
                'preview_url': 'https://x/z.mp3',
                'labels': {'gender': 'female', 'accent': 'irish'},
              },
          ],
          'has_more': !second,
          'next_page_token': second ? null : 'p2',
        }),
      );
      await request.response.close();
    };
    final list = await ElevenLabs(connect: service.connect).voices('k');
    expect([for (final v in list) v.name], ['anna', 'Zoe']);
    expect([for (final v in list) v.sample], [null, 'https://x/z.mp3']);
    expect(list.last.about, 'female, irish');
    expect(service.asked.first.headers.value('xi-api-key'), 'k');
    expect('${service.asked.first.uri}', isNot(contains('api-key')));
  });

  test('each refusal has its own plain words', () async {
    final eleven = ElevenLabs(connect: service.connect);
    for (final (status, detail, words) in [
      (401, {'code': 'invalid_api_key'}, 'did not accept'),
      (401, {'status': 'quota_exceeded'}, 'no credit'),
      (402, {'code': 'insufficient_credits'}, 'no credit'),
      (403, {'code': 'insufficient_permissions'}, 'Voices: Read'),
      (401, {'status': 'missing_permissions'}, 'Voices: Read'),
      (403, {'code': 'voice_access_denied'}, 'Choose another'),
      (404, {'code': 'voice_not_found'}, 'does not know this voice'),
      (429, {'code': 'rate_limit_exceeded'}, 'wait a little'),
      (503, 'plain words', 'busy'),
    ]) {
      service.says(status, {'detail': detail});
      await expectLater(eleven.speak('k', 'v', 'x'), says(words), reason: '$status $detail');
    }
    await expectLater(ElevenLabs(connect: noInternet).speak('k', 'v', 'x'), says('no internet'));
  });

  test('the same answer spoken twice asks once, and only the words are sent', () async {
    sings();
    final player = FakePlayer();
    final her = voice(player);
    await memory.companion.save(testCompanion);
    await her.choose(_anna);
    await her.speak('line-1', 'Hello there');
    await her.speak('line-1', 'Hello there');
    expect((service.asked.length, player.played.length), (1, 2));
    expect(jsonDecode(service.bodies.single), {'text': 'Hello there', 'model_id': ElevenLabs.model});
    expect(File(player.played.first).readAsBytesSync(), [1, 2, 3]);
    await her.forget('line-1');
    expect(File(player.played.first).existsSync(), isFalse);
  });

  test('Stop ends it, and a new line takes the place of the old', () async {
    sings();
    final player = FakePlayer(holds: true);
    final her = voice(player);
    await her.choose(_anna);
    final first = her.speak('one', 'One.');
    while (player.played.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(her.speaking, 'one');
    final second = her.speak('two', 'Two.');
    await first;
    while (player.played.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(her.speaking, 'two');
    await her.stop();
    await second;
    expect(her.speaking, isNull);
  });

  test('no voice chosen, and credit left', () async {
    final her = voice(FakePlayer());
    await expectLater(her.speak('x', 'y'), says('Choose a voice'));
    expect(her.speaking, isNull);
    service.says(200, {'character_count': 900, 'character_limit': 10000});
    expect(await her.credit(), (left: 9100, of: 10000));
  });

  test('long words are cut at sentences and lose nothing', () {
    final long = [for (var i = 0; i < 300; i++) 'Sentence number $i is here.'].join(' ');
    final parts = HerVoice.partsOf(long);
    expect(parts.length, greaterThan(2));
    expect(parts.every((p) => p.length <= HerVoice.part && p.endsWith('.')), isTrue);
    expect(parts.join(' '), long);
    final moons = '🌙' * 2000;
    expect(HerVoice.partsOf(moons).join(), moons);
    expect(HerVoice.partsOf('  '), isEmpty);
  });

  testWidgets('the speaker is there once there is a voice, and a long answer is asked about', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    sings();
    final player = FakePlayer();
    late HerVoice her;
    await tester.runAsync(() => memory.chat.put(ChatLine(fromMember: false, words: 'word ' * 300)));
    await openApp(tester, memory: memory, voiceOf: (_) => her = voice(player));
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Chat')));
    await settle(tester);
    expect(find.byTooltip('Speak'), findsNothing);
    await tester.runAsync(() => her.choose(_anna));
    await settle(tester);
    await tester.tap(find.byTooltip('Speak'));
    await settle(tester);
    expect(find.textContaining('It has 1500 letters'), findsOneWidget);
    expect(service.asked, isEmpty);
    await tester.tap(find.text('Speak it'));
    // It ends as soon as the voice is there; a busy computer may take longer.
    for (var i = 0; i < 200 && player.played.isEmpty; i++) {
      await settle(tester);
    }
    expect(player.played, hasLength(1));
  });
}
