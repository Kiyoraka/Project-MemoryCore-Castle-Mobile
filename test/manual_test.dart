import 'dart:io';

import 'package:castlemobile/manual.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  setUpAll(loadFont);
  // What one test read stays tied to that test's own clock.
  setUp(rootBundle.clear);

  test('every page on disk is in the list, and is whole', () {
    final files = Directory(Manual.folder).listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toSet();
    expect(files, {for (final id in Manual.pages) '$id.md'});
    final shown = <String>{};
    for (final id in Manual.pages) {
      final page = Manual.parse(id, File('${Manual.folder}/$id.md').readAsStringSync());
      expect(page.title, isNotEmpty, reason: id);
      expect(page.parts.length, greaterThan(3), reason: id);
      for (final part in page.parts) {
        final words = switch (part) {
          ManualText(:final words) ||
          ManualStep(:final words) ||
          ManualPoint(:final words) ||
          ManualTip(:final words) => words,
          ManualPicture(:final about) => about,
          ManualLink(:final label) => label,
        };
        expect(words, isNot(startsWith('->')), reason: '$id: a link that was not understood');
        expect(words, isNot(startsWith('![')), reason: '$id: a picture that was not understood');
        expect('*'.allMatches(words).length.isEven, isTrue, reason: '$id: $words');
        if (part case ManualPicture(:final file)) {
          shown.add(file);
          expect(File('${Manual.folder}/pictures/$file').lengthSync(), greaterThan(2000), reason: file);
        }
      }
    }
    final pictures = Directory('${Manual.folder}/pictures').listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect(shown, pictures, reason: 'no picture is carried for nothing');
  });

  test('the buttons a page names are the buttons the app has', () {
    final app = [for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) f.readAsStringSync()]
        .join();
    for (final label in [
      'Next',
      'Later',
      'I have a backup file',
      'Save diary',
      'Keep it',
      'Write a page myself',
      'Done',
      'Save a backup',
      'Choose a file',
      'Bring it back',
      'Her brain',
      'Her voice',
      'Map key',
      'ElevenLabs key',
      'Test and keep it',
      'Paste',
      'Speak her answers',
      'Credit left',
      'Try again',
      'Open Zikir',
      'Start again',
      'My number',
      'My zikir',
      'Add my own',
      'Show on Today',
      'Add missed prayers',
      'A longer time',
      'What I entered',
      'Enter',
      'Leave Lataif',
      'Write warid',
      'My warid',
      'Add other',
      'Calendar',
    ]) {
      final named = Manual.pages.any((id) => File('${Manual.folder}/$id.md').readAsStringSync().contains(label));
      expect(named && app.contains("'$label'"), isTrue, reason: label);
    }
  });

  testWidgets('each page opens and fits, also with large text', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 5200);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openApp(tester);
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Settings')));
    await settle(tester);
    await tester.tap(find.text('User manual'));
    await settle(tester);
    for (final title in ['The first opening', 'How to get your Google map key', 'What leaves your phone']) {
      await tester.tap(find.text(title));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: title);
      await tester.tap(find.byTooltip('Back').last);
      await settle(tester);
    }
  });

  testWidgets('where a key is asked for, the way to get one is a tap away', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await openApp(tester);
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Map')));
    await settle(tester);
    await tester.tap(find.text('Add a key'));
    await settle(tester);
    await tester.tap(find.text('How do I get one?'));
    await settle(tester);
    expect(find.text('How to get your Google map key'), findsOneWidget);
  });
}
