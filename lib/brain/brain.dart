import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../data/key_vault.dart';
import 'consent.dart';
import 'talking.dart';

/// Who thinks for the companion, on the member's own key.
enum BrainMaker {
  anthropic(KeyName.anthropic),
  openai(KeyName.openai);

  const BrainMaker(this.key);

  final KeyName key;
  String get label => key.from;
}

/// Something went wrong between the phone and the brain, in words the member can act on.
class BrainProblem implements Exception {
  const BrainProblem(this.words, {this.key = false});

  static const offline = BrainProblem('There is no internet, or the connection was lost.');

  final String words;

  /// The key itself is what is wrong, so changing it is the way on.
  final bool key;

  @override
  String toString() => words;
}

class BrainModel {
  const BrainModel({required this.id, required this.name, this.effort = false});

  final String id;
  final String name;

  /// Whether the model can be asked to think less for a short talk.
  final bool effort;
}

/// One brain, reached over plain HTTPS from this phone. The key goes only into the request's own header.
abstract class Brain {
  Brain({HttpClient Function()? connect}) : _connect = connect ?? _phoneClient;

  factory Brain.of(BrainMaker maker, {HttpClient Function()? connect}) => switch (maker) {
    BrainMaker.anthropic => AnthropicBrain(connect: connect),
    BrainMaker.openai => OpenAiBrain(connect: connect),
  };

  static HttpClient _phoneClient() => HttpClient()..connectionTimeout = const Duration(seconds: 15);
  static const _listWait = Duration(seconds: 25);

  final HttpClient Function() _connect;

  BrainMaker get maker;
  Uri get modelsAddress;
  Map<String, String> headers(String key);
  Map<String, String> talkHeaders(String key, BrainModel model) => headers(key);

  /// The models this key may use, the one to begin with first. It also proves the key.
  List<BrainModel> readModels(Map<String, dynamic> list);

  /// What an answer other than 200 means.
  BrainProblem problem(int status, Map<String, dynamic> error);

  Uri get talkAddress;
  Map<String, Object?> talkBody(BrainModel model, String letter, List<Turn> turns);

  /// Reads one event of the service's stream. It throws a [BrainProblem] when the event is one.
  BrainNews? readEvent(Map<String, dynamic> event);

  /// More than one answer in a talk needs, so a thinking model is not cut off.
  static const mostTokens = 16000;

  /// Says [turns] to the brain, which first reads [letter]: who it is, and what the phone remembers.
  ///
  /// Every word of the member's that goes to a brain goes through here, so here it is held back until they agreed.
  /// [models] sends the key and nothing else, and needs no [consent].
  Stream<BrainNews> talk({
    required Consent consent,
    required String key,
    required BrainModel model,
    required String letter,
    required List<Turn> turns,
  }) {
    if (!consent.given(maker)) {
      return Stream.error(BrainProblem('Nothing was sent. First agree to what goes to ${maker.label}.'));
    }
    return streamAnswer(
      client: _connect(),
      address: talkAddress,
      headers: talkHeaders(key, model),
      body: talkBody(model, letter, turns),
      read: readEvent,
      problem: problem,
    );
  }

  Future<List<BrainModel>> models(String key) async {
    final client = _connect();
    try {
      final body = await () async {
        final request = await client.getUrl(modelsAddress);
        headers(key).forEach(request.headers.set);
        final response = await request.close();
        return (response.statusCode, await response.transform(utf8.decoder).join());
      }().timeout(_listWait);
      if (body.$1 != 200) throw problem(body.$1, errorIn(body.$2));
      final models = readModels(jsonDecode(body.$2) as Map<String, dynamic>);
      if (models.isEmpty) throw BrainProblem('This ${maker.label} key has no model for talking.', key: true);
      return models;
    } on IOException {
      throw BrainProblem.offline;
    } on TimeoutException {
      throw BrainProblem.offline;
    } on FormatException {
      // Letters no header can carry, or an answer that is not the service's own (a hotel's sign-in page).
      throw BrainProblem('${maker.label} could not be reached with this key.', key: true);
    } finally {
      client.close(force: true);
    }
  }

