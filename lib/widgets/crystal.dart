import 'package:flutter/widgets.dart';

import '../theme/castle_theme.dart';

/// The companion's face: a cut crystal, drawn, so it is sharp at every size.
class Crystal extends StatelessWidget {
  const Crystal({super.key, required this.size, this.glow = true});

  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size(size * 0.72, size), painter: _CrystalPainter(CastleTheme.of(context), glow)),
  );
}

class _CrystalPainter extends CustomPainter {
  const _CrystalPainter(this.theme, this.glow);

  final CastleTheme theme;
  final bool glow;

  static const _top = Offset(0.5, 0);
  static const _left = Offset(0, 0.38);
  static const _right = Offset(1, 0.38);
  static const _bottom = Offset(0.5, 1);
  static const _brow = Offset(0.52, 0.27);
  static const _innerLeft = Offset(0.27, 0.45);
  static const _innerRight = Offset(0.75, 0.43);
  static const _heart = Offset(0.48, 0.57);

  /// Each cut face and how deep its colour is (0 light, 1 deep).
  static const _facets = <(List<Offset>, double)>[
    ([_top, _left, _innerLeft], 0.45),
    ([_top, _innerLeft, _brow], 0.12),
    ([_top, _brow, _innerRight], 0.38),
    ([_top, _innerRight, _right], 0.72),
    ([_brow, _innerLeft, _heart], 0.0),
    ([_brow, _heart, _innerRight], 0.28),
    ([_left, _innerLeft, _bottom], 0.78),
    ([_innerLeft, _heart, _bottom], 0.42),
    ([_heart, _innerRight, _bottom], 0.66),
    ([_innerRight, _right, _bottom], 1.0),
  ];

  Path _path(List<Offset> points, Size size) =>
      Path()..addPolygon([for (final p in points) p.scale(size.width, size.height)], true);

  @override
  void paint(Canvas canvas, Size size) {
    final outline = _path(const [_top, _right, _bottom, _left], size);
    if (glow) {
      canvas.drawPath(
        outline,
        Paint()
          ..color = theme.crystalGlow
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.height * 0.16),
      );
    }
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.height * 0.008).clamp(0.4, 1.4)
      ..strokeJoin = StrokeJoin.round
      ..color = theme.crystalEdge;
    for (final (points, depth) in _facets) {
      final face = _path(points, size);
      final near = Color.lerp(theme.crystalLight, theme.crystalDeep, depth * 0.8)!;
      final far = Color.lerp(theme.crystalLight, theme.crystalDeep, (depth * 0.8 + 0.25).clamp(0, 1))!;
      canvas
        ..drawPath(
          face,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [near, far],
            ).createShader(face.getBounds()),
        )
        ..drawPath(face, edge);
    }
  }

  @override
  bool shouldRepaint(_CrystalPainter old) => old.theme != theme || old.glow != glow;
}
