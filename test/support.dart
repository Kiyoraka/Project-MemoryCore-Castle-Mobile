import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:castlemobile/app_lock.dart';
import 'package:castlemobile/bells.dart';
import 'package:castlemobile/brain/brain.dart';
import 'package:castlemobile/brain/chosen_brain.dart';
import 'package:castlemobile/brain/consent.dart';
import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/data/key_vault.dart';
import 'package:castlemobile/main.dart';
import 'package:castlemobile/map/castle_map.dart';
import 'package:castlemobile/theme/aurora_glass.dart';
import 'package:castlemobile/theme/castle_theme.dart';
import 'package:castlemobile/voice/her_voice.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The real font, so widths are the ones the phone draws.
Future<void> loadFont() => (FontLoader('Figtree')..addFont(rootBundle.load('assets/fonts/Figtree.ttf'))).load();

const testCompanion = Companion(name: 'Nova', memberName: 'Sam', character: 'Calm and kind.');

/// A Wednesday.
final testNow = DateTime(2026, 12, 30, 13);

Future<CastleMemory> emptyMemory({DateTime Function()? now, PhoneLock? lock}) {
  sqfliteFfiInit();
  return CastleMemory.open(
    factory: databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
    single: false,
    now: now ?? () => testNow,
    lock: lock ?? FakeLock(),
  );
}

/// Stands in for Android's Keystore: the box opens only by the lock and the name that made it.
class FakeLock extends PhoneLock {
  static var _made = 0;
  final _boxes = <String, (String, String)>{};

  @override
  Future<String> lock(String name, String words) async {
    final box = 'box-${++_made}';
    _boxes[box] = (name, words);
    return box;
  }

  @override
  Future<String?> open(String name, String locked) async => switch (_boxes[locked]) {
    (final by, final words) when by == name => words,
    _ => null,
  };
}

/// A map that writes down what it was asked, and says what the test tells it to.
class FakeMap extends CastleMap {
  String? key;
  List<MapPin> pins = [];
  List<String> located = [];
  List<FoundPlace> finds = [];
  String? searchProblem;
  var gone = false;

  @override
  Future<void> start(String key, MapView view, String language) async => this.key = key;

  @override
  Future<List<FoundPlace>> search(String words) async {
    if (searchProblem case final problem?) throw MapSearchProblem(problem);
    return finds;
  }

  @override
  Future<void> locate(String uid, String googleId) async => located.add(googleId);

  @override
  Future<void> showPins(List<MapPin> pins) async => this.pins = pins;

  @override
  Future<void> goTo(double lat, double lng) async {}

  @override
  Widget build(BuildContext context) => const SizedBox.expand();

  @override
  void dispose() => gone = true;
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

/// [agreed]: the member said yes before to what goes to the chosen brain, or to Anthropic when none is chosen yet.
Future<CastleMemory> openApp(
  WidgetTester tester, {
  CastleTheme theme = auroraGlass,
  CastleMemory? memory,
  FakeBells? bells,
  CastleMap Function()? makeMap,
  Brain Function(BrainMaker maker)? brainOf,
  HttpClient Function()? reportConnect,
  HerVoice Function(CastleMemory memory)? voiceOf,
  FakeGuard? guard,
  bool opened = true,
  bool agreed = true,
}) async {
  final kept = memory ?? (await tester.runAsync(emptyMemory))!;
  addTearDown(() => tester.runAsync(kept.close));
  if (opened) await tester.runAsync(() => kept.companion.save(testCompanion));
  if (agreed) {
    await tester.runAsync(() => Consent(kept.preferences).give(ChosenBrain(kept).maker ?? BrainMaker.anthropic));
  }
  await tester.pumpWidget(
    CastleApp(
      memory: kept,
      theme: theme,
      bells: bells ?? FakeBells(),
      makeMap: makeMap ?? FakeMap.new,
      brainOf: brainOf ?? Brain.of,
      reportConnect: reportConnect ?? noInternet,
      voiceOf: voiceOf ?? (memory) => HerVoice(memory, player: FakePlayer()),
      guard: guard ?? FakeGuard(),
    ),
  );
  await settle(tester);
  return kept;
}

HttpClient noInternet() =>
    HttpOverrides.runWithHttpOverrides(HttpClient.new, _RealHttp())
      ..connectionFactory = (_, _, _) => throw const SocketException('none');

/// Lets the database answer (real time) and the screen draw it (test time).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
  }
}

/// Widget tests replace HttpClient with one that refuses everything; this is the true one again.
class _RealHttp extends HttpOverrides {}

/// The phone's own lock: it opens or refuses as the test says.
class FakeGuard extends PhoneGuard {
  FakeGuard({this.has = true, this.opens = true});

  bool has;
  bool opens;
  var asked = 0;
  bool? hidden;

  @override
  Future<bool> phoneHasLock() async => has;

  @override
  Future<bool> ask(String why) async {
    asked++;
    return opens;
  }

  @override
  Future<void> hide(bool on) async => hidden = on;
}

/// A player that writes down what it was given. A line ends when the test says so, or at once.
class FakePlayer extends PhonePlayer {
  FakePlayer({this.holds = false});

  final bool holds;
  final played = <String>[];
  Completer<bool>? _now;
  late final _folder = Directory.systemTemp.createTempSync('castle_voice');

  @override
  Future<Directory> folder() async => _folder;

  @override
  Future<bool> play(String source) {
    played.add(source);
    if (!holds) return Future.value(true);
    return (_now = Completer<bool>()).future;
  }

  void ends() => _now?.complete(true);

  @override
  Future<void> stop() async {
    if (_now case final now? when !now.isCompleted) now.complete(false);
  }
}

/// Anthropic or OpenAI, played by a small server on this computer. [answer] decides what it says.
class FakeService {
  FakeService._(this._server);

  final HttpServer _server;
  final asked = <HttpRequest>[];
  final bodies = <String>[];
  late Future<void> Function(HttpRequest request, String body) answer;

  static Future<FakeService> open() async {
    final service = FakeService._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    service._server.listen((request) async {
      service.asked.add(request);
      final body = await utf8.decoder.bind(request).join();
      service.bodies.add(body);
      await service.answer(request, body);
    });
    return service;
  }

  void says(int status, Object? body) => answer = (request, _) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  };

  /// Every address leads here, whatever its name.
  HttpClient connect() =>
      HttpOverrides.runWithHttpOverrides(HttpClient.new, _RealHttp())
        ..connectionFactory = (_, _, _) => Socket.startConnect(InternetAddress.loopbackIPv4, _server.port);

  Brain brain(BrainMaker maker) => Brain.of(maker, connect: connect);

  Future<void> close() => _server.close(force: true);
}
