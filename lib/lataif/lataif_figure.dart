import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../data/kept.dart';
import '../theme/castle_theme.dart';
import 'the_seven.dart';

/// A seated figure of glass and the light of each latifa on it. It has no face and stands for nobody.
class LataifFigure extends StatelessWidget {
  const LataifFigure({
    super.key,
    required this.list,
    required this.chosen,
    required this.size,
    this.onLight,
    this.onElsewhere,
  });

  final List<Latifa> list;

  /// The one that shines strongest; with none they all shine alike.
  final String? chosen;
  final double size;

  /// A light was tapped. Without it the figure is only looked at.
  final ValueChanged<Latifa>? onLight;

  /// The figure was tapped where there is no light.
  final VoidCallback? onElsewhere;

  void _tapped(TapUpDetails tap) {
    final uid = LataifPainter.lightAt(tap.localPosition, size);
    final light = list.where((latifa) => latifa.uid == uid).firstOrNull;
    light == null ? onElsewhere?.call() : onLight!(light);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GestureDetector(
      // The rows and chips beside it say the same to a screen reader, each by its name.
      excludeFromSemantics: true,
      onTapUp: onLight == null ? null : _tapped,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          isComplex: true,
          painter: LataifPainter(theme, {
            for (final latifa in list) latifa.uid: latifa.colour == null ? theme.crystalLight : Color(latifa.colour!),
          }, chosen),
        ),
      ),
    );
  }
}

class LataifPainter extends CustomPainter {
  const LataifPainter(this.theme, this.colours, this.chosen);

  final CastleTheme theme;

  /// The colour each light wears, by the latifa's name.
  final Map<String, Color> colours;
  final String? chosen;

  /// The part of the drawing that is shown: [TheSeven.places] and every line below are measured on it.
  static const _side = 292.0;
  static const _corner = Offset(34, 2);
  static const _middle = 180.0;
  static const _auraCentre = Offset(_middle, 147);
  static const _auraRadius = 133.0;

  /// Below this the figure sits before the aura.
  static const _auraHidden = 196.0;

  /// Where a point of the drawing falls on a figure drawn [size] large.
  static Offset onScreen(Offset place, double size) => (place - _corner) * (size / _side);

