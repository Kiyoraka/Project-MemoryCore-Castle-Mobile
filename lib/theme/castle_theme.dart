import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One soft light in the backdrop. [center] and [radius] are fractions of the screen.
@immutable
class AuroraGlow {
  const AuroraGlow({required this.center, required this.radius, required this.color, this.stretch = 1, this.angle = 0});

  final Offset center;
  final double radius;
  final Color color;

  /// How much longer than wide the light is, and how far it leans (radians).
  final double stretch;
  final double angle;
}

/// A whole look: every colour, blur, shape and font the app draws with.
///
/// Screens and widgets never name a colour of their own, so a new look is one new object of this class.
@immutable
class CastleTheme {
  const CastleTheme({
    required this.name,
    required this.brightness,
    required this.fontFamily,
    required this.backdropTop,
    required this.backdropBottom,
    required this.glows,
    required this.star,
    required this.cardTop,
    required this.cardBottom,
    required this.cardEdge,
    required this.cardRadius,
    required this.divider,
    required this.barFill,
    required this.barEdge,
    required this.barBlur,
    required this.accent,
    required this.accentStart,
    required this.accentEnd,
    required this.onAccent,
    required this.text,
    required this.textSoft,
    required this.textFaint,
    required this.crystalLight,
    required this.crystalDeep,
    required this.crystalEdge,
    required this.crystalGlow,
    required this.marks,
  });

  final String name;
  final Brightness brightness;
  final String fontFamily;

  final Color backdropTop;
  final Color backdropBottom;
  final List<AuroraGlow> glows;
  final Color star;

  final Color cardTop;
  final Color cardBottom;
  final Color cardEdge;
  final double cardRadius;
  final Color divider;

  final Color barFill;
  final Color barEdge;
  final double barBlur;

  final Color accent;
  final Color accentStart;
  final Color accentEnd;
  final Color onAccent;

  final Color text;
  final Color textSoft;
  final Color textFaint;

  final Color crystalLight;
  final Color crystalDeep;
  final Color crystalEdge;
  final Color crystalGlow;

  /// Colours that tell kinds apart, side by side in one line.
  final List<Color> marks;

  static CastleTheme of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CastleThemeScope>();
    assert(scope != null, 'No CastleThemeScope above this widget');
    return scope!.theme;
  }

  /// Words that can be read on [colour]: the look's own, or the dark of its night.
  Color readableOn(Color colour) =>
      (ThemeData.estimateBrightnessForColor(colour) == Brightness.dark) == (brightness == Brightness.dark)
      ? text
      : backdropBottom;

  LinearGradient get accentGradient => LinearGradient(colors: [accentStart, accentEnd]);

  TextStyle _style(double size, FontWeight weight, Color color, double height) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    color: color,
    height: height,
  );

  TextStyle get heading => _style(32, FontWeight.w700, text, 1.15);
  TextStyle get title => _style(20, FontWeight.w600, text, 1.25);
  TextStyle get body => _style(16, FontWeight.w400, text, 1.4);
  TextStyle get bodySoft => _style(15, FontWeight.w400, textSoft, 1.4);
  TextStyle get button => _style(16, FontWeight.w600, onAccent, 1.2);
  TextStyle get tab => _style(12, FontWeight.w500, textSoft, 1.2);

  /// A large count. Every digit is as wide as the next, so it does not shake while it grows.
  TextStyle number(double size) =>
      _style(size, FontWeight.w700, text, 1).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// Arabic with its vowels, which need room above and below the line.
  TextStyle arabic(double size) => TextStyle(fontFamily: 'Amiri', fontSize: size, color: text, height: 1.7);

  /// Status and navigation bar icons that can be read on this look.
  SystemUiOverlayStyle get systemBars {
    final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: icons,
      systemNavigationBarColor: const Color(0x00000000),
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
    );
  }

  /// The same look for Material's own parts (text fields, ripples, dialogs).
  ThemeData toMaterial() {
    // Dialogs and pickers sit on the night too, a step lighter each time they are raised.
    final low = Color.alphaBlend(cardBottom, backdropTop);
    final high = Color.alphaBlend(cardTop, low);
    return ThemeData(
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: backdropBottom,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStatePropertyAll(onAccent),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accentEnd : cardBottom),
        trackOutlineColor: WidgetStatePropertyAll(cardEdge),
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
        primary: accent,
        primaryContainer: accentStart,
        onPrimaryContainer: onAccent,
        tertiaryContainer: accentEnd,
        onTertiaryContainer: onAccent,
        surface: backdropBottom,
        onSurface: text,
        onSurfaceVariant: textSoft,
        outline: cardEdge,
        surfaceContainerLow: backdropTop,
        surfaceContainer: low,
        surfaceContainerHigh: low,
        surfaceContainerHighest: high,
      ),
    );
  }
}

/// Hands the look down the tree.
class CastleThemeScope extends InheritedWidget {
  const CastleThemeScope({super.key, required this.theme, required super.child});

  final CastleTheme theme;

  @override
  bool updateShouldNotify(CastleThemeScope oldWidget) => theme != oldWidget.theme;
}
