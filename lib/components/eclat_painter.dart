import 'dart:math' as math;
import 'package:flutter/material.dart';
import '/flutter_flow/flutter_flow_theme.dart';

enum EclatSurface { vip, gold, sky, header, amethyst, bingo }

/// Fixed lighting behind the official artwork. Animated glints are painted
/// separately so frames do not have to rebuild the rays or the halftone.
class EclatPainter extends CustomPainter {
  const EclatPainter(this.theme, this.mode, {this.portrait = false});
  final FlutterFlowTheme theme;
  final EclatSurface mode;
  final bool portrait;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width,
        h = mode == EclatSurface.sky
            ? math.min(size.height, 205.0)
            : size.height;
    final area = Offset.zero & Size(w, h);
    final tokens = theme.designToken;
    final t = tokens.home;
    final gold = mode == EclatSurface.gold;
    final hero = mode == EclatSurface.vip;
    final sky = mode == EclatSurface.sky;
    final bingo = mode == EclatSurface.bingo;
    final amethyst = mode == EclatSurface.amethyst || bingo;
    final header = mode == EclatSurface.header || amethyst;
    final backdrop = sky || header;
    final glass = amethyst ? t.purplePrism : t.bluePrism;
    final colors = hero
        ? t.purplePrism
        : gold
            ? t.foil
            : glass;
    final ivory = theme.onDecorative;
    final hue = gold ? tokens.vip.goldLight : colors.last;
    final base = gold ? tokens.vip.goldShade : colors.first;
    final radius = tokens.radius.lg;
    final round = RRect.fromRectAndRadius(area, Radius.circular(radius));
    void bloom(Offset c, double r, Color color, double strength) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(colors: [
              color.withValues(alpha: strength),
              color.withValues(alpha: strength * .42),
              color.withValues(alpha: 0)
            ], stops: const [
              0,
              .38,
              1
            ]).createShader(rect));
    }

    void sparkle(double x, double y, double s, {double fade = 1}) {
      final p = Offset(w * x, h * y);
      bloom(p, s * 2.4, hue, .42 * fade);
      bloom(p, s * .90, ivory, .64 * fade);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(.12);
      final shape = Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(0, 0, s * .78, 0)
        ..quadraticBezierTo(0, 0, 0, s)
        ..quadraticBezierTo(0, 0, -s * .78, 0)
        ..quadraticBezierTo(0, 0, 0, -s);
      canvas.drawPath(shape, Paint()..color = ivory.withValues(alpha: fade));
      canvas.restore();
    }

    final center = backdrop
        ? Offset(w * (header ? .87 : .78), h * .15)
        : Offset(
            w *
                (hero
                    ? .77
                    : portrait
                        ? .79
                        : .765),
            h *
                (hero
                    ? .44
                    : portrait
                        ? .27
                        : .46));
    canvas.save();
    if (!backdrop) canvas.clipRRect(round);
    if (backdrop) {
      canvas.saveLayer(area, Paint());
      canvas.clipRect(area);
      if (bingo) {
        canvas.drawRect(
            area,
            Paint()
              ..shader = LinearGradient(
                colors: [colors.first, colors[1], colors.first],
              ).createShader(area));
      }
      bloom(center, h * (sky ? 1.15 : 1.25), colors[2], sky ? .45 : .53);
      bloom(Offset(w * .14, h * .05), h * 1.35, colors[1], .38);
    } else if (!gold) {
      canvas.drawRect(
          area,
          Paint()
            ..shader = LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: colors,
                stops: const [0, .48, .82, 1]).createShader(area));
      bloom(center, h * 1.03, colors[3], .88);
      bloom(Offset(0, h), h * .92, colors[2], .65);
      bloom(Offset(w * .48, -h * .12), h * .90, colors[0], .76);
    } else {
      canvas.drawRect(
          area,
          Paint()
            ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors[3].withValues(alpha: .26),
                  colors[2].withValues(alpha: .78),
                  colors[3].withValues(alpha: .40),
                  colors[4].withValues(alpha: .75)
                ]).createShader(area));
      bloom(center, h * .80, colors.first, .78);
    }
    if (!backdrop) {
      final rays = Path();
      final count = hero ? 35 : 26;
      for (int i = 0; i < count; i++) {
        final theta = i * 2 * math.pi / count;
        final spread = (i % 3 == 0 ? .09 : .042);
        final left = center + Offset.fromDirection(theta, h * 2.4);
        final right = center + Offset.fromDirection(theta + spread, h * 2.4);
        rays.moveTo(center.dx, center.dy);
        rays.lineTo(left.dx, left.dy);
        rays.lineTo(right.dx, right.dy);
        rays.close();
      }
      canvas.drawPath(
          rays,
          Paint()
            ..shader = RadialGradient(colors: [
              ivory.withValues(alpha: gold ? .44 : .48),
              ivory.withValues(alpha: gold ? .18 : .17),
              ivory.withValues(alpha: 0)
            ], stops: const [
              0,
              .36,
              1
            ]).createShader(Rect.fromCircle(center: center, radius: h * 1.38)));
      for (int i = 0; i < 10; i++) {
        for (int j = 0; j < 8; j++) {
          final scale = (1 - i / 10) * (1 - j / 8);
          final step = h * .045;
          final p = Offset(w - (j + (i % 2) * .5) * step, h - (i + 1) * step);
          canvas.drawCircle(p, step * .52 * math.sqrt(scale),
              Paint()..color = ivory.withValues(alpha: scale * .32));
        }
      }
    }

    void arc(double y, double rise, double line, double alpha,
        {bool shade = false}) {
      final p = Path()
        ..moveTo(-w * .1, h * y)
        ..cubicTo(w * .32, h * (y + .08), w * .67, h * (y - rise * .05),
            w * 1.12, h * (y - rise));
      final color = shade ? base : ivory;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = line
        ..shader = LinearGradient(colors: [
          color.withValues(alpha: 0),
          color.withValues(alpha: alpha * .18),
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * .28),
          color.withValues(alpha: 0)
        ], stops: const [
          0,
          .28,
          .53,
          .86,
          1
        ]).createShader(area);
      canvas.drawPath(p, paint);
    }

    if (sky || header) {
      for (int i = 0; i < 5; i++) {
        arc(.84 + i * .055, 1.05, i == 0 ? 1.1 : .75, i == 0 ? .42 : .18);
      }
    } else if (hero) {
      arc(.89, 1.09, h * .21, .48, shade: true);
      arc(.81, 1.09, 1.35, .73);
      arc(.79, 1.09, .58, .61);
      arc(.83, 1.09, h * .042, .18);
      arc(.31, .95, h * .16, .18);
      arc(.37, .95, 1, .45);
      arc(.40, .95, .7, .33);
      arc(1.13, .71, h * .32, .33, shade: true);
    } else {
      arc(.70, .75, h * .24, gold ? .20 : .34, shade: true);
      arc(.59, .75, .84, .67);
      arc(.55, .75, .5, .5);
    }
    final r = math.Random(22);
    final specks = hero
        ? 54
        : sky
            ? 36
            : 18;
    for (int i = 0; i < specks; i++) {
      final x = r.nextDouble();
      final y = r.nextDouble();
      if (bingo && (y < .07 || y > .9)) continue;
      if ((hero && x < .46 && y > .12 && y < .86) ||
          (!hero && !backdrop && x < .65 && y > .42)) {
        continue;
      }
      canvas.drawCircle(
          Offset(w * x, h * y),
          (.25 + r.nextDouble() * .95) * (w > 550 ? 1.4 : 1),
          Paint()..color = ivory.withValues(alpha: .16 + r.nextDouble() * .58));
    }
    if (hero) {
      sparkle(.502, .26, h * .066);
      sparkle(.397, .49, h * .045, fade: .84);
      sparkle(.46, .67, h * .025, fade: .85);
      sparkle(.941, .814, h * .057);
      sparkle(.55, .867, h * .042);
      sparkle(.362, .058, h * .025, fade: .56);
    } else if (backdrop) {
      if (header) sparkle(.68, .53, 5.5, fade: .72);
    } else {
      sparkle(portrait ? .443 : .535, .283, h * .098);
      sparkle(.937, .67, h * .064);
    }
    if (!backdrop) {
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              ivory.withValues(alpha: .93),
              hue.withValues(alpha: .64),
              ivory.withValues(alpha: .62),
              hue.withValues(alpha: .90)
            ],
            stops: const [
              0,
              .42,
              .78,
              1
            ]).createShader(area);
      canvas.drawRRect(round.deflate(.65), edge);
      canvas.drawRRect(
          round.deflate(1.9),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ivory.withValues(alpha: .24),
                  ivory.withValues(alpha: 0),
                  base.withValues(alpha: .52)
                ]).createShader(area));
    }
    if (bingo) {
      // The short banner needs a wider fan centred below the five letters.
      final origin = Offset(w * .5, h);
      final rays = Path();
      for (var i = 0; i < 24; i++) {
        final angle = math.pi * (1 + i / 24);
        final a = origin + Offset.fromDirection(angle, w);
        final b =
            origin + Offset.fromDirection(angle + (i.isEven ? .064 : .025), w);
        rays.moveTo(origin.dx, origin.dy);
        rays.lineTo(a.dx, a.dy);
        rays.lineTo(b.dx, b.dy);
        rays.close();
      }
      canvas.drawPath(
          rays, Paint()..color = t.amethystGlow.withValues(alpha: .22));
      sparkle(.11, .22, 5, fade: .9);
      sparkle(.15, .50, 3);
      sparkle(.064, .54, 2.5);
      sparkle(.83, .20, 3);
    }
    if (backdrop) {
      if (header && !bingo) {
        // Leave the original page gradient intact at both outside edges.
        final fade = ivory.withValues(alpha: 0);
        canvas.drawRect(
            area,
            Paint()
              ..blendMode = BlendMode.dstIn
              ..shader = LinearGradient(
                      colors: [fade, fade, ivory, ivory, fade, fade],
                      stops: const [0, .015, .12, .88, .985, 1])
                  .createShader(area));
      }
      canvas.drawRect(
          area,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [ivory, ivory, ivory.withValues(alpha: 0)],
                stops: const [0, .67, 1]).createShader(area));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EclatPainter old) =>
      old.mode != mode || old.portrait != portrait;
}