  /// The light at a point of a figure drawn [size] large: the nearest one a finger can mean, or the aura.
  static String? lightAt(Offset point, double size) {
    final scale = size / _side;
    final at = point / scale + _corner;
    String? nearest;
    var away = 24 / scale;
    for (final MapEntry(key: uid, value: place) in TheSeven.places.entries) {
      final distance = (place - at).distance;
      if (distance <= away) (nearest, away) = (uid, distance);
    }
    if (nearest != null) return nearest;
    final fromAura = ((at - _auraCentre).distance - _auraRadius).abs() * scale;
    return at.dy < _auraHidden && fromAura <= 14 ? TheSeven.kulli : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _side)
      ..translate(-_corner.dx, -_corner.dy);
    _shine(canvas);
    // On a layer of its own, so a nearer part can hide what is behind it and still let the night through.
    canvas.saveLayer(Rect.fromCircle(center: _auraCentre, radius: _auraRadius + 40), Paint());
    if (colours[TheSeven.kulli] case final colour?) _aura(canvas, colour);
    _figure(canvas);
    canvas.restore();
    for (final MapEntry(key: uid, value: place) in TheSeven.places.entries) {
      if (colours[uid] case final colour? when uid != chosen) _light(canvas, place, colour, strong: false);
    }
    if ((TheSeven.places[chosen], colours[chosen]) case (final place?, final colour?)) {
      _light(canvas, place, colour, strong: true);
    }
    canvas.restore();
  }

  void _aura(Canvas canvas, Color colour) {
    final strong = chosen == TheSeven.kulli;
    final all = Rect.fromCircle(center: _auraCentre, radius: _auraRadius);
    canvas
      ..drawCircle(
        _auraCentre,
        _auraRadius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colour.withValues(alpha: strong ? 0.16 : 0.05),
              colour.withValues(alpha: strong ? 0.08 : 0.02),
              colour.withValues(alpha: strong ? 0.3 : 0.12),
            ],
            stops: const [0, 0.7, 1],
          ).createShader(all),
      )
      ..drawCircle(
        _auraCentre,
        _auraRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strong ? 12 : 6
          ..color = colour.withValues(alpha: strong ? 0.75 : 0.32)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, strong ? 8 : 5),
      )
      ..drawCircle(
        _auraCentre,
        _auraRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strong ? 2.4 : 1.3
          ..color = Color.lerp(colour, theme.crystalLight, 0.4)!.withValues(alpha: strong ? 1 : 0.7),
      );
  }

  void _light(Canvas canvas, Offset at, Color colour, {required bool strong}) {
    final glow = Rect.fromCircle(center: at, radius: strong ? 36 : 19);
    final core = strong ? 5.0 : 3.6;
    canvas
      ..drawOval(
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colour.withValues(alpha: strong ? 1 : 0.7),
              colour.withValues(alpha: strong ? 0.5 : 0.26),
              colour.withValues(alpha: strong ? 0.14 : 0.06),
              colour.withValues(alpha: 0),
            ],
            stops: const [0, 0.3, 0.65, 1],
          ).createShader(glow),
      )
      ..drawCircle(
        at,
        core * 1.8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strong ? 1.1 : 0.8
          ..color = Color.lerp(colour, theme.crystalLight, 0.3)!.withValues(alpha: strong ? 0.9 : 0.6),
      )
      ..drawCircle(at, core, Paint()..color = colour)
      ..drawCircle(
        at,
        core * (strong ? 0.8 : 0.5),
        Paint()
          ..color = theme.crystalLight
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
      );
  }

  // ---- The figure. Everything is drawn for its side on our right, and mirrored for the other.

  static Path _mirrored(Path half) => half.transform(
    (Matrix4.identity()
          ..translateByDouble(2 * _middle, 0, 0, 1)
          ..scaleByDouble(-1, 1, 1, 1))
        .storage,
  );

  /// The outline of both sides from the half on our right, which begins and ends on the middle line.
  static Path _whole(Path half) => Path.combine(PathOperation.union, half..close(), _mirrored(half));

  /// The jubah: one long loose cloth from the shoulders, over the crossed legs, to the floor.
  static final _robe = _whole(
    Path()
      ..moveTo(180, 106)
      ..cubicTo(187, 106, 192, 103, 194, 97)
      ..cubicTo(202, 104, 214, 106, 226, 110)
      ..cubicTo(243, 116, 247, 132, 245, 152)
      ..cubicTo(243, 172, 242, 186, 246, 198)
      ..cubicTo(266, 196, 288, 200, 299, 213)
      ..cubicTo(309, 225, 309, 238, 303, 246)
      ..cubicTo(308, 249, 314, 252, 315, 256)
      ..cubicTo(306, 262, 290, 257, 276, 259)
      ..cubicTo(262, 264, 246, 260, 232, 263)
      ..cubicTo(216, 268, 200, 266, 180, 267),
  );

  static final _neck = _whole(
    Path()
      ..moveTo(180, 78)
      ..lineTo(191, 78)
      ..cubicTo(190, 86, 191, 92, 195, 98)
      ..cubicTo(191, 104, 186, 106, 180, 106),
  );

  static final _head = _whole(
    Path()
      ..moveTo(180, 28)
      ..cubicTo(196, 28, 202, 40, 201.5, 54)
      ..cubicTo(201, 72, 193, 87, 180, 87),
  );

  /// The kopiah: a plain rounded cap.
  static final _cap = _whole(
    Path()
      ..moveTo(180, 21.5)
      ..cubicTo(195, 21.5, 202.5, 28, 203, 43)
      ..cubicTo(196, 46, 188, 47, 180, 47),
  );

  static final _sleeve = Path()
    ..moveTo(227, 110.3)
    ..cubicTo(242, 115, 251, 127, 256, 144)
    ..cubicTo(262, 166, 280, 182, 294, 200)
    ..cubicTo(293, 208, 280, 214, 262, 214)
    ..cubicTo(244, 206, 234, 186, 231, 166)
    ..cubicTo(229, 152, 232, 140, 233, 130)
    ..cubicTo(234, 121, 232, 115, 227, 110.3)
    ..close();

  /// It rests on the knee, the fingers over its edge.
  static final _hand = Path()
    ..moveTo(268, 204)
    ..cubicTo(266, 209, 263.6, 213, 263.8, 217.5)
    ..cubicTo(264, 221, 267, 221.5, 268.6, 218.5)
    ..cubicTo(269, 224, 270, 228, 271.5, 231)
    ..cubicTo(273, 234, 277, 234, 278, 231.5)
    ..cubicTo(279.5, 235, 284, 235, 285, 231.5)
    ..cubicTo(286.5, 234, 290.5, 233, 291, 229.5)
    ..cubicTo(293.5, 231, 296.5, 229, 296.5, 225.5)
    ..cubicTo(297, 217, 295, 208, 291, 201)
    ..close();

  static final _sleeves = [_sleeve, _mirrored(_sleeve)];
  static final _hands = [_hand, _mirrored(_hand)];

  static final _outline = [
    _neck,
    _head,
    _cap,
    ..._sleeves,
    ..._hands,
  ].fold(_robe, (all, part) => Path.combine(PathOperation.union, all, part));

  static Path _curve(List<double> p) => Path()
    ..moveTo(p[0], p[1])
    ..cubicTo(p[2], p[3], p[4], p[5], p[6], p[7]);

  /// Folds of the cloth: a line, how far the light spreads beside it, and how bright it is.
  static const _robeFolds = <(List<double>, double, double)>[
    // From the shoulders into the lap.
    ([198, 104, 208, 138, 200, 178, 218, 214], 10, 0.6),
    ([214, 108, 226, 142, 216, 182, 240, 212], 9, 0.5),
    ([188, 160, 190, 186, 192, 206, 187, 226], 6, 0.4),
    // Hanging over the crossed legs, and gathered before them.
    ([246, 198, 238, 216, 212, 226, 176, 227], 9, 0.5),
    ([286, 250, 258, 262, 222, 258, 172, 260], 6, 0.5),
    // Around the knees, and along the floor.
    ([304, 226, 304, 240, 290, 248, 262, 252], 7, 0.6),
    ([306, 252, 288, 250, 270, 252, 248, 260], 5, 0.5),
  ];

  /// The shins under the cloth: the one in front, and the one that goes behind it.
  static const _shins = <(List<double>, double, double)>[
    ([298, 217, 262, 208, 214, 236, 128, 252], 15, 0.85),
    ([62, 217, 98, 208, 134, 226, 172, 237], 12, 0.7),
  ];
  static const _sleeveFolds = <(List<double>, double, double)>[
    ([238, 116, 242, 152, 256, 184, 276, 210], 8, 0.55),
    ([247, 126, 252, 156, 270, 182, 288, 204], 6, 0.5),
    ([234, 152, 238, 178, 250, 198, 265, 211], 5, 0.4),
  ];

  /// What the figure sheds on the night around it.
  void _shine(Canvas canvas) {
    final floor = Rect.fromCenter(center: const Offset(_middle, 262), width: 262, height: 14);
    canvas
      ..drawOval(
        floor,
        Paint()
          ..color = theme.accent.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(
        _outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = theme.crystalGlow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
  }

  void _figure(Canvas canvas) {
    _glass(canvas, _neck, rim: 4);
    _glass(canvas, _head, rim: 7);
    _glass(canvas, _cap, rim: 5);
    _line(canvas, const [157.6, 38, 168, 42, 192, 42, 202.4, 38], 0.6, fades: false);
    _glass(canvas, _robe, rim: 9);
    _folds(canvas, _robe, _robeFolds);
    _folds(canvas, _robe, _shins, bothSides: false);
    // The collar, and the opening below it.
    _line(canvas, const [161, 100, 167, 115.5, 193, 115.5, 199, 100], 0.6, fades: false);
    _line(canvas, const [180, 112, 180, 121, 180, 129, 180, 142], 0.7);
    for (final hand in _hands) {
      _glass(canvas, hand, rim: 3);
    }
    for (final p in const [
      [278.0, 231.0, 277.4, 227.0, 276.6, 223.0, 275.4, 219.0],
      [285.0, 231.0, 284.6, 227.0, 283.6, 222.0, 282.0, 217.5],
      [291.0, 229.0, 290.6, 225.0, 289.6, 220.0, 288.0, 215.5],
    ]) {
      _line(canvas, p, 0.6);
      _line(canvas, _across(p), 0.6);
    }
    for (final sleeve in _sleeves) {
      _glass(canvas, sleeve, rim: 6);
      _folds(canvas, sleeve, _sleeveFolds);
    }
  }

  /// The same curve on the other side.
  static List<double> _across(List<double> p) => [for (final (i, n) in p.indexed) i.isEven ? 2 * _middle - n : n];

  static const _body = Rect.fromLTRB(50, 20, 310, 266);

  Paint _edge(double width, double alpha) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..shader = LinearGradient(
      colors: [
        for (final tint in [theme.accent, theme.crystalLight, theme.accentEnd])
          Color.lerp(tint, theme.crystalLight, 0.5)!.withValues(alpha: alpha),
      ],
    ).createShader(_body);

  void _glass(Canvas canvas, Path part, {required double rim}) {
    canvas
      ..drawPath(part, Paint()..blendMode = BlendMode.clear)
      ..drawPath(
        part,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(theme.crystalLight, theme.crystalDeep, 0.6)!.withValues(alpha: 0.44),
              theme.crystalDeep.withValues(alpha: 0.34),
              theme.accentEnd.withValues(alpha: 0.5),
            ],
          ).createShader(_body),
      )
      ..save()
      ..clipPath(part)
      ..drawPath(part, _edge(rim * 1.6, 0.46)..maskFilter = MaskFilter.blur(BlurStyle.normal, rim * 0.62))
      ..restore()
      ..drawPath(part, _edge(1, 0.9));
  }

  void _folds(Canvas canvas, Path within, List<(List<double>, double, double)> folds, {bool bothSides = true}) {
    canvas
      ..save()
      ..clipPath(within);
    for (final (right, spread, bright) in folds) {
      for (final (p, side) in [(right, -spread), if (bothSides) (_across(right), spread)]) {
        final silk = _curve(p)
          ..cubicTo(p[4] + side, p[5] + spread, p[2] + side, p[3] + spread, p[0], p[1])
          ..close();
        canvas.drawPath(
          silk,
          Paint()
            ..shader = _fading(p, bright * 0.4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8),
        );
        _line(canvas, p, bright);
      }
    }
    canvas.restore();
  }

  /// Light that is strongest on the way from the curve's one end to the other.
  Shader _fading(List<double> p, double alpha) => ui.Gradient.linear(
    Offset(p[0], p[1]),
    Offset(p[6], p[7]),
    [
      for (final share in const [0.0, 1.0, 0.8, 0.0]) theme.crystalLight.withValues(alpha: alpha * share),
    ],
    const [0, 0.35, 0.65, 1],
  );

  /// A line of light with a soft edge.
  void _line(Canvas canvas, List<double> p, double alpha, {bool fades = true}) {
    for (final (width, blur, share) in const [(3.0, 1.6, 0.45), (0.7, 0.0, 1.0)]) {
      final paint = _edge(width, alpha * share);
      if (fades) paint.shader = _fading(p, alpha * share);
      if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      canvas.drawPath(_curve(p), paint);
    }
  }

  @override
  bool shouldRepaint(LataifPainter old) =>
      old.theme != theme || old.chosen != chosen || !mapEquals(old.colours, colours);
}

/// A small round light in a latifa's colour.
class LatifaDot extends StatelessWidget {
  const LatifaDot(this.colour, {super.key, this.size = 22});

  /// None is the neutral light.
  final Color? colour;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final light = colour ?? theme.crystalLight;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: light,
        border: Border.all(color: theme.crystalEdge, width: math.max(1, size / 14)),
        boxShadow: [BoxShadow(color: light.withValues(alpha: 0.5), blurRadius: size * 0.4)],
      ),
    );
  }
}