  static Map<String, dynamic> errorIn(String body) {
    try {
      if (jsonDecode(body) case {'error': final Map<String, dynamic> error}) return error;
    } on FormatException {
      // Not the service's own words; the number alone has to say it.
    }
    return const {};
  }

  /// The service's own sentence, for the cases no plain line was written for.
  BrainProblem unknown(int status, Map<String, dynamic> error) {
    final said = '${error['message'] ?? 'error $status'}';
    return BrainProblem('${maker.label} said: ${said.length > 200 ? '${said.substring(0, 200)}...' : said}');
  }
}

class AnthropicBrain extends Brain {
  AnthropicBrain({super.connect});

  static const _version = '2026-10-21';
  static const _first = 'claude-opus-5-6';

  @override
  BrainMaker get maker => BrainMaker.anthropic;

  @override
  Uri get modelsAddress => Uri.https('api.anthropic.com', '/v1/models', {'limit': '100'});

  @override
  Map<String, String> headers(String key) => {'x-api-key': key, 'anthropic-version': _version};

  @override
  Map<String, String> talkHeaders(String key, BrainModel model) => {
    ...headers(key),
    if (_mayDecline.hasMatch(model.id)) 'anthropic-beta': 'server-side-fallback-2026-07-01',
  };

  /// Models whose safety check can decline a harmless question; Anthropic then lets another of its models answer in the
  /// same request.
  static final _mayDecline = RegExp(r'^claude-(fable-5-[12]|opus-5(-[56])?|sonnet-5-[56])$');

  @override
  Uri get talkAddress => Uri.https('api.anthropic.com', '/v1/messages');

  @override
  Map<String, Object?> talkBody(BrainModel model, String letter, List<Turn> turns) => {
    'model': model.id,
    'max_tokens': Brain.mostTokens,
    'stream': true,
    'system': letter,
    'messages': [
      for (final t in turns) {'role': t.fromMember ? 'user' : 'assistant', 'content': t.words},
    ],
    // What was already read in the last minutes is not paid for in full again.
    'cache_control': {'type': 'ephemeral'},
    if (model.effort) 'output_config': {'effort': 'low'},
    if (_mayDecline.hasMatch(model.id)) 'fallbacks': 'default',
  };

  @override
  BrainNews? readEvent(Map<String, dynamic> event) {
    switch (event) {
      case {'type': 'content_block_delta', 'delta': {'type': 'text_delta', 'text': final String words}}:
        return BrainWords(words);
      case {'type': 'message_delta', 'delta': {'stop_reason': final String reason}}:
        return BrainEnd(switch (reason) {
          'end_turn' || 'stop_sequence' => BrainEnding.whole,
          'refusal' => BrainEnding.declined,
          _ => BrainEnding.cutShort,
        });
      case {'type': 'error', 'error': final Map<String, dynamic> error}:
        throw problem(switch (error['type']) {
          'authentication_error' => 401,
          'billing_error' => 402,
          'permission_error' => 403,
          'rate_limit_error' => 429,
          _ => 500,
        }, error);
      default:
        return null;
    }
  }

  @override
  List<BrainModel> readModels(Map<String, dynamic> list) {
    final models = [
      for (final m in (list['data'] as List).cast<Map<String, dynamic>>())
        BrainModel(
          id: m['id'] as String,
          name: m['display_name'] as String? ?? m['id'] as String,
          effort: switch (m['capabilities']) {
            {'effort': {'low': {'supported': true}}} => true,
            _ => false,
          },
        ),
    ];
    return _begin(models, _first);
  }

  @override
  BrainProblem problem(int status, Map<String, dynamic> error) => switch (status) {
    401 => const BrainProblem('Anthropic did not accept this key.', key: true),
    402 => const BrainProblem('There is no credit left at Anthropic for this key.'),
    403 => const BrainProblem('This Anthropic key is not allowed to do this.', key: true),
    404 => const BrainProblem('This model is not there any more. Choose another in Settings, Her brain.'),
    413 => const BrainProblem('That was too long for one message.'),
    429 => const BrainProblem('Anthropic asks to wait: too many messages, or a spending limit was reached.'),
    >= 500 => const BrainProblem('Anthropic is busy at the moment. Try again soon.'),
    _ => unknown(status, error),
  };
}

