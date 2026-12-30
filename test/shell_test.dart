import 'package:castlemobile/theme/aurora_glass.dart';
import 'package:castlemobile/theme/castle_theme.dart';
import 'package:castlemobile/version.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:castlemobile/widgets/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// A look that is nothing like Aurora Glass, to prove a theme is one object. It is not shipped.
const _paper = CastleTheme(
  name: 'Paper',
  brightness: Brightness.light,
  fontFamily: 'Figtree',
  backdropTop: Color(0xFFFFFFFF),
  backdropBottom: Color(0xFFF2EEE4),
  glows: [],
  star: Color(0x00000000),
  cardTop: Color(0xFFFFFCF5),
  cardBottom: Color(0xFFFFFCF5),
  cardEdge: Color(0xFFD8CFBB),
  cardRadius: 6,
  divider: Color(0xFFD8CFBB),
  barFill: Color(0xFFFFFCF5),
  barEdge: Color(0xFFD8CFBB),
  barBlur: 0,
  accent: Color(0xFFB03A2E),
  accentStart: Color(0xFFB03A2E),
  accentEnd: Color(0xFF7B241C),
  onAccent: Color(0xFFFFFFFF),
  text: Color(0xFF221C10),
  textSoft: Color(0xFF5B5342),
  textFaint: Color(0xFF8B8270),
  crystalLight: Color(0xFFFFF1EC),
  crystalDeep: Color(0xFFB03A2E),
  crystalEdge: Color(0xFF7B241C),
  crystalGlow: Color(0x33B03A2E),
  marks: [Color(0xFF102030)],
);

Finder _tab(CastleTab tab) => find.descendant(of: find.byType(CastleTabBar), matching: find.text(tab.label));

void _phone(WidgetTester tester, Size size, {double text = 1}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUpAll(loadFont);

  testWidgets('five tabs in order, Chat in the middle, Settings last', (tester) async {
    await openApp(tester);
    final x = [for (final tab in CastleTab.values) tester.getCenter(_tab(tab)).dx];
    expect([for (final tab in CastleTab.values) tab.label], ['Home', 'Today', 'Chat', 'Map', 'Settings']);
    expect(x, orderedEquals([...x]..sort()));
    expect(x[2], closeTo(tester.getSize(find.byType(MaterialApp)).width / 2, 1));
  });

  testWidgets('each tab opens its own screen, and back goes Home', (tester) async {
    await openApp(tester);
    expect(find.text('Welcome home.'), findsOneWidget);
    for (final (tab, words) in [
      (CastleTab.today, 'Reminders'),
      (CastleTab.chat, 'Your talks are kept here, on this phone.'),
      (CastleTab.map, 'Add your Google key'),
      (CastleTab.settings, 'Her brain'),
    ]) {
      await tester.tap(_tab(tab));
      await tester.pumpAndSettle();
      expect(find.text(words).hitTestable(), findsOneWidget, reason: tab.label);
      expect(find.text('Welcome home.').hitTestable(), findsNothing, reason: tab.label);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Welcome home.').hitTestable(), findsOneWidget);
  });

  testWidgets('a screen reader hears each row and button on its own', (tester) async {
    // Tall enough for the whole of Settings.
    tester.view.physicalSize = const Size(412, 1600) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    final handle = tester.ensureSemantics();
    await openApp(tester);
    expect(find.bySemanticsLabel('Write a page'), findsOneWidget);
    await tester.tap(_tab(CastleTab.settings));
    await settle(tester);
    for (final label in [
      'Companion\nNova',
      'Her brain\nNo key',
      'Backup',
      'Zikir',
      'Qadha',
      'Lataif\nOff',
      'User manual',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    expect(find.text('MemoryCore Castle, version $appVersion').hitTestable(), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the open tab is still open after Android builds the screen again', (tester) async {
    await openApp(tester);
    await tester.tap(_tab(CastleTab.settings));
    await settle(tester);
    await tester.restartAndRestore();
    await settle(tester);
    expect(find.text('Her brain').hitTestable(), findsOneWidget);
  });

  testWidgets('the raised part of the Chat crystal can be tapped', (tester) async {
    await openApp(tester);
    final bar = tester.getRect(find.byType(CastleTabBar));
    await tester.tapAt(Offset(bar.center.dx, bar.top + 8));
    await tester.pumpAndSettle();
    expect(find.text('Your talks are kept here, on this phone.').hitTestable(), findsOneWidget);
  });

  for (final (size, text) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 640), 2.0),
    (const Size(412, 915), 1.3),
    (const Size(800, 360), 1.0),
  ]) {
    testWidgets('nothing is cut off at ${size.width}x${size.height}, text x$text', (tester) async {
      _phone(tester, size, text: text);
      await openApp(tester);
      for (final tab in CastleTab.values) {
        await tester.tap(_tab(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab.label);
      }
    });
  }

  testWidgets('another theme changes every screen without touching one', (tester) async {
    await openApp(tester, theme: _paper);
    for (final tab in CastleTab.values) {
      await tester.tap(_tab(tab));
      await tester.pumpAndSettle();
      final label = tester.widget<Text>(_tab(tab));
      expect(label.style!.color, _paper.accent, reason: tab.label);
      final card = find.descendant(of: find.byType(GlassCard).hitTestable().first, matching: find.byType(DecoratedBox));
      final box = tester.widget<DecoratedBox>(card.first).decoration as BoxDecoration;
      expect(box.borderRadius, BorderRadius.circular(_paper.cardRadius), reason: tab.label);
    }
  });

  test('words can be read on Aurora Glass', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
    }

    // The brightest place a word can land: the strongest light, with a card over it.
    for (final glow in auroraGlass.glows) {
      final lit = Color.alphaBlend(auroraGlass.cardTop, Color.alphaBlend(glow.color, auroraGlass.backdropTop));
      expect(contrast(auroraGlass.text, lit), greaterThan(4.5), reason: '$glow');
      expect(contrast(auroraGlass.textSoft, lit), greaterThan(4.5), reason: '$glow');
    }
    for (final end in [auroraGlass.accentStart, auroraGlass.accentEnd]) {
      expect(contrast(auroraGlass.onAccent, end), greaterThan(4.5));
    }
  });
}
