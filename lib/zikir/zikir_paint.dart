import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/castle_theme.dart';

/// A ring of light that closes as the round fills. [filled] goes from 0 to 1.
class RingPainter extends CustomPainter {
  const RingPainter(this.theme, this.filled);

  final CastleTheme theme;
  final double filled;

  static const _width = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final all = (Offset.zero & size).deflate(_width);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(all, Paint()..color = theme.cardBottom)
      ..drawOval(all, line..color = theme.divider);
    if (filled <= 0) return;
    final sweep = 2 * math.pi * filled.clamp(0, 1);
    canvas
      ..drawArc(
        all,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width
          ..strokeCap = StrokeCap.round
          ..color = theme.crystalGlow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawArc(
        all,
        -math.pi / 2,
        sweep,
        false,
        // A paint's own colour thins its shader, so it is made whole again.
        line
          ..color = theme.accent
          ..shader = LinearGradient(colors: [theme.accent, theme.accentEnd]).createShader(all),
      );
  }

  @override
  bool shouldRepaint(RingPainter old) => old.theme != theme || old.filled != filled;
}

/// A tasbih of 33 beads. With another number each bead stands for its share of it.
class BeadsPainter extends CustomPainter {
  const BeadsPainter(this.theme, this.lit);

  final CastleTheme theme;
  final int lit;

  static const beads = 33;

  /// How many shine at [place] of [number]: at least one once the round has begun, and all only at its end.
  static int litAt(int place, int number) => place == 0 ? 0 : math.max(1, place * beads ~/ number);

  @override
  void paint(Canvas canvas, Size size) {
    final small = size.shortestSide / 2 * 0.066;
    final large = small * 1.27;
    final ring = size.shortestSide / 2 - large * 1.6;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < beads; i++) {
      final turn = -math.pi / 2 + i * 2 * math.pi / beads;
      final at = size.center(Offset(math.cos(turn) * ring, math.sin(turn) * ring));
      final last = i == lit - 1;
      final bead = Rect.fromCircle(center: at, radius: last ? large : small);
      if (i >= lit) {
        canvas
          ..drawOval(bead, Paint()..color = theme.cardTop)
          ..drawOval(bead, edge..color = theme.cardEdge);
        continue;
      }
      if (last) {
        canvas.drawOval(
          bead.inflate(2),
          Paint()
            ..color = theme.crystalGlow
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, large * 0.7),
        );
      }
      canvas
        ..drawOval(
          bead,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.4),
              radius: 0.75,
              colors: [theme.crystalLight, Color.lerp(theme.accent, theme.crystalDeep, 0.35)!, theme.crystalDeep],
              stops: const [0, 0.45, 1],
            ).createShader(bead),
        )
        ..drawOval(bead, edge..color = theme.crystalEdge);
    }
  }

  @override
  bool shouldRepaint(BeadsPainter old) => old.theme != theme || old.lit != lit;
}
