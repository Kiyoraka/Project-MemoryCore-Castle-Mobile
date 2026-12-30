import 'package:castlemobile/data/backup.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/numbers.dart';
import 'package:castlemobile/zikir/the_five.dart';
import 'package:castlemobile/zikir/zikir_counter.dart';
import 'package:castlemobile/zikir/zikir_looks.dart';
import 'package:castlemobile/zikir/zikir_paint.dart';
import 'package:castlemobile/zikir/zikir_totals.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';
import 'zikir_words.dart';

Finder _page() => find.byType(Scrollable).hitTestable().first;

void main() {
  group('memory', () {
    late CastleMemory memory;
    var clock = testNow;
    final open = <ZikirCounter>[];

    Future<ZikirCounter> counter([CastleMemory? of]) async {
      final made = ZikirCounter(of ?? memory);
      open.add(made);
      while (!made.ready) {
        await Future<void>.delayed(Duration.zero);
      }
      return made;
    }

    setUp(() async {
      clock = testNow;
      memory = await emptyMemory(now: () => clock);
    });
    tearDown(() async {
      for (final c in open) {
        await c.settled();
        c.dispose();
      }
      open.clear();
      await memory.close();
    });

    test('the five have exactly the checked letters and vowels', () async {
      final five = await memory.zikir.all();
      expect({for (final z in five) z.name: z.arabic}, checkedWords);
      expect({for (final z in five) z.uid}, TheFive.uids);
      expect(five.last.uid, TheFive.selawat);
      expect((arabic: five.last.arabic, meaning: five.last.meaning), TheFive.plain);
      expect(TheFive.sayyidina.arabic, checkedSayyidina);
    });

    test('a round fills, closes at the number and begins again', () async {
      final c = await counter();
      await c.choices.setNumber(3);
      expect([for (var i = 0; i < 4; i++) c.count()], [false, false, true, false]);
      expect((c.place, c.rounds, c.today), (1, 1, 4));
      c.undo();
      expect((c.place, c.rounds, c.today), (0, 1, 3));
      c.undo();
      expect(c.today, 3, reason: 'nothing of this round is left to take back');
    });

    test('taking back the one that reached the number takes the round back too', () async {
      final c = await counter();
      await c.choices.setNumber(2);
      c
        ..count()
        ..count()
        ..undo();
      expect((c.place, c.rounds, c.today), (1, 0, 1));
      expect(c.count(), isTrue);
    });

    test('starting again keeps what was said today, and can be taken back', () async {
      final c = await counter();
      c
        ..count()
        ..count();
      final back = c.startAgain();
      expect((c.place, c.today), (0, 2));
      back();
      expect((c.place, c.today), (2, 2));
      final late = c.startAgain();
      c.count();
      late();
      expect((c.place, c.today), (1, 3), reason: 'a new round had begun');
    });

    test('many added at once are whole rounds, and the count of the day is exact', () async {
      final c = await counter();
      await c.choices.setNumber(33);
      c.count();
      var back = c.add(100);
      expect((c.place, c.rounds, c.today), (33, 3, 101));
      back();
      expect((c.place, c.rounds, c.today), (1, 0, 1));
      c.add(32);
      expect((c.place, c.rounds, c.today), (33, 1, 33), reason: 'it stands at the number, as after the last tap');
      c.add(33);
      expect((c.place, c.rounds, c.today), (33, 2, 66));
      back = c.add(5);
      c.count();
      back();
      expect((c.place, c.today), (6, 72), reason: 'something was counted since');
    });

    test('a closed app loses nothing, and midnight begins a new day', () async {
      final c = await counter();
      for (var i = 0; i < 40; i++) {
        c.count();
      }
      await c.settled();
      final again = await counter();
      expect((again.place, again.rounds, again.today), (7, 1, 40));

      clock = DateTime(2026, 12, 31, 0, 0, 1);
      again.count();
      expect((again.place, again.rounds, again.today), (1, 0, 1));
      await again.settled();
      expect({for (final d in await memory.zikirDays.all()) d.day: d.count}, {'2026-12-30': 40, '2026-12-31': 1});
    });

    test('one with its own number uses it, and a smaller number begins the round again', () async {
      final c = await counter();
      for (var i = 0; i < 10; i++) {
        c.count();
      }
      await c.choices.setNumber(7);
      expect((c.number, c.place, c.today), (7, 0, 10));
      final own = await memory.zikir.put(Zikir(name: 'Own', target: 100, position: 6));
      await c.choices.setChosen(own.uid);
      while (c.list.length < 6) {
        await Future<void>.delayed(Duration.zero);
      }
      expect((c.zikir.name, c.number, c.today), ('Own', 100, 0));
    });

    test('a day brought back from a backup is added to, and never twice', () async {
      final c = await counter();
      c
        ..count()
        ..count();
      await c.settled();
      final file = await Backup(memory).write();
      final fresh = await emptyMemory(now: () => clock);
      addTearDown(fresh.close);
      final there = await counter(fresh);
      there.count();
      await there.settled();
      for (var i = 0; i < 2; i++) {
        await Backup(fresh).bringBack(await Backup(fresh).read(file));
      }
      final after = await counter(fresh);
      expect((after.today, after.place), (3, 1));
      after.count();
      await after.settled();
      // Brought back once more: the older file does not take away what came later.
      await Backup(fresh).bringBack(await Backup(fresh).read(file));
      expect((await counter(fresh)).today, 4);
    });
  });

  test('33 beads for any number', () {
    expect(
      [
        for (final p in [0, 1, 32, 33]) BeadsPainter.litAt(p, 33),
      ],
      [0, 1, 32, 33],
    );
    expect(
      [
        for (final p in [0, 1, 50, 99, 100]) BeadsPainter.litAt(p, 100),
      ],
      [0, 1, 16, 32, 33],
    );
    expect(
      [
        for (final p in [1, 6, 7]) BeadsPainter.litAt(p, 7),
      ],
      [4, 28, 33],
    );
  });

  test('totals only add, and a removed one keeps its count', () {
    // A Wednesday: the week began on Monday the 28th.
    ZikirDay on(String day, String zikir, int count) => ZikirDay(zikir: zikir, day: day, count: count);
    final totals = ZikirTotals([
      on('2026-11-01', 'a', 5),
      on('2026-12-27', 'a', 10),
      on('2026-12-28', 'b', 20),
      on('2026-12-30', 'gone', 40),
      on('2026-12-30', 'b', 1),
      on('2026-10-01', 'b', 0),
    ], testNow);
    expect((totals.all, totals.today, totals.thisWeek, totals.thisMonth), (76, 41, 61, 71));
    expect(totals.since, '2026-11-01');
    final list = [Zikir(uid: 'a', name: 'A', position: 1), Zikir(uid: 'b', name: 'B', position: 2)];
    expect(totals.named(list), [(name: 'B', count: 21), (name: 'A', count: 15), (name: 'Removed', count: 40)]);
  });

  test('numbers are read and written plainly', () {
    expect(
      [
        for (final n in [0, 999, 1000, 12840, 1234567]) grouped(n),
      ],
      ['0', '999', '1,000', '12,840', '1,234,567'],
    );
    expect(
      [
        for (final t in ['7', ' 100 ', '0', '', '-3', '100000']) readNumber(t),
      ],
      [7, 100, null, null, null, null],
    );
  });

  group('page', () {
    final trembled = <String>[];
    setUpAll(() async {
      await loadFont();
      await (FontLoader('Amiri')..addFont(rootBundle.load('assets/fonts/Amiri.ttf'))).load();
    });
    setUp(() {
      trembled.clear();
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('castle/tremble');
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        trembled.add(call.method);
        return null;
      });
      addTearDown(() => binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    });

    void sized(WidgetTester tester, Size size) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
    }

    Future<CastleMemory> openPage(
      WidgetTester tester, {
      ZikirLook? look,
      int? number,
      bool counting = true,
      Future<void> Function(CastleMemory)? before,
    }) async {
      final memory = (await tester.runAsync(emptyMemory))!;
      await tester.runAsync(() async {
        if (before != null) await before(memory);
        if (look != null) await ZikirChoices(memory.preferences).setLook(look);
        if (number != null) await ZikirChoices(memory.preferences).setNumber(number);
      });
      await openApp(tester, memory: memory);
      await tester.tap(find.text('Settings').hitTestable());
      await settle(tester);
      await tester.scrollUntilVisible(find.text('Zikir').hitTestable(), 80, scrollable: _page());
      await tester.tap(find.text('Zikir').hitTestable());
      await settle(tester);
      if (counting) {
        await tester.scrollUntilVisible(find.text('Open Zikir').hitTestable(), 80, scrollable: _page());
        await tester.tap(find.text('Open Zikir').hitTestable());
        await settle(tester);
      }
      return memory;
    }

    testWidgets('a tap anywhere counts, a tremble comes at the number, a button does not count', (tester) async {
      sized(tester, const Size(412, 915));
      final memory = await openPage(tester, number: 3);
      expect(find.text(checkedWords['Subhanallah']!), findsOneWidget);
      for (final at in const [Offset(30, 200), Offset(380, 600)]) {
        await tester.tapAt(at);
      }
      await settle(tester);
      expect(trembled, isEmpty);
      await tester.tapAt(const Offset(200, 420));
      await settle(tester);
      expect(trembled, ['once']);
      expect(find.text('Today 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Undo'));
      await settle(tester);
      expect(find.text('Today 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Start again'));
      await settle(tester);
      expect(find.text('Started again'), findsOneWidget);
      expect((await tester.runAsync(memory.zikirDays.all))!.single.count, 2);

      await tester.runAsync(() => ZikirChoices(memory.preferences).setTrembles(false));
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(const Offset(200, 420));
      }
      await settle(tester);
      expect(trembled, ['once'], reason: 'the member switched it off');
    });

    testWidgets('another one is chosen in the list, and each keeps its own count', (tester) async {
      sized(tester, const Size(412, 915));
      final memory = await openPage(tester, look: ZikirLook.beads);
      await tester.tapAt(const Offset(200, 420));
      await settle(tester);
      await tester.tap(find.text('Glory be to Allah'));
      await settle(tester);
      await tester.tap(find.text('Istighfar'));
      await settle(tester);
      expect(find.text('I ask Allah for forgiveness'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(3), reason: 'the count, the rounds and today');
      expect(ZikirChoices(memory.preferences).chosen, isNotNull);
    });

    testWidgets('a swipe on the quiet page chooses the next, and does not count', (tester) async {
      sized(tester, const Size(412, 915));
      final memory = await openPage(tester, look: ZikirLook.quiet);
      await tester.drag(find.text('Subhanallah'), const Offset(-330, 0));
      await settle(tester);
      expect((await tester.runAsync(memory.zikirDays.all)), isEmpty);
      await tester.tapAt(const Offset(200, 500));
      await settle(tester);
      expect(find.text('32 more to 33'), findsOneWidget);
      final five = (await tester.runAsync(memory.zikir.all))!;
      expect((await tester.runAsync(memory.zikirDays.all))!.single.zikir, five[1].uid);
    });

    testWidgets('every look fits a small phone with large letters, and the longest words', (tester) async {
      sized(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final memory = await openPage(tester, number: ZikirChoices.mostNumber);
      final selawat = (await tester.runAsync(memory.zikir.all))!.last;
      final choices = ZikirChoices(memory.preferences);
      await tester.runAsync(() async {
        await memory.zikir.put(
          Zikir(
            uid: selawat.uid,
            name: selawat.name,
            meaning: TheFive.sayyidina.meaning,
            arabic: TheFive.sayyidina.arabic,
            position: selawat.position,
          ),
        );
        await choices.setChosen(selawat.uid);
      });
      for (final look in ZikirLook.values) {
        await tester.runAsync(() => choices.setLook(look));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: look.label);
        expect(find.byType(ZikirLookView), findsOneWidget);
        expect(find.text(checkedSayyidina), findsWidgets);
      }
    });

    testWidgets('settings: the look, the number and the way to Today', (tester) async {
      sized(tester, const Size(412, 1400));
      final memory = await openPage(tester, counting: false);
      final choices = ZikirChoices(memory.preferences);
      expect(find.text('Nothing counted yet'), findsOneWidget);
      await tester.tap(find.text('Beads'));
      await settle(tester);
      expect(choices.look, ZikirLook.beads);
      await tester.tap(find.text('100'));
      await settle(tester);
      expect(choices.number, 100);
      await tester.tap(find.text('Own'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '70');
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(choices.number, 70);
      expect(find.text('Own: 70'), findsOneWidget);
      await tester.tap(find.text('Vibrate at my number'));
      await tester.tap(find.text('Show the Arabic'));
      await tester.tap(find.text('Show on Today'));
      await settle(tester);
      expect((choices.trembles, choices.arabic, choices.onToday), (false, false, true));

      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      await tester.tap(find.text('Today').hitTestable());
      await settle(tester);
      expect(find.text('0 today').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Zikir').hitTestable());
      await settle(tester);
      expect(find.text('of 70'), findsOneWidget);
    });

    testWidgets('one of my own is added, changed, removed and brought back', (tester) async {
      sized(tester, const Size(412, 1400));
      final memory = await openPage(tester, counting: false);
      await tester.tap(find.text('My zikir'));
      await settle(tester);
      await tester.tap(find.text('Add my own'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Morning');
      await tester.enterText(find.byType(TextField).at(3), '7');
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      final own = (await tester.runAsync(memory.zikir.all))!.last;
      expect((own.name, own.target, own.position), ('Morning', 7, 6));
      expect(find.text('7 each round'), findsOneWidget);

      await tester.tap(find.text('Morning'));
      await settle(tester);
      await tester.tap(find.text('Remove'));
      await settle(tester);
      expect(find.text('Morning'), findsNothing);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.text('Morning'), findsOneWidget);
    });

    testWidgets('the five keep their words; only the selawat has a second form', (tester) async {
      sized(tester, const Size(412, 1400));
      final memory = await openPage(tester, counting: false);
      await tester.tap(find.text('My zikir'));
      await settle(tester);
      await tester.tap(find.text('Subhanallah'));
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget, reason: 'only its number');
      expect(find.text('Remove'), findsNothing);
      await tester.enterText(find.byType(TextField), '33');
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      await tester.tap(find.text('Selawat'));
      await settle(tester);
      await tester.tap(find.byType(Switch));
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      final five = (await tester.runAsync(memory.zikir.all))!;
      expect((five.first.arabic, five.first.target), (checkedWords['Subhanallah'], 33));
      expect((five.last.arabic, five.last.meaning), (checkedSayyidina, 'O Allah, bless our master Muhammad'));
    });

    testWidgets('settings and Overall fit a small phone with large letters', (tester) async {
      sized(tester, const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openPage(
        tester,
        counting: false,
        before: (memory) async {
          for (final z in await memory.zikir.all()) {
            await memory.zikirDays.put(ZikirDay(zikir: z.uid, day: '2026-12-30', count: 1234567));
          }
        },
      );
      await tester.tap(find.text('Overall'));
      await settle(tester);
      expect(find.text('since 30 December 2026'), findsOneWidget);
      await tester.drag(_page(), const Offset(0, -600));
      await settle(tester);
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      await tester.drag(_page(), const Offset(0, -2000));
      await settle(tester);
      expect(find.text('Show the Arabic').hitTestable(), findsOneWidget);
    });
  });
}
