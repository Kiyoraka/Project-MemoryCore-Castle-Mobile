import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Why she could not speak, in words the member can act on.
class VoiceProblem implements Exception {
  const VoiceProblem(this.words);

  static const offline = VoiceProblem('There is no internet, so she cannot speak now.');

  final String words;

  @override
  String toString() => words;
}

typedef VoiceChoice = ({String id, String name, String about, String? sample});

/// ElevenLabs, with the member's own key. Only the words to be spoken, the voice and the model are sent.
class ElevenLabs {
  ElevenLabs({HttpClient Function()? connect})
    : _connect = connect ?? (() => HttpClient()..connectionTimeout = const Duration(seconds: 15));

  static const _host = 'api.elevenlabs.io';

  /// Their quick model for talk in more than ninety languages, at half the price of the largest one
  /// (elevenlabs.io/docs/overview/models, read Dec 30 2026).
  static const model = 'eleven_v4_turbo';
  static const _wait = Duration(seconds: 60);
  static const _mostPages = 5;

  final HttpClient Function() _connect;

  Future<Uint8List> _ask(String key, String method, Uri address, [Object? body]) async {
    final client = _connect();
    try {
      final (status, bytes) = await () async {
        final request = await client.openUrl(method, address);
        request.headers.set('xi-api-key', key);
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.add(utf8.encode(jsonEncode(body)));
        }
        final response = await request.close();
        final all = BytesBuilder(copy: false);
        await response.forEach(all.add);
        return (response.statusCode, all.takeBytes());
      }().timeout(_wait);
      if (status == 200) return bytes;
      throw _problem(status, utf8.decode(bytes, allowMalformed: true));
    } on IOException {
      throw VoiceProblem.offline;
    } on TimeoutException {
      throw VoiceProblem.offline;
    } on FormatException {
      throw const VoiceProblem('ElevenLabs could not be reached with this key.');
    } finally {
      client.close(force: true);
    }
  }

  static VoiceProblem _problem(int status, String body) {
    var code = '';
    try {
      if (jsonDecode(body) case {'detail': {'code': final String c}}) code = c;
      if (jsonDecode(body) case {'detail': {'status': final String s}}) code = '$code $s';
    } on FormatException {
      // The number alone has to say it.
    }
    if (status == 402 && code.contains('credit') || code.contains(RegExp('quota|insufficient_credits'))) {
      return const VoiceProblem('There is no credit left at ElevenLabs for this key.');
    }
    if (code.contains(RegExp('voice_access|subscription_required|paid_plan|free_users'))) {
      return const VoiceProblem('This voice is not open to your ElevenLabs plan. Choose another.');
    }
    if (code.contains('permission')) {
      return const VoiceProblem(
        'This key may not do that yet. At elevenlabs.io give it Text to Speech, and Voices: Read.',
      );
    }
    return switch (status) {
      401 => const VoiceProblem('ElevenLabs did not accept this key.'),
      402 => const VoiceProblem('Your ElevenLabs plan does not include this.'),
      403 => const VoiceProblem('This ElevenLabs key is not allowed to do this.'),
      404 => const VoiceProblem('ElevenLabs does not know this voice any more. Choose another.'),
      429 => const VoiceProblem('ElevenLabs asks to wait a little.'),
      >= 500 => const VoiceProblem('ElevenLabs is busy at the moment. Try again soon.'),
      _ => VoiceProblem('ElevenLabs could not do this (it answered $status).'),
    };
  }

  /// The voices of the member's own account, by name. It also proves the key.
  Future<List<VoiceChoice>> voices(String key) async {
    final found = <String, VoiceChoice>{};
    String? next;
    for (var page = 0; page < _mostPages; page++) {
      final address = Uri.https(_host, '/v2/voices', {'page_size': '100', 'next_page_token': ?next});
      final list = jsonDecode(utf8.decode(await _ask(key, 'GET', address))) as Map<String, dynamic>;
      for (final v in (list['voices'] as List).cast<Map<String, dynamic>>()) {
        final labels = v['labels'] is Map ? v['labels'] as Map : const <String, Object?>{};
        final sample = v['preview_url'];
        found[v['voice_id'] as String] = (
          id: v['voice_id'] as String,
          name: v['name'] as String? ?? 'No name',
          about: [
            for (final about in ['gender', 'age', 'accent', 'language']) ?labels[about],
          ].join(', '),
          sample: sample is String && sample.startsWith('https://') ? sample : null,
        );
      }
      next = list['next_page_token'] as String?;
      if (list['has_more'] != true || next == null) break;
    }
    return found.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// How many letters are left this month, and of how many.
  Future<({int left, int of})> credit(String key) async {
    final said = jsonDecode(utf8.decode(await _ask(key, 'GET', Uri.https(_host, '/v1/user/subscription'))));
    if (said case {'character_count': final int used, 'character_limit': final int of}) {
      return (left: of - used < 0 ? 0 : of - used, of: of);
    }
    throw const VoiceProblem('ElevenLabs did not say how much is left.');
  }

  /// The words as an MP3.
  Future<Uint8List> speak(String key, String voice, String words) => _ask(
    key,
    'POST',
    Uri.https(_host, '/v1/text-to-speech/${Uri.encodeComponent(voice)}', {'output_format': 'mp3_44100_64'}),
    {'text': words, 'model_id': model},
  );
}
