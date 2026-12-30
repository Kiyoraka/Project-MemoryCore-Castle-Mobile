import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'map/castle_map.dart';
import 'screens/chat_screen.dart';
import 'screens/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/today_screen.dart';
import 'theme/castle_theme.dart';
import 'widgets/aurora_backdrop.dart';
import 'widgets/castle_tab_bar.dart';

/// The five screens over one backdrop. Each keeps its place while another is open.
class CastleShell extends StatefulWidget {
  const CastleShell({super.key, required this.tab, required this.makeMap});

  /// The open tab, held above so a tapped reminder can change it.
  final ValueNotifier<CastleTab> tab;
  final CastleMap Function() makeMap;

  @override
  State<CastleShell> createState() => _CastleShellState();
}

class _CastleShellState extends State<CastleShell> with RestorationMixin {
  /// Android may tear the screen down and build it again (new wallpaper colours, little memory). The tab stays.
  final _kept = RestorableInt(CastleTab.home.index);

  @override
  String get restorationId => 'shell';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_kept, 'tab');
    // The first screen is not drawn yet, so nothing is told while it is being built.
    if (initialRestore) widget.tab.value = CastleTab.values[_kept.value];
  }

  var _built = false;
  CastleTab get _tab => widget.tab.value;

  @override
  void initState() {
    super.initState();
    widget.tab.addListener(_changed);
  }

  @override
  void dispose() {
    widget.tab.removeListener(_changed);
    _kept.dispose();
    super.dispose();
  }

  void _changed() {
    if (_built) _kept.value = widget.tab.value.index;
    if (_built) setState(() {});
  }

  void _open(CastleTab tab) {
    if (tab == _tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    widget.tab.value = tab;
  }

  @override
  Widget build(BuildContext context) {
    _built = true;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: CastleTheme.of(context).systemBars,
      // Back goes to Home first, and leaves the app from there.
      child: PopScope(
        canPop: _tab == CastleTab.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _open(CastleTab.home);
        },
        child: Stack(
          children: [
            const Positioned.fill(child: AuroraBackdrop()),
            Scaffold(
              backgroundColor: const Color(0x00000000),
              body: Stack(
                children: [
                  Positioned.fill(
                    child: IndexedStack(
                      index: _tab.index,
                      sizing: StackFit.expand,
                      children: [
                        for (final tab in CastleTab.values)
                          TickerMode(
                            enabled: tab == _tab,
                            child: switch (tab) {
                              CastleTab.home => HomeScreen(onOpen: _open),
                              CastleTab.today => const TodayScreen(),
                              CastleTab.chat => ChatScreen(typing: typing),
                              CastleTab.map => MapScreen(open: tab == _tab, typing: typing, makeMap: widget.makeMap),
                              CastleTab.settings => const SettingsScreen(),
                            },
                          ),
                      ],
                    ),
                  ),
                  if (!typing) const Positioned(left: 0, right: 0, bottom: 0, child: _BarFade()),
                  if (!typing)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: CastleTabBar(current: _tab, onSelect: _open),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets the cards sink into the night before they reach the bar, so nothing shows beneath it.
class _BarFade extends StatelessWidget {
  const _BarFade();

  @override
  Widget build(BuildContext context) {
    final night = CastleTheme.of(context).backdropBottom;
    return IgnorePointer(
      child: SizedBox(
        height: CastleTabBar.clearance(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [night.withValues(alpha: 0), night.withValues(alpha: 0.75), night.withValues(alpha: 0.96)],
              stops: const [0, 0.5, 0.85],
            ),
          ),
        ),
      ),
    );
  }
}
