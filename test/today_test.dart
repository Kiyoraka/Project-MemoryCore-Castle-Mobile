import 'package:castlemobile/bells.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

Future<void> _open(WidgetTester tester, CastleTab tab) async {
  await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text(tab.label)));
  await settle(tester);
}

void main() {
  setUpAll(loadFont);
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(view.reset);
  });

  testWidgets('a reminder is added, ticked, deleted and brought back', (tester) async {
    final bells = FakeBells();
    final memory = await openApp(tester, bells: bells);
    await _open(tester, CastleTab.today);
    expect(find.text('Nothing to remember.'), findsOneWidget);

    await tester.tap(find.byTooltip('Add reminder'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Pay rent');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Pay rent'), findsWidgets);
    final kept = (await tester.runAsync(memory.reminders.all))!.single;
    expect((kept.words, kept.dueDay, kept.dueMinute), ('Pay rent', '2026-12-30', null));
    expect(bells.asked, 0, reason: 'no time, so nothing to ring and nothing to ask for');

    await tester.tap(find.byType(Checkbox));
    await settle(tester);
    expect((await tester.runAsync(memory.reminders.all))!.single.doneAt, testNow);
    expect(bells.open, isEmpty);

    await tester.tap(find.text('Pay rent').hitTestable());
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('Nothing to remember.'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Pay rent').hitTestable(), findsOneWidget);
  });

  testWidgets('today carries what is late and what has no day, and shows what is coming', (tester) async {
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() async {
      for (final (words, day) in [('late one', '2026-12-28'), ('any day one', null), ('coming one', '2027-01-02')]) {
        await memory.reminders.put(Reminder(words: words, dueDay: day));
      }
      await memory.reminders.put(Reminder(words: 'late but done', dueDay: '2026-12-28', doneAt: testNow));
    });
    await openApp(tester, memory: memory);
    await _open(tester, CastleTab.today);
    expect(find.text('late one'), findsWidgets);
    expect(find.text('any day one'), findsWidgets);
    expect(find.text('late but done'), findsNothing);
    expect(find.text('Coming up'), findsOneWidget);
    expect(find.text('Saturday, 2 January 2027'), findsOneWidget);

    await tester.tap(find.text('28'));
    await settle(tester);
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('late but done'), findsOneWidget);
    expect(find.text('coming one'), findsNothing);
  });

  testWidgets('a note is kept by going back, and an emptied note is gone', (tester) async {
    final memory = await openApp(tester);
    await _open(tester, CastleTab.today);
    await tester.tap(find.byTooltip('Add note'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Milk, eggs');
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    expect(find.text('Milk, eggs').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Milk, eggs').hitTestable());
    await settle(tester);
    await tester.enterText(find.byType(TextField), '  ');
    await tester.tap(find.byTooltip('Done'));
    await settle(tester);
    expect(await tester.runAsync(memory.notes.all), isEmpty);
  });

  testWidgets('a diary page is written, found by a word, and shown on Home', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Write a page'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'The lake');
    await tester.enterText(find.byType(TextField).last, 'A quiet evening.');
    await tester.tap(find.byTooltip('Done'));
    await settle(tester);
    expect(find.text('The lake'), findsOneWidget);

    await tester.tap(find.text('The lake'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'mountain');
    await settle(tester);
    expect(find.text('No page has these words.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'QUIET');
    await settle(tester);
    expect(find.text('A quiet evening.'), findsOneWidget);
  });

  testWidgets('the app going to the background keeps the words', (tester) async {
    final memory = await openApp(tester);
    await tester.tap(find.text('Write a page'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Half a thought');
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect((await tester.runAsync(memory.diary.all))!.single.words, 'Half a thought');
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'A whole thought');
    await tester.tap(find.byTooltip('Done'));
    await settle(tester);
    expect((await tester.runAsync(memory.diary.all))!.single.words, 'A whole thought');
  });

  testWidgets('only what is still ahead is handed to the bell, and Done comes back from it', (tester) async {
    final memory = (await tester.runAsync(emptyMemory))!;
    late Reminder ahead;
    await tester.runAsync(() async {
      ahead = await memory.reminders.put(Reminder(words: 'ahead', dueDay: '2026-12-30', dueMinute: 14 * 60));
      await memory.reminders.put(Reminder(words: 'passed', dueDay: '2026-12-30', dueMinute: 9 * 60));
      await memory.reminders.put(Reminder(words: 'no time', dueDay: '2026-12-31'));
    });
    final bells = FakeBells();
    await openApp(tester, memory: memory, bells: bells);
    expect(bells.ringing, ['ahead 2026-12-30T14:00']);

    bells
      ..answers = [(uid: ahead.uid, at: testNow), (uid: 'gone', at: testNow)]
      ..openedByReminder = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(bells.ringing, isEmpty);
    expect(find.text('Reminders').hitTestable(), findsOneWidget, reason: 'the tapped reminder opened Today');
  });

  testWidgets('silent notifications are said plainly', (tester) async {
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() => memory.reminders.put(Reminder(words: 'ahead', dueDay: '2026-12-31', dueMinute: 600)));
    const BellStatus silent = (allowed: false, exact: false);
    await openApp(
      tester,
      memory: memory,
      bells: FakeBells(current: silent),
    );
    await _open(tester, CastleTab.today);
    expect(find.textContaining('Notifications are off'), findsOneWidget);
  });
}
