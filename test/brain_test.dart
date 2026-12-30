import 'dart:io';

import 'package:castlemobile/brain/brain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const anthropicList = {
  'data': [
    {'id': 'claude-newest', 'display_name': 'Claude Newest'},
    {
      'id': 'claude-opus-5-6',
      'display_name': 'Claude Opus 5.6',
      'capabilities': {
        'effort': {
          'supported': true,
          'low': {'supported': true},
        },
      },
    },
  ],
};

void main() {
  late FakeService service;
  setUp(() async => service = await FakeService.open());
  tearDown(() => service.close());

  test('Anthropic: the live list, the first choice in front, the key only in the header', () async {
    service.says(200, anthropicList);
    final models = await service.brain(BrainMaker.anthropic).models('sk-ant-x');
    expect([for (final m in models) m.id], ['claude-opus-5-6', 'claude-newest']);
    expect([for (final m in models) m.effort], [true, false]);
    final request = service.asked.single;
    expect(request.headers.host, 'api.anthropic.com');
    expect(request.headers.value('x-api-key'), 'sk-ant-x');
    expect(request.headers.value('anthropic-version'), isNotNull);
    expect('${request.uri}', isNot(contains('sk-ant-x')));
  });

  test('OpenAI: only the models that talk', () async {
    service.says(200, {
      'data': [
        for (final (id, at) in [
          ('gpt-6.3-astra', 5),
          ('gpt-6.2-sol', 4),
          ('gpt-6.2-sol-2026-09-01', 4),
          ('gpt-realtime-2', 9),
          ('gpt-image-2', 9),
          ('gpt-6-codex', 9),
          ('text-embedding-3-large', 9),
          ('whisper-1', 1),
          ('o5', 3),
        ])
          {'id': id, 'created': at},
      ],
    });
    final models = await service.brain(BrainMaker.openai).models('sk-x');
    expect([for (final m in models) m.id], ['gpt-6.2-sol', 'gpt-6.3-astra', 'o5']);
    expect(service.asked.single.headers.value('authorization'), 'Bearer sk-x');
  });

  test('each refusal has its own plain words', () async {
    Future<BrainProblem> ask(BrainMaker maker, int status, Map<String, Object?> error) async {
      service.says(status, {'error': error});
      try {
        await service.brain(maker).models('k');
      } on BrainProblem catch (e) {
        return e;
      }
      fail('nothing was wrong');
    }

    final wrong = await ask(BrainMaker.anthropic, 401, {'type': 'authentication_error'});
    expect((wrong.words, wrong.key), ('Anthropic did not accept this key.', true));
    expect((await ask(BrainMaker.anthropic, 402, {'type': 'billing_error'})).words, contains('no credit'));
    expect((await ask(BrainMaker.anthropic, 529, {'type': 'overloaded_error'})).words, contains('busy'));
    expect((await ask(BrainMaker.openai, 401, {})).key, isTrue);
    final empty = {'type': 'insufficient_quota', 'code': 'credit_balance_exhausted'};
    expect((await ask(BrainMaker.openai, 429, empty)).words, contains('no credit'));
    expect((await ask(BrainMaker.openai, 429, {'code': 'rate_limit_exceeded'})).words, contains('wait a little'));
    expect((await ask(BrainMaker.openai, 418, {'message': 'x' * 900})).words.length, lessThan(230));
  });

  test('no internet, a page that is not the service, and a key no header can carry', () async {
    final brain = Brain.of(
      BrainMaker.anthropic,
      connect: () => HttpClient()..connectionFactory = (_, _, _) => throw const SocketException('none'),
    );
    await expectLater(brain.models('k'), throwsA(BrainProblem.offline));
    service.answer = (request, _) async {
      request.response.write('<html>Sign in to the hotel</html>');
      await request.response.close();
    };
    await expectLater(service.brain(BrainMaker.openai).models('k'), throwsA(isA<BrainProblem>()));
    await expectLater(service.brain(BrainMaker.openai).models('k\nx'), throwsA(isA<BrainProblem>()));
  });
}
