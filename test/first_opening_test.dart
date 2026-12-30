import 'package:castlemobile/brain/brain.dart';
import 'package:castlemobile/brain/chosen_brain.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'brain_test.dart' show anthropicList;
import 'support.dart';

void main() {
  setUpAll(loadFont);
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 1400);
    addTearDown(view.reset);
  });

  Future<void> names(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(0), 'Nova');
    await tester.enterText(find.byType(TextField).at(1), 'Sam');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await settle(tester);
  }

  testWidgets('with Later, everything but talking is there', (tester) async {
    final memory = await openApp(tester, opened: false);
    expect(find.byType(CastleTabBar), findsNothing);
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('A companion of your own'), findsOneWidget, reason: 'no name yet, so no next');

    await names(tester);
    expect(find.text('So that Nova can talk'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await settle(tester);
    expect(find.byType(CastleTabBar), findsOneWidget);
    expect(find.text('Nova'), findsWidgets);
    expect(memory.companion.value!.memberName, 'Sam');
    expect(memory.companion.value!.character, contains('Warm'));
    expect(ChosenBrain(memory).maker, isNull);
  });

  testWidgets('back from the key keeps the names, and the names survive the screen being built again', (tester) async {
    await openApp(tester, opened: false);
    await names(tester);
    await tester.restartAndRestore();
    await settle(tester);
    expect(find.text('So that Nova can talk'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Nova'), findsOneWidget);
  });

  testWidgets('a wrong key is not kept; a right one is, with its first model', (tester) async {
    final service = (await tester.runAsync(FakeService.open))!;
    addTearDown(() => tester.runAsync(service.close));
    final memory = await openApp(tester, opened: false, brainOf: service.brain);
    await names(tester);

    Future<void> tryKey(String key) async {
      await tester.enterText(find.byType(TextField).last, key);
      await tester.pump();
      await tester.tap(find.text('Test and keep it'));
      for (var i = 0; i < 10; i++) {
        await settle(tester);
      }
    }

    await tester.tap(find.text('Anthropic'));
    await settle(tester);
    service.says(401, {
      'error': {'type': 'authentication_error'},
    });
    await tryKey('a-wrong-key-0000');
    expect(find.text('Anthropic did not accept this key.'), findsOneWidget);
    expect(memory.keys.has(BrainMaker.anthropic.key), isFalse);

    service.says(200, anthropicList);
    await tryKey('a-right-key-1234');
    expect(find.text('The key works.'), findsOneWidget);
    expect(find.text('...1234'), findsOneWidget);
    expect(ChosenBrain(memory).model!.id, 'claude-opus-5-6');
    expect(ChosenBrain(memory).model!.effort, isTrue);
    expect(memory.preferences['brain_model'], isNot(contains('1234')));

    await tester.tap(find.text('Come in'));
    await settle(tester);
    expect(find.byType(CastleTabBar), findsOneWidget);
  });

  testWidgets('the companion is changed in Settings', (tester) async {
    final memory = await openApp(tester);
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Settings')));
    await settle(tester);
    await tester.tap(find.text('Companion'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Luna');
    await tester.tap(find.text('Playful'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect((memory.companion.value!.name, memory.companion.value!.memberName), ('Luna', 'Sam'));
    expect(memory.companion.value!.character, contains('Playful'));
    expect(find.text('Luna'), findsWidgets);
  });
}
