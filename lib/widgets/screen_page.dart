import 'package:flutter/widgets.dart';

import '../theme/castle_theme.dart';
import 'castle_tab_bar.dart';

/// The shape Home, Today and Settings share: a large heading and cards that scroll under the bar.
class ScreenPage extends StatelessWidget {
  const ScreenPage({super.key, this.overline, required this.heading, required this.children});

  final String? overline;
  final String heading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(20, MediaQuery.viewPaddingOf(context).top + 24, 20, CastleTabBar.clearance(context)),
      children: [
        if (overline != null) Text(overline!, style: theme.bodySoft),
        Semantics(header: true, child: Text(heading, style: theme.heading)),
        const SizedBox(height: 20),
        for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 16), child],
      ],
    );
  }
}