class OpenAiBrain extends Brain {
  OpenAiBrain({super.connect});

  static const _first = 'gpt-6.2-sol';

  /// OpenAI's list does not say which models talk, so the ones made for something else are known by their names.
  static final _talks = RegExp(r'^(gpt-|o\d)');
  static final _other = RegExp('audio|realtime|image|transcribe|tts|search|codex|embed|moderation|instruct|live');

  /// A name with a day at its end is the same model as the one without.
  static final _dated = RegExp(r'-\d{4}-\d{2}-\d{2}$|-\d{4}$');

  @override
  BrainMaker get maker => BrainMaker.openai;

  @override
  Uri get modelsAddress => Uri.https('api.openai.com', '/v1/models');

  @override
  Map<String, String> headers(String key) => {'authorization': 'Bearer $key'};

  @override
  Uri get talkAddress => Uri.https('api.openai.com', '/v1/responses');

  @override
  Map<String, Object?> talkBody(BrainModel model, String letter, List<Turn> turns) => {
    'model': model.id,
    'instructions': letter,
    'input': [
      for (final t in turns) {'role': t.fromMember ? 'user' : 'assistant', 'content': t.words},
    ],
    'max_output_tokens': Brain.mostTokens,
    'stream': true,
    // The talk is kept on the phone, so OpenAI is asked not to keep it for later requests.
    'store': false,
  };

  @override
  BrainNews? readEvent(Map<String, dynamic> event) {
    switch (event) {
      case {'type': 'response.output_text.delta', 'delta': final String words}:
        return BrainWords(words);
      case {'type': 'response.refusal.delta'}:
        return const BrainEnd(BrainEnding.declined);
      case {'type': 'response.completed'}:
        return const BrainEnd(BrainEnding.whole);
      case {'type': 'response.incomplete', 'response': final Map<String, dynamic> response}:
        return BrainEnd(switch (response['incomplete_details']) {
          {'reason': 'content_filter'} => BrainEnding.declined,
          _ => BrainEnding.cutShort,
        });
      case {'type': 'response.failed', 'response': {'error': final Map<String, dynamic> error}}:
        throw problem('${error['code']}'.contains('rate_limit') ? 429 : 500, error);
      case {'type': 'error'}:
        final error = event['error'] is Map<String, dynamic> ? event['error'] as Map<String, dynamic> : event;
        throw problem('${error['code']}'.contains(RegExp('quota|balance|limit')) ? 429 : 500, error);
      default:
        return null;
    }
  }

  @override
  List<BrainModel> readModels(Map<String, dynamic> list) {
    final all = (list['data'] as List).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (b['created'] as int? ?? 0).compareTo(a['created'] as int? ?? 0));
    final models = [
      for (final m in all)
        if (m['id'] case final String id when _talks.hasMatch(id) && !_other.hasMatch(id) && !_dated.hasMatch(id))
          BrainModel(id: id, name: id),
    ];
    return _begin(models, _first);
  }

  @override
  BrainProblem problem(int status, Map<String, dynamic> error) {
    final code = '${error['code']}';
    if (status == 429 && (error['type'] == 'insufficient_quota' || code.contains(RegExp('quota|balance|limit_exc')))) {
      if (code != 'rate_limit_exceeded') {
        return const BrainProblem('There is no credit left at OpenAI for this key, or its spending limit was reached.');
      }
    }
    return switch (status) {
      401 => const BrainProblem('OpenAI did not accept this key.', key: true),
      403 => const BrainProblem('This OpenAI key is not allowed to do this, or not from this country.', key: true),
      404 => const BrainProblem('This model is not there any more. Choose another in Settings, Her brain.'),
      429 => const BrainProblem('OpenAI asks to wait a little: too many messages at once.'),
      >= 500 => const BrainProblem('OpenAI is busy at the moment. Try again soon.'),
      _ => unknown(status, error),
    };
  }
}

/// [first] goes to the front when the key may use it; the order is the service's own otherwise.
List<BrainModel> _begin(List<BrainModel> models, String first) => [
  ...models.where((m) => m.id == first),
  ...models.where((m) => m.id != first),
];
