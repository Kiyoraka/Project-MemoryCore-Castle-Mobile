import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/castle_theme.dart';

/// The still night behind every screen. Painted once and kept, so scrolling over it costs nothing.
class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({super.key});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _AuroraPainter(CastleTheme.of(context)), size: Size.infinite, isComplex: true),
  );
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter(this.theme);

  final CastleTheme theme;

  static const _starCount = 36;
  static const _starSeed = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.clipRect(all);
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [theme.backdropTop, theme.backdropBottom],
        ).createShader(all),
    );

    for (final glow in theme.glows) {
      final radius = glow.radius * size.width;
      final light = Rect.fromCircle(center: Offset.zero, radius: radius);
      canvas
        ..save()
        ..translate(glow.center.dx * size.width, glow.center.dy * size.height)
        ..rotate(glow.angle)
        ..scale(glow.stretch, 1)
        ..drawRect(
          light,
          Paint()
            ..shader = RadialGradient(
              colors: [
                glow.color,
                glow.color.withValues(alpha: glow.color.a * 0.4),
                glow.color.withValues(alpha: 0),
              ],
              stops: const [0, 0.5, 1],
            ).createShader(light),
        )
        ..restore();
    }

    final random = math.Random(_starSeed);
    final star = Paint();
    for (var i = 0; i < _starCount; i++) {
      final at = Offset(random.nextDouble() * size.width, random.nextDouble() * size.height * 0.6);
      star.color = theme.star.withValues(alpha: theme.star.a * (0.25 + random.nextDouble() * 0.75));
      canvas.drawCircle(at, 0.4 + random.nextDouble() * 0.7, star);
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.theme != theme;
}
