import 'package:flutter/widgets.dart';

import '../data/memory_scope.dart';
import '../theme/castle_theme.dart';

/// The companion's name, as it is now.
class CompanionName extends StatelessWidget {
  const CompanionName({super.key});

  @override
  Widget build(BuildContext context) {
    final card = MemoryScope.of(context).companion;
    return ListenableBuilder(
      listenable: card,
      builder: (context, _) => Text(card.value?.name ?? '', style: CastleTheme.of(context).title),
    );
  }
}
