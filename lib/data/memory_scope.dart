import 'package:flutter/widgets.dart';

import 'castle_memory.dart';
import 'kept.dart';

/// Hands the phone's memory down the tree.
class MemoryScope extends InheritedWidget {
  const MemoryScope({super.key, required this.memory, required super.child});

  final CastleMemory memory;

  static CastleMemory of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MemoryScope>();
    assert(scope != null, 'No MemoryScope above this widget');
    return scope!.memory;
  }

  @override
  bool updateShouldNotify(MemoryScope oldWidget) => memory != oldWidget.memory;
}

/// Draws what a shelf holds now, and again after each change. [question] is asked anew when [about] changes.
class ShelfBuilder<T extends Kept> extends StatefulWidget {
  const ShelfBuilder({super.key, required this.shelf, required this.question, this.about, required this.builder});

  final Shelf<T> shelf;
  final Future<List<T>> Function(Shelf<T> shelf) question;
  final Object? about;

  /// [items] is null only until the first answer.
  final Widget Function(BuildContext context, List<T>? items) builder;

  @override
  State<ShelfBuilder<T>> createState() => _ShelfBuilderState<T>();
}

class _ShelfBuilderState<T extends Kept> extends State<ShelfBuilder<T>> {
  List<T>? _items;
  var _asked = 0;

  @override
  void initState() {
    super.initState();
    widget.shelf.addListener(_ask);
    _ask();
  }

  @override
  void didUpdateWidget(ShelfBuilder<T> old) {
    super.didUpdateWidget(old);
    if (old.shelf != widget.shelf) {
      old.shelf.removeListener(_ask);
      widget.shelf.addListener(_ask);
    }
    if (old.shelf != widget.shelf || old.about != widget.about) _ask();
  }

  @override
  void dispose() {
    widget.shelf.removeListener(_ask);
    super.dispose();
  }

  Future<void> _ask() async {
    final turn = ++_asked;
    final items = await widget.question(widget.shelf);
    // A slower, older answer never covers a newer one.
    if (mounted && turn == _asked) setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _items);
}
