import 'package:flutter/widgets.dart';

import 'castle_theme.dart';

/// Aurora Glass: deep night blue, soft teal and violet light, frosted cards.
const auroraGlass = CastleTheme(
  name: 'Aurora Glass',
  brightness: Brightness.dark,
  fontFamily: 'Figtree',
  backdropTop: Color(0xFF0B1440),
  backdropBottom: Color(0xFF060C2A),
  glows: [
    AuroraGlow(center: Offset(0.62, 0.10), radius: 0.34, color: Color(0x661FB8A6), stretch: 2.4, angle: -0.9),
    AuroraGlow(center: Offset(1.00, 0.20), radius: 0.32, color: Color(0x806B3FD6), stretch: 2.2, angle: -1.0),
    AuroraGlow(center: Offset(0.05, 0.42), radius: 0.38, color: Color(0x66235FC4), stretch: 1.6, angle: -0.6),
    AuroraGlow(center: Offset(0.80, 0.70), radius: 0.34, color: Color(0x661A9C9A), stretch: 2.4, angle: -0.8),
    AuroraGlow(center: Offset(0.12, 0.88), radius: 0.34, color: Color(0x735B34C4), stretch: 2.0, angle: -0.7),
  ],
  star: Color(0xB3FFFFFF),
  cardTop: Color(0x26A9C4FF),
  cardBottom: Color(0x1F7E9BE8),
  cardEdge: Color(0x33C9DAFF),
  cardRadius: 24,
  divider: Color(0x24C9DAFF),
  barFill: Color(0x8C1C2A66),
  barEdge: Color(0x40C9DAFF),
  barBlur: 18,
  accent: Color(0xFF5CC8FF),
  accentStart: Color(0xFF1678AC),
  accentEnd: Color(0xFF6A4DE6),
  onAccent: Color(0xFFFFFFFF),
  text: Color(0xFFFFFFFF),
  textSoft: Color(0xFFD3DBF5),
  textFaint: Color(0xFF93A0CC),
  crystalLight: Color(0xFFE6F8FF),
  crystalDeep: Color(0xFF2F7BE8),
  crystalEdge: Color(0xCCF2FBFF),
  crystalGlow: Color(0x994DB8FF),
  marks: [Color(0xFF5CC8FF), Color(0xFF8A6BFF), Color(0xFF2FC9AC), Color(0xFF3F7FE8), Color(0xFFD3DBF5)],
);
