import 'package:castlemobile/calendar/month_book.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/lataif/lataif_counter.dart';
import 'package:castlemobile/qadha/prayer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Tuesday the 29th has all three, the 28th only zikir, and November one prayer.
Future<void> _fill(CastleMemory memory) async {
  final zikir = await memory.zikir.all();
  await memory.zikirDays.put(ZikirDay(zikir: zikir.first.uid, day: '2026-12-29', count: 30));
  // Another phone's row of the same day is added to it.
  await memory.zikirDays.put(ZikirDay(zikir: zikir.first.uid, day: '2026-12-29', count: 3, here: false));
  await memory.zikirDays.put(ZikirDay(zikir: zikir.last.uid, day: '2026-12-29', count: 100));
  await memory.zikirDays.put(ZikirDay(zikir: zikir.first.uid, day: '2026-12-28', count: 7));
  await memory.prayersReplaced.put(ReplacedPrayer(prayer: Prayer.zohor, day: '2026-12-29', minute: 812));
  await memory.prayersReplaced.put(ReplacedPrayer(prayer: Prayer.subuh, day: '2026-12-29', minute: 365));
  await memory.prayersReplaced.put(ReplacedPrayer(prayer: Prayer.isyak, day: '2026-11-30', minute: 1200));
  final qalbi = (await memory.lataif.all()).first;
  await memory.lataifDays.put(LatifaDay(latifa: qalbi.uid, day: '2026-12-29', count: 5));
  await memory.warid.put(Warid(latifa: qalbi.uid, day: '2026-12-20', words: 'A private word'));
}

void main() {
  setUpAll(loadFont);

  test('a month holds its own days, each kind by itself, and Lataif only while it is on', () async {
    final memory = await emptyMemory();
    addTearDown(memory.close);
    await _fill(memory);
    final december = DateTime(2026, 12);
    var book = await MonthBook.read(memory, december);
    expect(book.kinds, [Worship.zikir, Worship.qadha]);
    expect(book['2026-12-29'].zikir, [(name: 'Selawat', count: 100), (name: 'Subhanallah', count: 33)]);
    expect(book['2026-12-29'].prayers, [(prayer: Prayer.subuh, minute: 365), (prayer: Prayer.zohor, minute: 812)]);
    expect(book['2026-12-29'].lataif, isEmpty);
    expect(book['2026-12-20'].warid, isEmpty, reason: 'nothing of Lataif shows while it is off');
    expect(book['2026-11-30'].countOf(Worship.qadha), 0, reason: 'another month');
    expect(book.shareOf(Worship.zikir, '2026-12-29'), 1);
    expect(book.shareOf(Worship.zikir, '2026-12-28'), closeTo(7 / 133, 0.001));
    expect(book.shareOf(Worship.qadha, '2026-12-28'), 0);

    await LataifChoices(memory.preferences).setOn(true);
    book = await MonthBook.read(memory, december);
    expect(book.kinds, Worship.values);
    expect(book['2026-12-20'].warid.single.warid.words, 'A private word');
    expect(book['2026-12-20'].has(Worship.lataif), isTrue);
    expect([for (final l in book['2026-12-29'].lataif) (l.latifa.name, l.count)], [('Qalbi', 5)]);
    expect((await MonthBook.read(memory, DateTime(2026, 11)))['2026-11-30'].countOf(Worship.qadha), 1);
  });

  Future<CastleMemory> openPage(WidgetTester tester, {bool lataif = true, Size size = const Size(412, 915)}) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() async {
      await _fill(memory);
      if (lataif) await LataifChoices(memory.preferences).setOn(true);
    });
    await openApp(tester, memory: memory);
    await tester.tap(find.text('Settings').hitTestable());
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Calendar').hitTestable(),
      80,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.tap(find.text('Calendar').hitTestable());
    await settle(tester);
    return memory;
  }

  testWidgets('a tapped day opens with everything of it', (tester) async {
    await openPage(tester);
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.text('29'));
    await settle(tester);
    for (final words in ['Yesterday', '133', '33', '100', '2 replaced', 'Subuh', '6:05 AM', '1:32 PM', 'Qalbi', '5']) {
      expect(find.text(words).hitTestable(), findsWidgets, reason: words);
    }
    expect(find.text('Isyak'), findsNothing);
  });

  testWidgets('a day with nothing says so calmly, and a day ahead does not open', (tester) async {
    await openPage(tester);
    await tester.tap(find.text('31'));
    await settle(tester);
    expect(find.text('Nothing is kept for this day.'), findsNothing);
    await tester.tap(find.text('14'));
    await settle(tester);
    expect(find.text('Nothing is kept for this day.'), findsOneWidget);
  });

  testWidgets('months go back, and never past this one', (tester) async {
    await openPage(tester);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right_rounded)).onPressed, isNull);
    await tester.tap(find.byTooltip('The month before'));
    await settle(tester);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('31'), findsNothing);
    await tester.tap(find.text('30'));
    await settle(tester);
    expect(find.text('Isyak'), findsOneWidget);
  });

  testWidgets('one kind alone, and a screen reader hears what each day has', (tester) async {
    final handle = tester.ensureSemantics();
    await openPage(tester);
    expect(find.bySemanticsLabel('29 December 2026, Zikir, Qadha, Lataif'), findsOneWidget);
    expect(find.bySemanticsLabel('28 December 2026, Zikir'), findsOneWidget);
    await tester.tap(find.text('Qadha').hitTestable());
    await settle(tester);
    expect(find.text('Only Qadha. A brighter day has more.'), findsOneWidget);
    await tester.tap(find.text('Qadha').hitTestable());
    await settle(tester);
    expect(find.text('Tap a day to open it.'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('Lataif is not named while it is off', (tester) async {
    await openPage(tester, lataif: false);
    expect(find.text('Zikir').hitTestable(), findsOneWidget);
    expect(find.text('Lataif').hitTestable(), findsNothing);
    await tester.tap(find.text('29'));
    await settle(tester);
    expect(find.text('Qalbi'), findsNothing);
  });

  testWidgets('it fits a small phone with large letters', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openPage(tester, size: const Size(320, 568));
    await tester.tap(find.text('9').first);
    await settle(tester);
    expect(find.text('Nothing is kept for this day.'), findsOneWidget);
  });
}
