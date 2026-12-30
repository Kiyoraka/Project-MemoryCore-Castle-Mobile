import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';
import 'aurora_backdrop.dart';

/// A page opened over the tabs: the same night, a way back, and what the page can do on the right.
class CastlePage extends StatelessWidget {
  const CastlePage({super.key, this.title, this.actions = const [], required this.body});

  /// With none, the page has no bar and no way back of its own.
  final String? title;
  final List<Widget> actions;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: theme.systemBars,
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(color: theme.backdropBottom, child: const AuroraBackdrop()),
          ),
          Scaffold(
            backgroundColor: const Color(0x00000000),
            body: SafeArea(
              child: Column(
                children: [
                  if (title case final title?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            icon: Icon(Icons.arrow_back_rounded, color: theme.text),
                            onPressed: () => Navigator.maybePop(context),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(title, style: theme.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    ),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A sheet from below in the look's own colours. It rises with the keyboard and scrolls when it is tall.
Future<R?> showCastleSheet<R>(BuildContext context, WidgetBuilder builder) {
  final theme = CastleTheme.of(context);
  return showModalBottomSheet<R>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: theme.backdropTop,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(theme.cardRadius + 4)),
      side: BorderSide(color: theme.cardEdge),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 20), child: builder(context)),
      ),
    ),
  );
}

/// Says one line at the bottom, with a way to take the last step back.
void sayLine(BuildContext context, String words, {String? action, VoidCallback? onAction}) {
  final theme = CastleTheme.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: theme.backdropTop,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.cardEdge),
        ),
        content: Text(words, style: theme.body),
        persist: false,
        action: action == null
            ? null
            : SnackBarAction(label: action, textColor: theme.accent, onPressed: onAction ?? () {}),
      ),
    );
}
