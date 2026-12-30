import 'dart:convert';
import 'dart:io' show File;

import 'package:castlemobile/data/castle_memory.dart';
import 'package:castlemobile/data/kept.dart';
import 'package:castlemobile/reports.dart';
import 'package:castlemobile/version.dart';
import 'package:castlemobile/widgets/castle_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late FakeService door;
  late CastleMemory memory;

  setUpAll(loadFont);
  setUp(() async {
    door = await FakeService.open();
    memory = await emptyMemory();
  });
  tearDown(() async {
    await door.close();
    if (memory.db.isOpen) await memory.close();
  });

  test('the version is the one in pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
  });

  test('only the five named things leave the phone, and the words are wiped once they have', () async {
    door.says(201, <String, Object?>{});
    await memory.companion.save(testCompanion);
    final carrier = ReportCarrier(memory, connect: door.connect);
    expect(await carrier.send(Report(answer: true, reason: 'Something else', words: 'an answer')), ReportEnd.sent);
    final sent = jsonDecode(door.bodies.single) as Map<String, dynamic>;
    expect(sent.keys, unorderedEquals(['id', 'kind', 'reason', 'words', 'appVersion']));
    expect((sent['kind'], sent['words']), ('answer', 'an answer'));
    final headers = StringBuffer();
    door.asked.single.headers.forEach((name, values) => headers.write('$name: $values\n'));
    expect('$headers${door.bodies.single}', isNot(contains('Sam')));
    final row = (await memory.db.query('reports')).single;
    expect((row['words'], row['reason']), ('', ''));
  });

  test('with no internet, or a door not open yet, it waits and goes later, once', () async {
    var online = false;
    final carrier = ReportCarrier(memory, connect: () => online ? door.connect() : noInternet());
    expect(await carrier.send(Report(answer: false, words: 'first')), ReportEnd.waits);
    online = true;
    door.says(404, <String, Object?>{});
    expect(await carrier.send(Report(answer: false, words: 'second')), ReportEnd.waits);
    door.says(204, '');
    door.bodies.clear();
    await carrier.carry();
    await carrier.carry();
    expect([for (final b in door.bodies) (jsonDecode(b) as Map)['words']], ['first', 'second']);
  });

  test('one the door will never take does not hold up the others', () async {
    door.says(400, <String, Object?>{});
    final carrier = ReportCarrier(memory, connect: door.connect);
    expect(await carrier.send(Report(answer: false, words: 'x' * 20000)), ReportEnd.refused);
    expect((jsonDecode(door.bodies.single) as Map)['words'], hasLength(Report.longest));
  });

  testWidgets('an answer is reported after its exact text is shown', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 1100);
    addTearDown(tester.view.reset);
    door.says(201, <String, Object?>{});
    await tester.runAsync(() => memory.chat.put(ChatLine(fromMember: false, words: 'A bad answer')));
    await openApp(tester, memory: memory, reportConnect: door.connect);
    await tester.tap(find.descendant(of: find.byType(CastleTabBar), matching: find.text('Chat')));
    await settle(tester);
    await tester.tap(find.byTooltip('Report'));
    await settle(tester);
    expect(find.text('This is all that is sent:'), findsNothing);
    await tester.tap(find.text('False or misleading'));
    await settle(tester);
    final start = 'False or misleading\n\nA bad answer\n\nApp version $appVersion\n\nReport number ';
    final shown = tester.widget<Text>(find.textContaining(start)).data!;
    expect(door.asked, isEmpty);
    await tester.tap(find.text('Send'));
    for (var i = 0; i < 200 && find.text('Sent. Thank you.').evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(find.text('Sent. Thank you.'), findsOneWidget);
    expect(door.asked, hasLength(1));
    expect(shown, '$start${jsonDecode(door.bodies.single)['id']}', reason: 'the number shown is the number sent');
  });
}
