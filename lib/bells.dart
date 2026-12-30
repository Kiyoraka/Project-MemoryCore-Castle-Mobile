import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'data/castle_memory.dart';
import 'data/kept.dart';

/// What Android lets the reminders do.
typedef BellStatus = ({bool allowed, bool exact});

/// The phone's own bell. Android rings it with the app closed; nothing goes over the internet.
class Bells {
  const Bells();

  static const _phone = MethodChannel('castle/bells');

  Future<void> sync(List<Reminder> open, DateTime now) => _phone.invokeMethod('sync', {
    'open': [for (final r in open) r.id],
    'bells': [
      for (final r in open)
        if (r.ringsAt case final at? when at.isAfter(now))
          {'id': r.id, 'uid': r.uid, 'words': r.words, 'at': at.toIso8601String().substring(0, 16)},
    ],
  });

  /// What was answered "Done" on a notification since the last look.
  Future<List<({String uid, DateTime at})>> takeAnswers() async => [
    for (final a in await _phone.invokeListMethod<Map<Object?, Object?>>('takeAnswers') ?? const [])
      (uid: a['uid']! as String, at: DateTime.fromMillisecondsSinceEpoch(a['at']! as int)),
  ];

  /// True once when the app was opened by tapping a reminder.
  Future<bool> takeOpened() async => await _phone.invokeMethod<bool>('takeOpened') ?? false;

  Future<BellStatus> status() async {
    final s = await _phone.invokeMapMethod<String, bool>('status');
    return (allowed: s?['allowed'] ?? false, exact: s?['exact'] ?? false);
  }

  Future<bool> ask() async => await _phone.invokeMethod<bool>('ask') ?? false;

  Future<void> openSettings() => _phone.invokeMethod('openSettings');

  Future<void> openExactSettings() => _phone.invokeMethod('openExactSettings');
}

/// Keeps the bell and the memory agreeing: after each change, at the start, and each time the app comes back.
class BellKeeper extends ChangeNotifier with WidgetsBindingObserver {
  BellKeeper(this.memory, {this.bells = const Bells(), this.onOpened});

  final CastleMemory memory;
  final Bells bells;

  /// Called when a tapped reminder opened the app.
  VoidCallback? onOpened;

  BellStatus? _status;
  BellStatus? get status => _status;

  Future<void> _last = Future.value();

  void start() {
    WidgetsBinding.instance.addObserver(this);
    memory.reminders.addListener(_queueSync);
    _queue(_catchUp);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    memory.reminders.removeListener(_queueSync);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _queue(_catchUp);
  }

  Future<void> refreshStatus() async {
    _status = await bells.status();
    notifyListeners();
  }

  void _queueSync() => _queue(_sync);

  /// One at a time and in order, so an older list never lands after a newer one.
  void _queue(Future<void> Function() step) {
    _last = _last.then((_) => step()).catchError((Object e, StackTrace s) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'reminders'));
    });
  }

  Future<void> _catchUp() async {
    for (final answer in await bells.takeAnswers()) {
      final found = await memory.reminders.all(where: 'uid = ?', args: [answer.uid]);
      if (found.isNotEmpty && !found.single.done) await memory.reminders.put(found.single.ticked(answer.at));
    }
    await _sync();
    await refreshStatus();
    if (await bells.takeOpened()) onOpened?.call();
  }

  Future<void> _sync() async => bells.sync(await memory.reminders.all(where: 'done_at IS NULL'), memory.now());

  /// Waits until everything asked so far is done.
  @visibleForTesting
  Future<void> settled() => _last;
}

/// Hands the bell keeper down the tree, and redraws when Android's permission changes.
class BellScope extends InheritedNotifier<BellKeeper> {
  const BellScope({super.key, required BellKeeper keeper, required super.child}) : super(notifier: keeper);

  static BellKeeper of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<BellScope>()!.notifier!;
}
