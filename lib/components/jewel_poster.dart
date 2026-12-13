import 'dart:math' show min;
import 'dart:ui' as ui show Gradient, TextDirection;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// Clips the artwork and paints its faceted jewel-toned rim.
class JewelPosterFrame extends StatelessWidget {
  const JewelPosterFrame({super.key, required this.rim, required this.child});
  final Gradient rim;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final frame = _PosterFrame(
      radius: tokens.radius.md,
      bevel: tokens.spacing.md,
      rim: rim,
    );
    return ClipPath(
      clipper: ShapeBorderClipper(shape: frame),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(shape: frame),
        child: child,
      ),
    );
  }
}

/// A fine gold rule shares the width of the category name.
class JewelPosterCaption extends StatelessWidget {
  const JewelPosterCaption({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    return CustomPaint(
      painter: _CaptionRule(tokens.vip.goldLight),
      child: Padding(
        padding:
            EdgeInsets.only(top: tokens.spacing.sm, bottom: tokens.spacing.xs),
        child: child,
      ),
    );
  }
}

class _PosterFrame extends ShapeBorder {
  const _PosterFrame(
      {required this.radius, required this.bevel, required this.rim});
  final double radius;
  final double bevel;
  final Gradient rim;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {ui.TextDirection? textDirection}) {
    final r = min(radius, rect.shortestSide / 2);
    final cut = min(bevel, rect.shortestSide / 2);
    final round = Radius.circular(r);
    return Path()
      ..moveTo(rect.left + r, rect.top)
      ..lineTo(rect.right - cut, rect.top)
      ..lineTo(rect.right, rect.top + cut)
      ..lineTo(rect.right, rect.bottom - r)
      ..arcToPoint(Offset(rect.right - r, rect.bottom), radius: round)
      ..lineTo(rect.left + r, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - r), radius: round)
      ..lineTo(rect.left, rect.top + r)
      ..arcToPoint(Offset(rect.left + r, rect.top), radius: round)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {ui.TextDirection? textDirection}) =>
      getOuterPath(rect.deflate(1.5));

  @override
  void paint(Canvas canvas, Rect rect, {ui.TextDirection? textDirection}) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = rim.createShader(rect);
    canvas.drawPath(getOuterPath(rect.deflate(.75)), paint);
    // One short inner facet catches the light at the cut, clear of the values.
    final shoulder = Path()
      ..moveTo(rect.right - bevel * 1.65, rect.top + 4)
      ..lineTo(rect.right - bevel - 2, rect.top + 4)
      ..lineTo(rect.right - 4, rect.top + bevel + 2)
      ..lineTo(rect.right - 4, rect.top + bevel * 1.65);
    canvas.drawPath(shoulder, paint..strokeWidth = .7);
  }

  @override
  ShapeBorder scale(double t) =>
      _PosterFrame(radius: radius * t, bevel: bevel * t, rim: rim);
}

class _CaptionRule extends CustomPainter {
  const _CaptionRule(this.foil);
  final Color foil;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 10) return;
    final center = size.width / 2;
    final paint = Paint()..color = foil;
    canvas.drawPath(
        Path()
          ..moveTo(center - 3, 0)
          ..lineTo(center, -2)
          ..lineTo(center + 3, 0)
          ..lineTo(center, 2)
          ..close(),
        paint);
    paint
      ..strokeWidth = .7
      ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, 0),
          [foil.withValues(alpha: .1), foil, foil.withValues(alpha: .1)],
          const [0, .5, 1]);
    canvas.drawLine(Offset.zero, Offset(center - 5, 0), paint);
    canvas.drawLine(Offset(center + 5, 0), Offset(size.width, 0), paint);
  }

  @override
  bool shouldRepaint(_CaptionRule old) => foil != old.foil;
}

/// A small fan of engraved lines fades out before reaching the still life.
class JewelPosterEngraving extends CustomPainter {
  const JewelPosterEngraving(this.foil);
  final Color foil;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * .57;
    final height = min(size.height, width);
    final baseline = size.height - height * .24;
    final path = Path();
    for (var i = 0; i < 5; i++) {
      final y = baseline - i * 3;
      path.moveTo(0, y);
      path.cubicTo(width * .35, y + height * .06, width * .56, y - height * .32,
          width, y - height * .27);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .65
          ..shader = ui.Gradient.linear(Offset.zero, Offset(width, 0), [
            foil.withValues(alpha: .12),
            foil.withValues(alpha: .31),
            foil.withValues(alpha: 0),
          ], const [
            0,
            .42,
            1
          ]));
  }

  @override
  bool shouldRepaint(JewelPosterEngraving old) => foil != old.foil;
}

/// The narrow foil edge is drawn above the illustration. The engraving
/// stays behind it, like the curved lines on the member medal.
class JewelPredictionFrame extends StatelessWidget {
  const JewelPredictionFrame(
      {super.key, required this.jewel, required this.child});
  final FFVipJewel jewel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final radius = BorderRadius.circular(tokens.radius.md);
    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: tokens.vip.posterVelvet(jewel)),
        child: CustomPaint(
          painter: _JewelLight(jewel.light, tokens.vip.champagne),
          foregroundPainter:
              _FoilEdge(tokens.vip.predictionEdge(jewel), radius),
          child: child,
        ),
      ),
    );
  }
}

class _FoilEdge extends CustomPainter {
  const _FoilEdge(this.edge, this.radius);
  final Gradient edge;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final rim = radius.toRRect(area);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..shader = edge.createShader(area)
      ..strokeWidth = 1;
    canvas.drawRRect(rim.deflate(.5), paint);
    // Catch just the two opposing corners of the inner bevel.
    final cut = size.shortestSide * .3;
    canvas.save();
    canvas.clipPath(Path()
      ..addRect(Rect.fromLTWH(size.width - cut, 0, cut, cut))
      ..addRect(Rect.fromLTWH(0, size.height - cut, cut, cut)));
    canvas.drawRRect(rim.deflate(3.5), paint..strokeWidth = .45);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoilEdge old) => edge != old.edge || radius != old.radius;
}

class _JewelLight extends CustomPainter {
  const _JewelLight(this.light, this.gold);
  final Color light;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width, size.height * .94);
    final radius = min(size.width, size.height);
    final paint = Paint()
      ..shader = ui.Gradient.radial(center, radius, [
        light.withValues(alpha: .52),
        light.withValues(alpha: .21),
        light.withValues(alpha: 0),
      ], const [
        0,
        .47,
        1
      ]);
    canvas.drawCircle(center, radius, paint);
    final lines = Path();
    final width = size.width, height = size.height;
    for (var i = 0; i < 10; i++) {
      final f = i / 9;
      lines.moveTo(width * (.32 - f * .21), height);
      lines.cubicTo(
          width * .62,
          height * (1.05 - f * .12),
          width * (.88 + f * .05),
          height * (.68 + f * .12),
          width,
          height * (.07 + f * .42));
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = .52
      ..shader = ui.Gradient.linear(Offset(0, height), Offset(width, 0), [
        light.withValues(alpha: 0),
        light.withValues(alpha: .26),
        gold.withValues(alpha: .36),
        gold.withValues(alpha: 0)
      ], const [
        0,
        .53,
        .8,
        1
      ]);
    canvas.drawPath(lines, paint);
  }

  @override
  bool shouldRepaint(_JewelLight old) => light != old.light || gold != old.gold;
}
