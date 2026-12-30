import 'package:flutter/services.dart';

/// One piece of a manual page.
sealed class ManualPart {
  const ManualPart();
}

class ManualText extends ManualPart {
  const ManualText(this.words);

  final String words;
}

class ManualStep extends ManualPart {
  const ManualStep(this.number, this.words);

  final int number;
  final String words;
}

class ManualPoint extends ManualPart {
  const ManualPoint(this.words);

  final String words;
}

class ManualTip extends ManualPart {
  const ManualTip(this.words);

  final String words;
}

class ManualPicture extends ManualPart {
  const ManualPicture(this.file, this.about);

  final String file;

  /// What it shows, for one who cannot see it.
  final String about;
}

class ManualLink extends ManualPart {
  const ManualLink(this.address, this.label);

  final Uri address;
  final String label;
}

class ManualPage {
  const ManualPage(this.id, this.title, this.parts);

  final String id;
  final String title;
  final List<ManualPart> parts;
}

/// The user manual, inside the app, so it can be read with no internet.
abstract final class Manual {
  static const aiKey = '08-ai-key';
  static const googleKey = '09-google-key';
  static const voiceKey = '10-elevenlabs-key';
  static const privacyPolicy = '15-privacy-policy';

  static const pages = [
    '01-first-opening',
    '02-chat',
    '03-diary',
    '04-today',
    '05-map',
    '06-voice',
    '07-backup',
    aiKey,
    googleKey,
    voiceKey,
    '11-privacy',
    '12-zikir',
    '13-qadha',
    '14-lataif',
    '16-calendar',
    privacyPolicy,
  ];

  static const folder = 'assets/manual';

  static Future<ManualPage> read(String id) async => parse(id, await rootBundle.loadString('$folder/$id.md'));

  static final _step = RegExp(r'^(\d+)\. (.+)$');
  static final _picture = RegExp(r'^!\[(.+)\]\((.+)\)$');
  static final _link = RegExp(r'^-> (https://\S+) \| (.+)$');

  /// The few marks our pages use, one piece to a line. A line of a kind it does not know is plain words.
  static ManualPage parse(String id, String text) {
    var title = '';
    final parts = <ManualPart>[];
    for (final line in text.split('\n').map((l) => l.trim())) {
      if (line.isEmpty) continue;
      if (line.startsWith('# ')) {
        title = line.substring(2);
      } else if (_step.firstMatch(line) case final m?) {
        parts.add(ManualStep(int.parse(m[1]!), m[2]!));
      } else if (line.startsWith('- ')) {
        parts.add(ManualPoint(line.substring(2)));
      } else if (line.startsWith('> ')) {
        parts.add(ManualTip(line.substring(2)));
      } else if (_picture.firstMatch(line) case final m?) {
        parts.add(ManualPicture(m[2]!, m[1]!));
      } else if (_link.firstMatch(line) case final m?) {
        parts.add(ManualLink(Uri.parse(m[1]!), m[2]!));
      } else {
        parts.add(ManualText(line));
      }
    }
    return ManualPage(id, title, parts);
  }
}
