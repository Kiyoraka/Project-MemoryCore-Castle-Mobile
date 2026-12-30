import 'package:castlemobile/bells.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/main.dart';
import 'package:castlemobile/theme/aurora_glass.dart';
import 'package:castlemobile/theme/castle_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The real font, so widths are the ones the phone draws.
Future<void> loadFont() => (FontLoader('Figtree')..addFont(rootBundle.load('assets/fonts/Figtree.ttf'))).load();

/// A Wednesday.
final testNow = DateTime(2026, 12, 30, 13);

Future<CastleMemory> emptyMemory({DateTime Function()? now}) {
  sqfliteFfiInit();
  return CastleMemory.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
    single: false,
    now: now ?? () => testNow,
  );
}

/// Android's side of the bell, written down instead of rung.
class FakeBells extends Bells {
  FakeBells({this.current = (allowed: true, exact: true)});

  BellStatus current;
  var asked = 0;
  var openedByReminder = false;
  List<Reminder> open = [];
  List<String> ringing = [];
  List<({String uid, DateTime at})> answers = [];

  @override
  Future<void> sync(List<Reminder> open, DateTime now) async {
    this.open = open;
    ringing = [
      for (final r in open)
        if (r.ringsAt?.isAfter(now) ?? false) '${r.words} ${r.ringsAt!.toIso8601String().substring(0, 16)}',
    ];
  }

  @override
  Future<List<({String uid, DateTime at})>> takeAnswers() async {
    final taken = answers;
    answers = [];
    return taken;
  }

  @override
  Future<bool> takeOpened() async {
    final opened = openedByReminder;
    openedByReminder = false;
    return opened;
  }

  @override
  Future<BellStatus> status() async => current;

  @override
  Future<bool> ask() async {
    asked++;
    return current.allowed;
  }
}

Future<CastleMemory> openApp(
  WidgetTester tester, {
  CastleTheme theme = auroraGlass,
  CastleMemory? memory,
  FakeBells? bells,
}) async {
  final kept = memory ?? (await tester.runAsync(emptyMemory))!;
  addTearDown(() => tester.runAsync(kept.close));
  await tester.pumpWidget(CastleApp(memory: kept, theme: theme, bells: bells ?? FakeBells()));
  await settle(tester);
  return kept;
}

/// Lets the database answer (real time) and the screen draw it (test time).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }
}
