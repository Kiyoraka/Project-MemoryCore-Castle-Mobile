import 'package:flutter/widgets.dart';

import '../data/castle_memory.dart';
import 'brain.dart';

/// Which brain and which model the member chose. Kept among the small choices; the key is in the vault.
class ChosenBrain {
  const ChosenBrain(this.memory);

  static const _maker = 'brain_maker';
  static const _model = 'brain_model';
  static const _modelName = 'brain_model_name';
  static const _effort = 'brain_model_effort';

  final CastleMemory memory;

  /// None until there is a key for it.
  BrainMaker? get maker {
    final chosen = BrainMaker.values.asNameMap()[memory.preferences[_maker]];
    return chosen != null && memory.keys.has(chosen.key) ? chosen : null;
  }

  BrainModel? get model => switch (memory.preferences[_model]) {
    null => null,
    final id => BrainModel(
      id: id,
      name: memory.preferences[_modelName] ?? id,
      effort: memory.preferences[_effort] == 'yes',
    ),
  };

  Future<void> choose(BrainMaker maker, BrainModel model) async {
    await memory.preferences.set(_maker, maker.name);
    await memory.preferences.set(_model, model.id);
    await memory.preferences.set(_modelName, model.name);
    await memory.preferences.set(_effort, model.effort ? 'yes' : null);
  }
}

/// Hands the way to a brain down the tree, so a test can bring its own.
class BrainScope extends InheritedWidget {
  const BrainScope({super.key, required this.brainOf, required super.child});

  final Brain Function(BrainMaker maker) brainOf;

  static Brain Function(BrainMaker maker) of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BrainScope>()!.brainOf;

  @override
  bool updateShouldNotify(BrainScope old) => brainOf != old.brainOf;
}
