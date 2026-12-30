import 'dart:convert';
import 'dart:io';

import 'package:castlemobile/data/backup.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/lataif/lataif_counter.dart';
import 'package:castlemobile/lataif/lataif_day.dart';
import 'package:castlemobile/lataif/lataif_figure.dart';
import 'package:castlemobile/lataif/the_seven.dart';
import 'package:castlemobile/theme/aurora_glass.dart';
import 'package:castlemobile/theme/calm_colours.dart';
import 'package:castlemobile/widgets/glass_chip.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _permission = 'I have permission from my Tuan Mursyid for this.';

void main() {
  group('memory', () {
    late CastleMemory memory;
    var clock = testNow;
    final open = <LataifCounter>[];

    Future<LataifCounter> counter([CastleMemory? of]) async {
      final made = LataifCounter(of ?? memory);
      open.add(made);
      while (!made.ready) {
        await Future<void>.delayed(Duration.zero);
      }
      return made;
    }

    /// Gives one latifa a number, and waits until the counter knows it.
    Future<void> number(LataifCounter c, int? target) async {
      final old = c.latifa;
      await memory.lataif.put(Latifa(uid: old.uid, name: old.name, target: target, position: old.position));
      while (c.number != target) {
        await Future<void>.delayed(Duration.zero);
      }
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

    test('seven, each neutral and with no number, and off', () async {
      final seven = await memory.lataif.all();
      expect([for (final l in seven) l.name], ['Qalbi', 'Ruh', 'Sirr', 'Khafi', 'Akhfa', 'Nafs', 'Kulli']);
      expect(
        [for (final l in seven) l.uid],
        [TheSeven.qalbi, TheSeven.ruh, TheSeven.sirr, TheSeven.khafi, TheSeven.akhfa, TheSeven.nafs, TheSeven.kulli],
      );
      expect([for (final l in seven) ?l.colour, for (final l in seven) ?l.target], isEmpty);
      expect(LataifChoices(memory.preferences).on, isFalse);
    });

    test('without a number it counts on: no rounds, and it never says reached', () async {
      final c = await counter();
      expect([for (var i = 0; i < 150; i++) c.count()], everyElement(isFalse));
      expect((c.number, c.place, c.rounds, c.today), (null, 150, 0, 150));
      c.undo();
      expect((c.place, c.today), (149, 149));
      final back = c.startAgain();
      expect((c.place, c.today), (0, 149));
      back();
      expect(c.place, 149);
    });

    test('with a number a round fills, closes and begins again', () async {
      final c = await counter();
      await number(c, 3);
      expect([for (var i = 0; i < 4; i++) c.count()], [false, false, true, false]);
      expect((c.place, c.rounds, c.today), (1, 1, 4));
      await number(c, null);
      c.count();
      expect((c.place, c.rounds), (2, 1), reason: 'the number was cleared, so it counts on');
    });

    test('each keeps its own count, a closed app loses nothing, and midnight begins a new day', () async {
      final c = await counter();
      c.count();
      await c.choices.setChosen(TheSeven.kulli);
      c
        ..count()
        ..count();
      await c.settled();
      final again = await counter();
      expect((again.latifa.name, again.today), ('Kulli', 2));
      clock = DateTime(2026, 12, 31, 0, 0, 1);
      again.count();
      expect((again.place, again.today), (1, 1));
      await again.settled();

      final (list, days) = (await memory.lataif.all(), await memory.lataifDays.all());
      expect(
        [for (final e in lataifOn('2026-12-30', list, days)) (e.latifa.name, e.count)],
        [('Qalbi', 1), ('Kulli', 2)],
      );
      expect([for (final e in lataifOn('2026-12-31', list, days)) (e.latifa.name, e.count)], [('Kulli', 1)]);
      expect(lataifOn('2026-12-29', list, days), isEmpty);
    });

    test('a backup carries colours, numbers and counts, but not the permission', () async {
      final choices = LataifChoices(memory.preferences);
      await choices.setOn(true);
      await choices.setTrembles(false);
      final colour = calmColours.first.color.toARGB32();
      await memory.lataif.put(Latifa(uid: TheSeven.ruh, name: 'Ruh', colour: colour, target: 7, position: 2));
      final c = await counter();
      c
        ..count()
        ..count();
      await c.settled();
      final file = await Backup(memory).write();
      expect(utf8.decode(gzip.decode(file)), isNot(contains('lataif_on')));

      final fresh = await emptyMemory(now: () => clock);
      addTearDown(fresh.close);
      final there = await counter(fresh);
      there.count();
      await there.settled();
      for (var i = 0; i < 2; i++) {
        await Backup(fresh).bringBack(await Backup(fresh).read(file));
      }
      final brought = LataifChoices(fresh.preferences);
      expect((brought.on, brought.trembles), (false, false));
      final ruh = (await fresh.lataif.all())[1];
      expect((ruh.uid, ruh.colour, ruh.target), (TheSeven.ruh, colour, 7));
      expect((await counter(fresh)).today, 3, reason: 'both phones, each once');
      // This phone was asked already, and its own file does not make it forget.
      await Backup(memory).bringBack(await Backup(memory).read(file));
      expect(choices.on, isTrue);
    });

    test('a file that claims the permission is not believed', () async {
      final whole = jsonDecode(utf8.decode(gzip.decode(await Backup(memory).write()))) as Map<String, dynamic>;
      await LataifChoices(memory.preferences).setOn(true);
      final claim = (await memory.db.query('preferences')).single;
      await LataifChoices(memory.preferences).setOn(false);
      (whole['tables'] as Map<String, dynamic>)['preferences'] = [claim];
      final backup = Backup(memory);
      final file = await backup.read(Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(whole)))));
      expect(await backup.bringBack(file), 0);
      expect(LataifChoices(memory.preferences).on, isFalse);
    });
  });

  test('every calm colour is seen on the night, and none is there twice', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
    }

    final night = Color.alphaBlend(auroraGlass.cardTop, auroraGlass.backdropTop);
    for (final (name, colour) in [('None', auroraGlass.crystalLight), for (final c in calmColours) (c.name, c.color)]) {
      expect(contrast(colour, night), greaterThan(4.5), reason: name);
      expect(contrast(colour, auroraGlass.backdropBottom), greaterThan(4.5), reason: name);
    }
    expect({for (final c in calmColours) c.color}, hasLength(calmColours.length));
    expect({for (final c in calmColours) c.name}, hasLength(calmColours.length));
  });

  test('Qalbi is on our right and Ruh opposite, and a tap finds the nearest light', () {
    const middle = 180;
    final (qalbi, ruh) = (TheSeven.places[TheSeven.qalbi]!, TheSeven.places[TheSeven.ruh]!);
    expect(qalbi.dx, greaterThan(middle));
    expect((qalbi.dx - middle, qalbi.dy), (middle - ruh.dx, ruh.dy));
    expect(TheSeven.places.keys, isNot(contains(TheSeven.kulli)));
    for (final size in const [200.0, 320.0, 440.0]) {
      for (final MapEntry(key: uid, value: place) in TheSeven.places.entries) {
        expect(LataifPainter.lightAt(LataifPainter.onScreen(place, size), size), uid);
      }
      expect(LataifPainter.lightAt(Offset(size / 2, size * 0.95), size), isNull);
      expect(LataifPainter.lightAt(Offset(size * 0.045, size * 0.5), size), TheSeven.kulli);
    }
  });

  group('page', () {
    final trembled = <String>[];
    setUpAll(loadFont);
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

    void sized(WidgetTester tester, Size size, {double text = 1}) {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    Future<void> tapRow(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.text('Lataif').hitTestable(),
        80,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      await tester.tap(find.text('Lataif').hitTestable());
      await settle(tester);
    }

    /// Opens Settings and taps the row; with [accepted] the warning was accepted before.
    Future<CastleMemory> openRow(
      WidgetTester tester, {
      bool accepted = true,
      Future<void> Function(CastleMemory)? before,
    }) async {
      final memory = (await tester.runAsync(emptyMemory))!;
      await tester.runAsync(() async {
        if (accepted) await LataifChoices(memory.preferences).setOn(true);
        if (before != null) await before(memory);
      });
      await openApp(tester, memory: memory);
      await tester.tap(find.text('Settings').hitTestable());
      await settle(tester);
      await tapRow(tester);
      return memory;
    }

    LataifPainter painter(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.descendant(of: find.byType(LataifFigure), matching: find.byType(CustomPaint)))
        .map((p) => p.painter)
        .whereType<LataifPainter>()
        .single;

    Offset light(WidgetTester tester, String uid) {
      final figure = tester.getRect(find.byType(LataifFigure));
      return figure.topLeft + LataifPainter.onScreen(TheSeven.places[uid]!, figure.width);
    }

    testWidgets('its own number is added in one tap, any other number is typed, and Undo takes it back', (
      tester,
    ) async {
      sized(tester, const Size(412, 915));
      final memory = await openRow(
        tester,
        before: (memory) async {
          final qalbi = (await memory.lataif.all()).first;
          await memory.lataif.put(Latifa(uid: qalbi.uid, name: qalbi.name, target: 1000, position: 1));
        },
      );
      await tester.tapAt(const Offset(30, 560));
      await settle(tester);
      expect(find.text('Write warid'), findsNothing, reason: 'the number is not reached');
      await tester.tap(find.text('Add 1,000'));
      await settle(tester);
      expect(find.text('Today 1,001'), findsOneWidget);
      expect(find.text('1,000 / 1,000', findRichText: true), findsOneWidget);
      final add = tester.getSize(find.ancestor(of: find.text('Add 1,000'), matching: find.byType(GlassChip)));
      expect(add.width, lessThan(160), reason: 'as wide as its words');
      expect(find.text('Write warid'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.text('Today 1'), findsOneWidget);
      expect(find.text('Write warid'), findsNothing);

      await tester.tap(find.text('Add other'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '999');
      await settle(tester);
      await tester.tap(find.text('Add 999'));
      await settle(tester);
      expect(find.text('Today 1,000'), findsOneWidget);
      expect(find.text('Write warid'), findsOneWidget, reason: 'exactly the number');
      final row = (await tester.runAsync(memory.lataifDays.all))!.single;
      expect((row.count, row.rounds, row.place), (1000, 1, 1000));
    });

    testWidgets('a warid is written after counting, opens again the same day, and is read later', (tester) async {
      sized(tester, const Size(412, 915));
      final memory = await openRow(tester);
      expect(find.text('Write warid'), findsNothing);
      await tester.tap(find.text('Add many'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '500');
      await settle(tester);
      await tester.tap(find.text('Add 500'));
      await settle(tester);
      await tester.tap(find.text('Write warid'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'A quiet light.');
      await tester.tap(find.byTooltip('Done'));
      await settle(tester);
      final kept = (await tester.runAsync(memory.warid.all))!.single;
      expect((kept.latifa, kept.day, kept.words), (TheSeven.qalbi, '2026-12-30', 'A quiet light.'));

      await tester.tap(find.text('Write warid'));
      await settle(tester);
      expect(find.text('A quiet light.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'A quiet light, and tears.');
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect((await tester.runAsync(memory.warid.all))!.single.words, 'A quiet light, and tears.');

      await tester.tap(find.byTooltip('Calendar'));
      await settle(tester);
      await tester.tap(find.text('30').first);
      await settle(tester);
      await tester.tap(find.text('A quiet light, and tears.'));
      await settle(tester);
      expect(find.byTooltip('Delete warid'), findsOneWidget);
      await tester.tap(find.byTooltip('Delete warid'));
      await settle(tester);
      expect(await tester.runAsync(memory.warid.all), isEmpty);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await tester.runAsync(memory.warid.all), hasLength(1));
    });

    testWidgets('My warid lists every one, and fits a small phone with large letters', (tester) async {
      sized(tester, const Size(320, 568), text: 1.6);
      await openRow(
        tester,
        before: (memory) async {
          await memory.warid.put(Warid(latifa: TheSeven.ruh, day: '2026-12-01', words: 'Older words ' * 30));
          await memory.warid.put(Warid(latifa: TheSeven.qalbi, day: '2026-12-29', words: 'Newer words'));
        },
      );
      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      final list = find.byType(Scrollable).hitTestable().first;
      await tester.scrollUntilVisible(find.text('My warid').hitTestable(), 80, scrollable: list);
      await tester.tap(find.text('My warid').hitTestable());
      await settle(tester);
      expect(find.text('Newer words').hitTestable(), findsOneWidget);
      expect(find.textContaining('Yesterday'), findsOneWidget);
      await tester.tap(find.text('Newer words'));
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('off at first, and no way in without the tick', (tester) async {
      sized(tester, const Size(412, 915));
      final memory = await openRow(tester, accepted: false);
      final choices = LataifChoices(memory.preferences);
      for (final words in [
        'Before you enter',
        'Zikir of the lataif is learned from a teacher, not from an app.',
        'Enter only with the permission of your own Tuan Mursyid, whose sanad is true and unbroken. '
            'Follow what he gave you: its order, its number and its adab.',
        'This page only helps you count. It teaches nothing, gives no permission, and takes no teacher\'s place. '
            'Without that guidance you enter at your own risk.',
        _permission,
      ]) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
      await tester.tap(find.text('Enter'));
      await settle(tester);
      expect(find.text('Before you enter'), findsOneWidget, reason: 'the button rests');
      expect(choices.on, isFalse);

      await tester.tap(find.text(_permission));
      await settle(tester);
      await tester.tap(find.text('Go back'));
      await settle(tester);
      expect(choices.on, isFalse, reason: 'going back leaves it off, also after the tick');
      expect(find.text('Off').hitTestable(), findsOneWidget);
      expect(find.byType(LataifFigure), findsNothing);

      await tapRow(tester);
      await tester.tapAt(const Offset(200, 20));
      await settle(tester);
      expect((choices.on, find.byType(LataifFigure).evaluate().length), (false, 0), reason: 'closed beside the sheet');

      await tapRow(tester);
      await tester.tap(find.text(_permission));
      await settle(tester);
      await tester.tap(find.text('Enter'));
      await settle(tester);
      expect(choices.on, isTrue);
      expect(find.byType(LataifFigure), findsOneWidget);
      expect(find.text('For guidance only. Your mursyid\'s word comes first.'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(find.text('Off'), findsNothing);
      await tapRow(tester);
      expect(find.byType(LataifFigure), findsOneWidget, reason: 'asked only once on this phone');
    });

    testWidgets('a tap on a light chooses and does not count; a tap elsewhere counts', (tester) async {
      sized(tester, const Size(412, 915));
      final memory = await openRow(tester);
      final choices = LataifChoices(memory.preferences);
      for (final uid in TheSeven.places.keys) {
        await tester.tapAt(light(tester, uid));
        await settle(tester);
        expect((choices.chosen, painter(tester).chosen), (uid, uid));
      }
      await tester.tap(find.text('Ruh'));
      await settle(tester);
      expect(choices.chosen, TheSeven.ruh);
      expect(await tester.runAsync(memory.lataifDays.all), isEmpty);

      final figure = tester.getRect(find.byType(LataifFigure));
      for (final at in [
        figure.topLeft + Offset(figure.width / 2, figure.height * 0.85),
        Offset(30, figure.bottom + 40),
        Offset(380, figure.bottom + 40),
      ]) {
        await tester.tapAt(at);
      }
      await settle(tester);
      final day = (await tester.runAsync(memory.lataifDays.all))!.single;
      expect((day.latifa, day.count), (TheSeven.ruh, 3));
      expect(find.text('3'), findsOneWidget, reason: 'with no number only the count is shown');
      expect(find.text('Today 3'), findsOneWidget);
      expect(trembled, isEmpty);
      await tester.tap(find.byTooltip('Undo'));
      await settle(tester);
      expect(find.text('Today 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Start again'));
      await settle(tester);
      expect((find.text('0').evaluate().length, find.text('Today 2').evaluate().length), (1, 1));
    });

    testWidgets('a colour and a number are chosen, worn by the light, and taken away again', (tester) async {
      sized(tester, const Size(412, 1400));
      final memory = await openRow(tester);
      expect(painter(tester).colours.values.toSet(), {auroraGlass.crystalLight});
      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      expect(find.text('Not set'), findsNWidgets(7));
      await tester.tap(find.text('Qalbi'));
      await settle(tester);
      await tester.tap(find.byTooltip('Violet'));
      await tester.enterText(find.byType(TextField), '0');
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget, reason: 'nought is no number');
      await tester.enterText(find.byType(TextField), '2');
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      final violet = calmColours.firstWhere((c) => c.name == 'Violet').color;
      expect(painter(tester).colours[TheSeven.qalbi], violet, reason: 'the small figure');
      expect(find.text('Not set'), findsNWidgets(6));
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(painter(tester).colours[TheSeven.qalbi], violet);
      expect(painter(tester).colours[TheSeven.ruh], auroraGlass.crystalLight);

      final below = tester.getRect(find.byType(LataifFigure)).bottomLeft + const Offset(20, 60);
      await tester.tapAt(below);
      await settle(tester);
      expect(trembled, isEmpty);
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tapAt(below);
      await settle(tester);
      expect(trembled, ['once']);

      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      await tester.tap(find.text('Vibrate at my number'));
      await settle(tester);
      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tapAt(below);
      }
      await settle(tester);
      expect(trembled, ['once'], reason: 'the member switched it off');

      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      await tester.tap(find.text('Qalbi'));
      await settle(tester);
      await tester.tap(find.byTooltip('None'));
      await tester.tap(find.byTooltip('Clear the number'));
      await settle(tester);
      await tester.tap(find.text('Save'));
      await settle(tester);
      final qalbi = (await tester.runAsync(memory.lataif.all))!.first;
      expect((qalbi.name, qalbi.colour, qalbi.target), ('Qalbi', null, null));
    });

    testWidgets('Leave hides it and asks again, and what was counted stays', (tester) async {
      sized(tester, const Size(412, 1400));
      final memory = await openRow(
        tester,
        before: (memory) => memory.lataifDays.put(LatifaDay(latifa: TheSeven.sirr, day: '2026-12-30', count: 9)),
      );
      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      await tester.tap(find.text('Leave Lataif'));
      await settle(tester);
      expect(find.byType(LataifFigure), findsNothing);
      expect(find.text('Off').hitTestable(), findsOneWidget);
      expect(LataifChoices(memory.preferences).on, isFalse);
      expect((await tester.runAsync(memory.lataifDays.all))!.single.count, 9);
      await tapRow(tester);
      expect(find.text('Before you enter'), findsOneWidget);
    });

    testWidgets('a screen reader hears the count, each name and each row', (tester) async {
      final handle = tester.ensureSemantics();
      sized(tester, const Size(412, 1400));
      await openRow(
        tester,
        before: (memory) => memory.lataif.put(Latifa(uid: TheSeven.ruh, name: 'Ruh', target: 5, position: 2)),
      );
      expect(find.bySemanticsLabel(RegExp('^Count Qalbi')), findsOneWidget);
      expect(find.bySemanticsLabel('Ruh'), findsOneWidget);
      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      expect(find.bySemanticsLabel('Ruh\n5'), findsOneWidget);
      expect(find.bySemanticsLabel('Sirr\nNot set'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the warning, the page, its settings and its sheet fit a small phone with large letters', (
      tester,
    ) async {
      sized(tester, const Size(320, 568), text: 1.6);
      final memory = await openRow(
        tester,
        accepted: false,
        before: (memory) async {
          await memory.lataif.put(Latifa(uid: TheSeven.qalbi, name: 'Qalbi', target: 99999, position: 1));
          await memory.lataifDays.put(
            LatifaDay(latifa: TheSeven.qalbi, day: '2026-12-30', count: 1234567, place: 88888),
          );
        },
      );
      expect(tester.takeException(), isNull);
      for (final words in [_permission, 'Enter']) {
        await tester.ensureVisible(find.text(words));
        await settle(tester);
        await tester.tap(find.text(words));
        await settle(tester);
      }
      expect(LataifChoices(memory.preferences).on, isTrue);
      expect(find.text('88,888 / 99,999'), findsOneWidget);
      final note = find.text('For guidance only. Your mursyid\'s word comes first.');
      await tester.ensureVisible(note);
      await settle(tester);
      expect(note.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'the page');
      for (final button in find.byType(IconButton).evaluate()) {
        expect(button.size!.height, greaterThanOrEqualTo(48));
      }

      await tester.tap(find.byTooltip('Settings'));
      await settle(tester);
      final list = find.byType(Scrollable).hitTestable().first;
      await tester.scrollUntilVisible(find.text('Leave Lataif').hitTestable(), 80, scrollable: list);
      expect(tester.takeException(), isNull, reason: 'the settings');
      await tester.scrollUntilVisible(find.text('Kulli').hitTestable(), -80, scrollable: list);
      await tester.tap(find.text('Kulli').hitTestable());
      await settle(tester);
      expect(find.byTooltip('Silver'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'the sheet');
    });
  });
}
