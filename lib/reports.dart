import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'data/castle_memory.dart';
import 'data/kept.dart';
import 'version.dart';

/// Why an answer is reported. Google asks that this can be done inside the app.
const reportReasons = ['Harmful or dangerous', 'Sexual', 'Hateful or cruel', 'False or misleading', 'Something else'];

/// One report, exactly as it leaves the phone. What is not here is not sent: no name, no diary, no key, no device.
class Report {
  Report({String? uid, required this.answer, this.reason = '', required String words})
    : uid = uid ?? newUid(),
      words = words.length > longest ? words.substring(0, longest) : words;

  Report.fromRow(Cells row)
    : uid = row['uid']! as String,
      answer = row['kind'] == 'answer',
      reason = row['reason']! as String,
      words = row['words']! as String;

  static const longest = 8000;

  final String uid;

  /// About an answer of the companion's; otherwise about the app.
  final bool answer;
  final String reason;
  final String words;

  String get kind => answer ? 'answer' : 'problem';

  Map<String, String> toJson() => {'id': uid, 'kind': kind, 'reason': reason, 'words': words, 'appVersion': appVersion};
}

/// What became of a report. A [refused] one is of a kind the door will never take, so it is not tried again.
enum ReportEnd { sent, waits, refused }

/// Carries the reports to the one who makes the app. With no internet they wait on the phone and go later.
class ReportCarrier with WidgetsBindingObserver {
  ReportCarrier(this.memory, {HttpClient Function()? connect})
    : _connect = connect ?? (() => HttpClient()..connectionTimeout = const Duration(seconds: 15));

  static final address = Uri.https('www.afifmaahi-portfolio.com', '/api/open/castle-mobile/reports');
  static const _wait = Duration(seconds: 25);

  final CastleMemory memory;
  final HttpClient Function() _connect;
  Future<void> _last = Future.value();
  final _refused = <String>{};

  void start() {
    WidgetsBinding.instance.addObserver(this);
    unawaited(carry());
  }

  void dispose() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(carry());
  }

  /// Keeps the report and tries at once.
  Future<ReportEnd> send(Report report) async {
    await memory.db.insert('reports', {
      'uid': report.uid,
      'kind': report.kind,
      'reason': report.reason,
      'words': report.words,
      'made_at': memory.now().millisecondsSinceEpoch,
    });
    await carry();
    final row = await memory.db.query('reports', columns: ['gone_at'], where: 'uid = ?', whereArgs: [report.uid]);
    if (row.single['gone_at'] == null) return ReportEnd.waits;
    return _refused.remove(report.uid) ? ReportEnd.refused : ReportEnd.sent;
  }

  /// Sends what waits, oldest first and one at a time. It stops at the first that cannot go now.
  Future<void> carry() => _last = _last.then((_) => _carry());

  Future<void> _carry() async {
    if (!memory.db.isOpen) return;
    for (final row in await memory.db.query('reports', where: 'gone_at IS NULL', orderBy: 'id')) {
      final report = Report.fromRow(row);
      final end = await _post(report);
      if (end == ReportEnd.waits) return;
      if (end == ReportEnd.refused) _refused.add(report.uid);
      await memory.db.update(
        'reports',
        {'words': '', 'reason': '', 'gone_at': memory.now().millisecondsSinceEpoch},
        where: 'uid = ?',
        whereArgs: [row['uid']],
      );
    }
  }

  Future<ReportEnd> _post(Report report) async {
    final client = _connect();
    try {
      final status = await () async {
        final request = await client.postUrl(address);
        request.headers
          ..contentType = ContentType.json
          ..set(HttpHeaders.userAgentHeader, 'castle-mobile');
        request.add(utf8.encode(jsonEncode(report.toJson())));
        final response = await request.close();
        await response.drain<void>();
        return response.statusCode;
      }().timeout(_wait);
      return switch (status) {
        // 409: it had arrived before.
        >= 200 && < 300 || 409 => ReportEnd.sent,
        400 || 413 || 422 => ReportEnd.refused,
        _ => ReportEnd.waits,
      };
    } on Exception {
      return ReportEnd.waits;
    } finally {
      client.close(force: true);
    }
  }
}

/// Hands the carrier down the tree.
class ReportScope extends InheritedWidget {
  const ReportScope({super.key, required this.carrier, required super.child});

  final ReportCarrier carrier;

  static ReportCarrier of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ReportScope>()!.carrier;

  @override
  bool updateShouldNotify(ReportScope old) => carrier != old.carrier;
}
