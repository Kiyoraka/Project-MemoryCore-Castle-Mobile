import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/castle_memory.dart';
import '../data/memory_scope.dart';

/// For a page that is written in: its words are kept when it is left, and when the app goes to the background, so
/// there is no Save to forget.
mixin KeepsOnLeave<W extends StatefulWidget> on State<W> {
  late CastleMemory memory;
  late final AppLifecycleListener _life;
  var _keeping = true;

  /// Writes the words down if they changed.
  Future<void> keep();

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: _keepNow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    memory = MemoryScope.of(context);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  void _keepNow() {
    if (_keeping) unawaited(keep());
  }

  void leaveWithoutKeeping() {
    _keeping = false;
    Navigator.pop(context);
  }

  Widget keepingScope(Widget child) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _keepNow();
    },
    child: child,
  );
}
