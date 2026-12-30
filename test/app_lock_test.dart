import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  setUpAll(loadFont);
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 1100);
    addTearDown(view.reset);
  });

  Future<void> away(WidgetTester tester) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle(tester);
  }

  testWidgets('switched on, it locks after a minute away and at the start, and opens with the phone', (tester) async {
    var clock = testNow;
    final guard = FakeGuard();
    final memory = (await tester.runAsync(() => emptyMemory(now: () => clock)))!;
    await openApp(tester, memory: memory, guard: guard);
    expect(find.text('Locked'), findsNothing);
    expect(guard.asked, 0, reason: 'off until it is switched on');
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Settings')));
    await settle(tester);
    await tester.tap(find.text('App lock'));
    await settle(tester);
    expect((guard.asked, guard.hidden, memory.preferences['app_lock']), (1, true, 'yes'));

    await away(tester);
    clock = clock.add(const Duration(seconds: 30));
    await back(tester);
    expect(find.text('Locked'), findsNothing, reason: 'a short look elsewhere');

    guard.opens = false;
    await away(tester);
    clock = clock.add(const Duration(minutes: 2));
    await back(tester);
    expect(find.text('Locked'), findsOneWidget);
    expect(find.text('App lock'), findsNothing, reason: 'nothing behind the door is shown');
    expect(guard.asked, 2);

    guard.opens = true;
    await tester.tap(find.text('Open'));
    await settle(tester);
    expect(find.text('App lock'), findsOneWidget, reason: 'the page is where it was left');
  });

  testWidgets('a locked app starts locked, and a refused thumb stays outside', (tester) async {
    final guard = FakeGuard(opens: false);
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() => memory.preferences.set('app_lock', 'yes'));
    await openApp(tester, memory: memory, guard: guard);
    expect(find.text('Locked'), findsOneWidget);
    expect(find.text('Welcome home.'), findsNothing);
    expect(guard.asked, 1);
  });

  testWidgets('nobody is shut out for good when the phone has no lock any more', (tester) async {
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() => memory.preferences.set('app_lock', 'yes'));
    await openApp(tester, memory: memory, guard: FakeGuard(has: false));
    expect(find.text('Welcome home.'), findsOneWidget);
  });

  testWidgets('without a lock on the phone the switch says what to do, and a refusal changes nothing', (tester) async {
    final guard = FakeGuard(has: false);
    final memory = await openApp(tester, guard: guard);
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Settings')));
    await settle(tester);
    await tester.tap(find.text('App lock'));
    await settle(tester);
    expect(find.textContaining('has no lock of its own'), findsOneWidget);
    guard
      ..has = true
      ..opens = false;
    await tester.tap(find.text('App lock'));
    await settle(tester);
    expect(memory.preferences['app_lock'], isNull);
  });
}
