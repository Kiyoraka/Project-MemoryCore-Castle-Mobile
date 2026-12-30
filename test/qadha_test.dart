import 'package:castlemobile/data/backup.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/qadha/prayer.dart';
import 'package:castlemobile/qadha/qadha_book.dart';
import 'package:castlemobile/qadha/qadha_sums.dart';
import 'package:castlemobile/screens/qadha_screen.dart';
import 'package:castlemobile/widgets/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

MissedPrayers _missed(Prayer prayer, int count, [String from = '2026-12-28', String? to]) =>
    MissedPrayers(prayer: prayer, count: count, fromDay: from, toDay: to ?? from);

ReplacedPrayer _replaced(Prayer prayer, [String day = '2026-12-30', int minute = 0]) =>
    ReplacedPrayer(prayer: prayer, day: day, minute: minute);

Future<QadhaSums> _sumsOf(CastleMemory memory) async =>
    QadhaSums(await memory.prayersMissed.all(), await memory.prayersReplaced.all());

Finder _page() => find.byType(Scrollable).hitTestable().first;

void main() {
  group('sums', () {
    test('missed, replaced and left, of each and in all', () {
      final sums = QadhaSums(
        [_missed(Prayer.subuh, 10), _missed(Prayer.subuh, 3), _missed(Prayer.isyak, 2)],
        [_replaced(Prayer.subuh), _replaced(Prayer.isyak), _replaced(Prayer.subuh)],
      );
      expect([for (final p in Prayer.values) sums.leftOf(p)], [11, 0, 0, 0, 1]);
      expect((sums.missedOf(Prayer.subuh), sums.replacedOf(Prayer.subuh)), (13, 2));
      expect((sums.missed, sums.replaced, sums.left), (15, 3, 12));
    });

    test('never below nothing, and one prayer does not pay for another', () {
      final sums = QadhaSums(
        [_missed(Prayer.asar, 1), _missed(Prayer.zohor, 4)],
        [for (var i = 0; i < 3; i++) _replaced(Prayer.asar)],
      );
      expect((sums.leftOf(Prayer.asar), sums.leftOf(Prayer.zohor), sums.left), (0, 4, 4));
      expect((sums.replaced, sums.missed), (1, 5));
    });

    test('a day tells what was replaced on it, the earliest first', () {
      final sums = QadhaSums(const [], [
        _replaced(Prayer.isyak, '2026-12-30', 1240),
        _replaced(Prayer.subuh, '2026-12-30', 365),
        _replaced(Prayer.zohor, '2026-12-29', 812),
      ]);
      expect(sums.byDay.keys, unorderedEquals(['2026-12-29', '2026-12-30']));
      expect(sums.byDay['2026-12-30'], [(prayer: Prayer.subuh, minute: 365), (prayer: Prayer.isyak, minute: 1240)]);
    });

    test('days are counted by the calendar, both ends included', () {
      expect(daysFromTo(DateTime(2026, 12, 28), DateTime(2026, 12, 28)), 1);
      expect(daysFromTo(DateTime(2025), DateTime(2025, 3, 31)), 90);
      expect(daysFromTo(DateTime(2024), DateTime(2024, 3, 31)), 91, reason: 'a leap year');
      expect(daysFromTo(DateTime(2024, 2, 28), DateTime(2024, 3)), 3);
      expect(daysFromTo(DateTime(2025, 1, 31), DateTime(2025, 2)), 2, reason: 'the end of a month');
      expect(daysFromTo(DateTime(2000), DateTime(2025, 12, 31)), 9497);
      // The hour of the day must not matter, nor a day of 23 or 25 hours between them.
      expect(daysFromTo(DateTime(2025, 3, 1, 23), DateTime(2025, 11, 30)), 275);
    });
  });

  group('memory', () {
    late CastleMemory memory;
    setUp(() async => memory = await emptyMemory());
    tearDown(() => memory.close());

    test('quick taps never record more than is left', () async {
      await memory.prayersMissed.put(_missed(Prayer.subuh, 2));
      final book = QadhaBook(memory);
      final made = await Future.wait([for (var i = 0; i < 5; i++) book.replace(Prayer.subuh)]);
      expect([for (final m in made) m != null], [true, true, false, false, false]);
      expect(await book.replace(Prayer.zohor), isNull, reason: 'nothing of it was missed');
      final kept = await memory.prayersReplaced.all();
      expect([for (final r in kept) (r.day, r.minute)], [('2026-12-30', 780), ('2026-12-30', 780)]);
    });

    test('a count of nothing is refused, unless it was removed', () async {
      await expectLater(memory.prayersMissed.put(_missed(Prayer.subuh, 0)), throwsA(anything));
      final kept = await memory.prayersMissed.put(_missed(Prayer.subuh, 7));
      await memory.prayersMissed.remove(kept.uid);
      expect(await memory.prayersMissed.all(), isEmpty);
      await memory.prayersMissed.put(kept);
      expect((await memory.prayersMissed.all()).single.count, 7);
    });

    test('a backup carried to a fresh phone twice gives the same numbers', () async {
      final book = QadhaBook(memory);
      await book.add([_missed(Prayer.subuh, 90, '2025-01-01', '2025-03-31'), _missed(Prayer.asar, 1)]);
      final gone = await memory.prayersMissed.put(_missed(Prayer.isyak, 5));
      await memory.prayersMissed.remove(gone.uid);
      await book.replace(Prayer.subuh);
      final undone = await book.replace(Prayer.subuh);
      await memory.prayersReplaced.remove(undone!.uid);
      final file = await Backup(memory).write();

      final fresh = await emptyMemory();
      addTearDown(fresh.close);
      for (var i = 0; i < 2; i++) {
        await Backup(fresh).bringBack(await Backup(fresh).read(file));
        final sums = await _sumsOf(fresh);
        expect([for (final p in Prayer.values) sums.leftOf(p)], [89, 0, 1, 0, 0]);
        expect((sums.missed, sums.replaced, sums.byDay.length), (91, 1, 1));
      }
      final range = (await fresh.prayersMissed.all()).firstWhere((m) => m.prayer == Prayer.subuh);
      expect((range.fromDay, range.toDay), ('2025-01-01', '2025-03-31'));
    });
  });

  group('page', () {
    setUpAll(loadFont);

    void sized(WidgetTester tester, Size size, {double letters = 1}) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = letters;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    Future<void> tap(WidgetTester tester, Finder what) async {
      await tester.tap(what);
      await settle(tester);
    }

    Future<CastleMemory> openPage(WidgetTester tester, {List<MissedPrayers> missed = const []}) async {
      final memory = (await tester.runAsync(emptyMemory))!;
      await tester.runAsync(() => QadhaBook(memory).add(missed));
      await openApp(tester, memory: memory);
      await tap(tester, find.text('Settings').hitTestable());
      await tester.scrollUntilVisible(find.text('Qadha').hitTestable(), 80, scrollable: _page());
      await tap(tester, find.text('Qadha').hitTestable());
      return memory;
    }

    Future<QadhaSums> sums(WidgetTester tester, CastleMemory memory) async =>
        (await tester.runAsync(() => _sumsOf(memory)))!;

    /// The Done button of a prayer's row.
    Finder done(Prayer prayer) => find.text('Done').at(prayer.index);

    /// Chooses a day in the open calendar by typing it.
    Future<void> typeDay(WidgetTester tester, String day) async {
      await tap(tester, find.byIcon(Icons.edit_outlined));
      await tester.enterText(find.byType(TextField), day);
      await tap(tester, find.text('OK'));
    }

    testWidgets('empty, then one day is added, and it cannot be entered twice', (tester) async {
      sized(tester, const Size(412, 1100));
      final memory = await openPage(tester);
      expect(find.text('A place to keep count'), findsOneWidget);
      expect(find.text('What I entered'), findsNothing);
      await tap(tester, find.text('Add missed prayers'));
      expect(find.text('Wednesday, 30 December'), findsOneWidget);
      expect(
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right_rounded)).onPressed,
        isNull,
        reason: 'no day that is still to come',
      );
      await tap(tester, find.byTooltip('The day before'));
      await tap(tester, find.byTooltip('The day before'));
      expect(find.text('Monday, 28 December'), findsOneWidget);
      expect(tester.widget<AccentButton>(find.widgetWithText(AccentButton, 'Add prayers')).onPressed, isNull);
      await tap(tester, find.text('Subuh'));
      await tap(tester, find.text('Asar'));
      await tap(tester, find.text('Add 2 prayers'));
      expect(find.text('0 of 2 replaced'), findsOneWidget);

      await tap(tester, find.text('Add missed prayers'));
      await tap(tester, find.byTooltip('The day before'));
      await tap(tester, find.text('Subuh'));
      await tap(tester, find.byTooltip('The day after'));
      expect(find.text('Already added'), findsNothing);
      await tap(tester, find.byTooltip('The day before'));
      await tap(tester, find.byTooltip('The day before'));
      expect(find.text('Already added'), findsNWidgets(2));
      expect(find.text('Add prayers'), findsOneWidget, reason: 'the tick from another day does not count here');
      await tap(tester, find.text('Subuh'));
      expect(find.text('Add prayers'), findsOneWidget);
      await tap(tester, find.text('Zohor'));
      await tap(tester, find.text('Add 1 prayer'));
      final entries = (await tester.runAsync(memory.prayersMissed.all))!;
      expect(
        [for (final e in entries) (e.prayer, e.count, e.fromDay, e.toDay)],
        [
          (Prayer.zohor, 1, '2026-12-28', '2026-12-28'),
          (Prayer.subuh, 1, '2026-12-28', '2026-12-28'),
          (Prayer.asar, 1, '2026-12-28', '2026-12-28'),
        ],
      );
    });

    testWidgets('a longer time fills the numbers, and they can be changed', (tester) async {
      sized(tester, const Size(412, 1100));
      final memory = await openPage(tester, missed: [_missed(Prayer.subuh, 1, '2025-04-01')]);
      await tap(tester, find.text('Add missed prayers'));
      await tap(tester, find.text('A longer time'));
      expect(find.text('Add prayers'), findsNothing, reason: 'the days come first');
      await tap(tester, find.text('From'));
      await typeDay(tester, '01/01/2025');
      await tap(tester, find.text('To'));
      await typeDay(tester, '03/31/2025');
      expect(find.textContaining('90 days. '), findsOneWidget);
      expect(find.text('90'), findsNWidgets(5));

      await tap(tester, find.byTooltip('One Subuh less'));
      await tap(tester, find.byTooltip('One Asar more'));
      await tap(tester, find.text('90').at(1));
      await tester.enterText(find.byType(TextField), '78');
      await settle(tester);
      await tap(tester, find.text('Save'));
      // Zohor and Isyak keep 90; Maghrib is not kept.
      await tap(tester, find.text('90').last);
      await tester.enterText(find.byType(TextField), '0');
      await settle(tester);
      await tap(tester, find.text('Save'));
      await tap(tester, find.text('Add 348 prayers'));
      final range = (await tester.runAsync(() => memory.prayersMissed.all(where: "to_day = '2025-03-31'")))!;
      expect(
        {for (final e in range) e.prayer: e.count},
        {Prayer.subuh: 89, Prayer.zohor: 90, Prayer.asar: 91, Prayer.maghrib: 78},
      );

      // Other days fill the numbers again, and a time of one day knows what that day already holds.
      await tap(tester, find.text('Add missed prayers'));
      await tap(tester, find.text('A longer time'));
      await tap(tester, find.text('From'));
      await typeDay(tester, '04/01/2025');
      await tap(tester, find.text('To'));
      await typeDay(tester, '04/02/2025');
      await tap(tester, find.byTooltip('One Subuh more'));
      expect(find.text('Add 11 prayers'), findsOneWidget);
      await tap(tester, find.text('To'));
      await typeDay(tester, '04/01/2025');
      expect(find.textContaining('1 day. '), findsOneWidget);
      expect(find.text('Already added'), findsOneWidget);
      expect(find.text('Add 4 prayers'), findsOneWidget);
    });

    testWidgets('Done replaces one, Undo takes it back, and it rests at nothing', (tester) async {
      sized(tester, const Size(412, 1100));
      final memory = await openPage(tester, missed: [_missed(Prayer.subuh, 1), _missed(Prayer.zohor, 2)]);
      await tap(tester, done(Prayer.zohor));
      expect(find.text('Zohor replaced.'), findsOneWidget);
      expect(find.text('1 of 3 replaced'), findsOneWidget);
      await tap(tester, find.text('Undo'));
      expect(find.text('0 of 3 replaced'), findsOneWidget);

      await tester.tap(done(Prayer.subuh));
      await tester.tap(done(Prayer.subuh));
      await settle(tester);
      expect((await tester.runAsync(memory.prayersReplaced.all)), hasLength(1));
      await tap(tester, done(Prayer.subuh));
      expect((await sums(tester, memory)).replaced, 1);

      await tap(tester, done(Prayer.zohor));
      await tap(tester, done(Prayer.zohor));
      expect(find.text('All that you entered is replaced. May it be accepted.'), findsOneWidget);
      expect(find.text('3 of 3 replaced'), findsOneWidget);
    });

    testWidgets('an entry is removed and brought back', (tester) async {
      sized(tester, const Size(412, 1100));
      final memory = await openPage(
        tester,
        missed: [_missed(Prayer.isyak, 90, '2025-01-01', '2025-03-31'), _missed(Prayer.asar, 1)],
      );
      await tap(tester, find.text('What I entered'));
      expect(find.text('28 December 2026'), findsOneWidget);
      await tap(tester, find.text('1 January 2025 to 31 March 2025'));
      await tap(tester, find.text('Remove'));
      expect(find.text('Isyak'), findsNothing);
      expect((await sums(tester, memory)).left, 1);
      await tap(tester, find.text('Undo'));
      expect(find.text('Isyak'), findsOneWidget);
      expect((await sums(tester, memory)).left, 91);
    });

    testWidgets('Today shows it only when switched on', (tester) async {
      sized(tester, const Size(412, 1100));
      final memory = await openPage(tester, missed: [_missed(Prayer.subuh, 37)]);
      await tap(tester, find.byTooltip('Back'));
      await tap(tester, find.text('Today').hitTestable());
      expect(find.text('37 left'), findsNothing);
      await tap(tester, find.text('Settings').hitTestable());
      await tap(tester, find.text('Qadha').hitTestable());
      await tap(tester, find.text('Show on Today'));
      expect(QadhaChoices(memory.preferences).onToday, isTrue);
      await tap(tester, find.byTooltip('Back'));
      await tap(tester, find.text('Today').hitTestable());
      expect(find.text('37 left').hitTestable(), findsOneWidget);
      await tap(tester, find.text('Qadha').hitTestable());
      expect(find.byType(QadhaScreen), findsOneWidget);
      await tap(tester, find.text('Show on Today'));
      await tap(tester, find.byTooltip('Back'));
      expect(find.text('Qadha').hitTestable(), findsNothing);
    });

    testWidgets('a small phone with large letters fits every page, and every button can be hit', (tester) async {
      sized(tester, const Size(320, 568), letters: 1.6);
      final handle = tester.ensureSemantics();
      Future<void> look(String page) async {
        for (var i = 0; i < 6; i++) {
          expect(tester.takeException(), isNull, reason: page);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: page);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: page);
          await tester.drag(_page(), const Offset(0, -260));
          await settle(tester);
        }
        await tester.drag(_page(), const Offset(0, 5000));
        await settle(tester);
      }

      Future<void> reach(Finder what) async {
        await tester.scrollUntilVisible(what.hitTestable(), 80, scrollable: _page());
        await tap(tester, what.hitTestable());
      }

      final memory = await openPage(tester);
      await look('empty');
      await tester.runAsync(
        () => QadhaBook(memory).add([
          for (final p in Prayer.values) _missed(p, 99999, '2024-09-30', '2025-09-30'),
          _missed(Prayer.maghrib, 1),
        ]),
      );
      await settle(tester);
      await look('Qadha');
      await reach(find.text('Add missed prayers'));
      await look('one day');
      await tap(tester, find.text('A longer time'));
      for (final row in ['From', 'To']) {
        await tap(tester, find.text(row));
        expect(tester.takeException(), isNull, reason: 'the calendar');
        await tap(tester, find.text('OK'));
      }
      await reach(find.byTooltip('One Subuh more'));
      await tap(tester, find.text('2').hitTestable());
      await tester.enterText(find.byType(TextField), '99999');
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('Save'));
      await look('a longer time');
      await tap(tester, find.byTooltip('Back'));
      await reach(find.text('What I entered'));
      await look('entered');
      await tap(tester, find.text('Subuh').hitTestable());
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  });
}
