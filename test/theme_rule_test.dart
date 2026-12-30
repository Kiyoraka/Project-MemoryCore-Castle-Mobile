import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A colour written in a screen is a colour a new theme cannot change.
void main() {
  test('no colour is named outside lib/theme', () {
    final named = RegExp(r'\bColors\.|\bColor\(0x(?!00000000\))|Color\.from');
    final found = <String>[
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && !file.path.replaceAll(r'\', '/').startsWith('lib/theme/'))
          for (final (i, line) in file.readAsLinesSync().indexed)
            if (named.hasMatch(line)) '${file.path}:${i + 1}: ${line.trim()}',
    ];
    expect(found, isEmpty);
  });
}
