import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'brain.dart';

/// One turn of the talk as a brain reads it.
typedef Turn = ({bool fromMember, String words});

sealed class BrainNews {
  const BrainNews();
}

/// The next few words of the answer.
class BrainWords extends BrainNews {
  const BrainWords(this.words);

  final String words;
}

enum BrainEnding { whole, cutShort, declined }

class BrainEnd extends BrainNews {
  const BrainEnd(this.ending);

  final BrainEnding ending;
}

/// What a service said in one line of its stream; none when the line says nothing of use here.
typedef ReadEvent = BrainNews? Function(Map<String, dynamic> event);

/// Sends one request and gives the answer as it is written. Cancelling the stream ends the request at once, so nothing
/// more is written, or paid for. A connection lost on the way is an answer cut short when words had already come.
Stream<BrainNews> streamAnswer({
  required HttpClient client,
  required Uri address,
  required Map<String, String> headers,
  required Map<String, Object?> body,
  required ReadEvent read,
  required BrainProblem Function(int status, Map<String, dynamic> error) problem,
  Duration silence = const Duration(seconds: 120),
}) {
  late final StreamController<BrainNews> out;
  var spoke = false;

  Future<void> run() async {
    try {
      final request = await client.postUrl(address);
      headers.forEach(request.headers.set);
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
      final response = await request.close().timeout(silence);
      if (response.statusCode != 200) {
        final said = await response.transform(utf8.decoder).join().timeout(silence);
        throw problem(response.statusCode, Brain.errorIn(said));
      }
      final lines = response.timeout(silence).transform(utf8.decoder).transform(const LineSplitter());
      await for (final line in lines) {
        if (out.isClosed) return;
        if (!line.startsWith('data:')) continue;
        final data = line.substring(5).trim();
        if (data == '[DONE]') break;
        final news = read(jsonDecode(data) as Map<String, dynamic>);
        if (news == null) continue;
        out.add(news);
        if (news is BrainEnd) return;
        spoke = true;
      }
      if (!spoke) throw BrainProblem.offline;
      out.add(const BrainEnd(BrainEnding.cutShort));
    } on BrainProblem catch (e) {
      if (!out.isClosed) out.addError(e);
    } on Exception {
      // The line broke, or fell silent, or what came was not the service's own.
      if (out.isClosed) return;
      spoke ? out.add(const BrainEnd(BrainEnding.cutShort)) : out.addError(BrainProblem.offline);
    } finally {
      client.close(force: true);
      if (!out.isClosed) unawaited(out.close());
    }
  }

  out = StreamController<BrainNews>(onListen: () => unawaited(run()), onCancel: () => client.close(force: true));
  return out.stream;
}
