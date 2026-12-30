import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/data/key_vault.dart';
import 'package:castlemobile/links.dart';
import 'package:castlemobile/map/castle_map.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

Future<void> _openTab(WidgetTester tester, CastleTab tab) async {
  await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text(tab.label)));
  // A turning wheel never settles, so the map is waited for by hand.
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 300));
  }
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

  group('keys', () {
    late CastleMemory memory;
    setUp(() async => memory = await emptyMemory());
    tearDown(() => memory.close());

    test('only the locked box and the last four characters are in the database', () async {
      await memory.keys.save(KeyName.google, '  my-very-secret-key-WXYZ\n');
      final row = (await memory.db.query('locked_keys')).single;
      expect(row.values.join(' '), isNot(contains('secret')));
      expect(memory.keys.tail(KeyName.google), 'WXYZ');
      expect(await memory.keys.read(KeyName.google), 'my-very-secret-key-WXYZ');
      expect(await memory.keys.read(KeyName.openai), isNull);
    });

    test("one key's box does not open as another", () async {
      await memory.keys.save(KeyName.google, 'my-very-secret-key');
      await memory.db.update('locked_keys', {'name': 'openai'});
      await memory.keys.load();
      expect(memory.keys.has(KeyName.openai), isTrue);
      expect(await memory.keys.read(KeyName.openai), isNull);
    });

    test('a removed key is gone, and a short one shows none of itself', () async {
      await memory.keys.save(KeyName.elevenlabs, 'short');
      expect(memory.keys.tail(KeyName.elevenlabs), '');
      await memory.keys.remove(KeyName.elevenlabs);
      expect(memory.keys.has(KeyName.elevenlabs), isFalse);
      expect(await memory.db.query('locked_keys'), isEmpty);
    });

    test("Google's position is forgotten after its days, a pin of one's own never", () async {
      var clock = testNow;
      final mine = await emptyMemory(now: () => clock);
      addTearDown(mine.close);
      await mine.places.put(Place(name: 'Cafe', googleId: 'g', latitude: 1, longitude: 2, locatedAt: clock));
      await mine.places.put(Place(name: 'My tree', latitude: 3, longitude: 4));
      clock = clock.add(const Duration(days: 28));
      await mine.forgetOldPositions();
      expect((await mine.places.all()).first.latitude, 1);
      clock = clock.add(const Duration(days: 2));
      await mine.forgetOldPositions();
      final [cafe, tree] = await mine.places.all();
      expect((cafe.name, cafe.googleId, cafe.latitude), ('Cafe', 'g', null));
      expect(tree.latitude, 3);
      await mine.located(cafe.uid, 5, 6);
      expect((await mine.places.all()).first.latitude, 5);
    });
  });

  test('a place opens in Google Maps by position, and by its id', () {
    expect(
      '${googleMapsLink(name: 'Cafe & tea', googleId: 'g1')}',
      'https://www.google.com/maps/search/?api=1&query=Cafe+%26+tea&query_place_id=g1',
    );
    expect(
      '${googleMapsLink(name: 'x', latitude: 1.5, longitude: -2)}',
      'https://www.google.com/maps/search/?api=1&query=1.5%2C-2.0',
    );
  });

  testWidgets('no map is made without a key, nor before its tab is opened', (tester) async {
    final maps = <FakeMap>[];
    FakeMap make() {
      maps.add(FakeMap());
      return maps.last;
    }

    final memory = await openApp(tester, makeMap: make);
    await _openTab(tester, CastleTab.map);
    expect(find.text('Add your Google key').hitTestable(), findsOneWidget);
    expect(maps, isEmpty);

    await _openTab(tester, CastleTab.home);
    await tester.runAsync(() => memory.keys.save(KeyName.google, 'a-google-key-1234'));
    await settle(tester);
    // It was seen before, so the key brings the map at once.
    expect(maps.single.key, 'a-google-key-1234');
  });

  testWidgets('a place is found, named by the member and kept without the words of Google', (tester) async {
    final map = FakeMap()..finds = [(id: 'g1', name: 'Kopi House', address: '1 Main Road', lat: 3.1, lng: 101.6)];
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() => memory.keys.save(KeyName.google, 'a-google-key-1234'));
    await openApp(tester, memory: memory, makeMap: () => map);
    await _openTab(tester, CastleTab.map);
    map.onNews(const MapReady());
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'kopi');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(map.pins.single.found, isTrue);
    await tester.tap(find.text('Kopi House'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Our coffee');
    await tester.pump();
    await tester.tap(find.text('Save place'));
    await settle(tester);

    final row = (await tester.runAsync(() => memory.db.query('places')))!.single;
    expect((row['name'], row['google_id']), ('Our coffee', 'g1'));
    expect(row.values.join(' '), isNot(contains('Kopi House')));
    expect(row.values.join(' '), isNot(contains('Main Road')));
    expect(find.text('Saved places'), findsOneWidget);
    expect(find.text('Our coffee'), findsOneWidget);
    expect(map.pins.single.found, isFalse);
  });

  testWidgets('a place whose position was forgotten is asked for again', (tester) async {
    final map = FakeMap();
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() async {
      await memory.keys.save(KeyName.google, 'a-google-key-1234');
      await memory.places.put(Place(name: 'Cafe', googleId: 'g1'));
    });
    await openApp(tester, memory: memory, makeMap: () => map);
    await _openTab(tester, CastleTab.map);
    expect(find.text('Cafe'), findsOneWidget, reason: 'the list does not wait for the map');
    expect(map.located, isEmpty);
    map.onNews(const MapReady());
    await settle(tester);
    expect(map.located, ['g1']);
    map.onNews(MapLocated((await tester.runAsync(memory.places.all))!.single.uid, 7, 8));
    await settle(tester);
    expect(map.pins.single.lat, 7);
    expect(map.located, ['g1']);
  });

  testWidgets('what is wrong with the key is said plainly, and can be tried again', (tester) async {
    final maps = <FakeMap>[];
    final memory = (await tester.runAsync(emptyMemory))!;
    await tester.runAsync(() => memory.keys.save(KeyName.google, 'a-google-key-1234'));
    await openApp(
      tester,
      memory: memory,
      makeMap: () {
        maps.add(FakeMap());
        return maps.last;
      },
    );
    await _openTab(tester, CastleTab.map);
    maps.last
      ..onNews(const MapRefused('BillingNotEnabledMapError'))
      ..onNews(const MapRefused(''));
    await settle(tester);
    expect(find.text('Google asks for billing to be switched on for this key.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect((maps.length, maps.first.gone), (2, true));
    maps.last.onNews(const MapOffline());
    await settle(tester);
    expect(find.textContaining('needs the internet'), findsOneWidget);
  });

  testWidgets('a key is added in Settings and only its end is shown', (tester) async {
    final memory = await openApp(tester);
    await _openTab(tester, CastleTab.settings);
    await tester.tap(find.text('Map key'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'a-google-key-1234');
    await tester.pump();
    await tester.tap(find.text('Keep it'));
    await settle(tester);
    expect(find.text('...1234'), findsOneWidget);
    expect(await tester.runAsync(() => memory.keys.read(KeyName.google)), 'a-google-key-1234');
  });
}
