import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';
import 'crystal.dart';

enum CastleTab {
  home('Home', Icons.home_outlined, Icons.home_rounded),
  today('Today', Icons.calendar_today_outlined, Icons.calendar_today_rounded),
  chat('Chat', null, null),
  map('Map', Icons.place_outlined, Icons.place_rounded),
  settings('Settings', Icons.settings_outlined, Icons.settings_rounded);

  const CastleTab(this.label, this.icon, this.selectedIcon);

  final String label;

  /// Chat has none: it wears the crystal.
  final IconData? icon;
  final IconData? selectedIcon;
}

/// The floating glass bar: five tabs, the companion's crystal raised in the middle.
class CastleTabBar extends StatelessWidget {
  const CastleTabBar({super.key, required this.current, required this.onSelect});

  final CastleTab current;
  final ValueChanged<CastleTab> onSelect;

  static const barHeight = 68.0;
  static const _raise = 22.0;
  static const _margin = 12.0;
  static const _crystalButton = 60.0;

  /// The room a scrolling screen leaves at its end so nothing hides under the bar.
  static double clearance(BuildContext context) =>
      barHeight + _raise + _margin * 2 + MediaQuery.viewPaddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final shape = BorderRadius.circular(barHeight / 2);
    return Padding(
      padding: EdgeInsets.fromLTRB(_margin, 0, _margin, _margin + MediaQuery.viewPaddingOf(context).bottom),
      // The labels keep one size so five of them always fit; a screen reader still names each tab.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: SizedBox(
          height: barHeight + _raise,
          child: Stack(
            children: [
              Positioned.fill(
                top: _raise,
                child: ClipRRect(
                  borderRadius: shape,
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: theme.barBlur, sigmaY: theme.barBlur),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.barFill,
                        borderRadius: shape,
                        border: Border.all(color: theme.barEdge),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final tab in CastleTab.values)
                      Expanded(
                        child: _TabButton(tab: tab, selected: tab == current, onTap: () => onSelect(tab)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.selected, required this.onTap});

  final CastleTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final color = selected ? theme.accent : theme.textSoft;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (tab.icon == null)
              _CrystalButton(selected: selected)
            else
              Icon(selected ? tab.selectedIcon : tab.icon, size: 24, color: color),
            SizedBox(height: tab.icon == null ? 2 : 5),
            Text(tab.label, style: theme.tab.copyWith(color: color), maxLines: 1, softWrap: false),
            const SizedBox(height: 11),
          ],
        ),
      ),
    );
  }
}

class _CrystalButton extends StatelessWidget {
  const _CrystalButton({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Container(
      width: CastleTabBar._crystalButton,
      height: CastleTabBar._crystalButton,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [theme.accentStart, theme.accentEnd],
        ),
        border: Border.all(color: selected ? theme.crystalEdge : theme.barEdge, width: selected ? 2 : 1),
        boxShadow: [BoxShadow(color: theme.crystalGlow, blurRadius: selected ? 22 : 12)],
      ),
      child: const Crystal(size: 36, glow: false),
    );
  }
}
