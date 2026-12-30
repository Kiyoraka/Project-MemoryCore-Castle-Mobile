import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/castle_memory.dart';
import 'theme/castle_theme.dart';
import 'widgets/aurora_backdrop.dart';
import 'widgets/crystal.dart';
import 'widgets/glass.dart';

/// What opens the phone itself: a thumbprint, a face, or its PIN.
class PhoneGuard {
  const PhoneGuard();

  static const _phone = MethodChannel('castle/lock');

  Future<bool> phoneHasLock() async => await _phone.invokeMethod<bool>('phoneHasLock') ?? false;

  Future<bool> ask(String why) async => await _phone.invokeMethod<bool>('ask', {'why': why}) ?? false;

  /// Hides the pages among the recent apps, and the words of a reminder's notification.
  Future<void> hide(bool on) => _phone.invokeMethod('hide', {'on': on});
}

/// The lock over the whole app, off until the member switches it on.
class AppLock extends ChangeNotifier with WidgetsBindingObserver {
  AppLock(this.memory, {this.guard = const PhoneGuard()}) : _locked = memory.preferences[_choice] == 'yes';

  static const _choice = 'app_lock';

  /// A short look at another app does not close the door.
  static const awayTime = Duration(minutes: 1);

  final CastleMemory memory;
  final PhoneGuard guard;

  bool _locked;
  bool get locked => _locked;
  bool get on => memory.preferences[_choice] == 'yes';

  DateTime? _left;
  var _asking = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    guard.hide(on);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden) _left ??= memory.now();
    if (state != AppLifecycleState.resumed) return;
    final left = _left;
    _left = null;
    if (left == null || !on || _locked || _asking) return;
    final away = memory.now().difference(left);
    // A clock that was turned back does not keep the door open.
    if (away.isNegative || away >= awayTime) {
      _locked = true;
      notifyListeners();
    }
  }

  /// Asks to open. A phone whose own lock was taken away since can never answer, so it is let in.
  Future<void> open() async {
    if (_asking) return;
    _asking = true;
    try {
      if (await guard.phoneHasLock() && !await guard.ask('Open MemoryCore Castle')) return;
      _locked = false;
      _left = null;
      notifyListeners();
    } finally {
      _asking = false;
    }
  }

  /// Switches the lock on or off, each time after the same question. It gives back what stands in the way.
  Future<String?> set(bool wanted) async {
    if (!await guard.phoneHasLock()) {
      if (wanted) return 'This phone has no lock of its own yet. Set a PIN or a thumbprint in its settings first.';
    } else if (!await guard.ask(wanted ? 'Switch the app lock on' : 'Switch the app lock off')) {
      return null;
    }
    await memory.preferences.set(_choice, wanted ? 'yes' : null);
    await guard.hide(wanted);
    notifyListeners();
    return null;
  }
}

class AppLockScope extends InheritedNotifier<AppLock> {
  const AppLockScope({super.key, required AppLock lock, required super.child}) : super(notifier: lock);

  static AppLock of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppLockScope>()!.notifier!;
}

/// Stands before every page while the app is locked. What is behind keeps its place, but is not drawn or read.
class LockedDoor extends StatelessWidget {
  const LockedDoor({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final locked = AppLockScope.of(context).locked;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked,
          child: TickerMode(
            enabled: !locked,
            child: ExcludeFocus(excluding: locked, child: child),
          ),
        ),
        if (locked) const _Door(),
      ],
    );
  }
}

class _Door extends StatefulWidget {
  const _Door();

  @override
  State<_Door> createState() => _DoorState();
}

class _DoorState extends State<_Door> {
  @override
  void initState() {
    super.initState();
    // Asked once by itself; after that, by the button.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppLockScope.of(context).open();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: theme.systemBars,
      child: Material(
        color: theme.backdropBottom,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const AuroraBackdrop(),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Crystal(size: 120),
                    const SizedBox(height: 28),
                    Text('Locked', style: theme.heading),
                    const SizedBox(height: 24),
                    AccentButton(label: 'Open', onPressed: AppLockScope.of(context).open),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
