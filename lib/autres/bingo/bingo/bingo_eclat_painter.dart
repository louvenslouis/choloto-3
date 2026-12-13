import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// A continuous Éclat stage. The square print takes the centre of the portrait
/// scene so rays still converge between the lettering and the ticket.
class BingoEclatPainter extends CustomPainter {
  const BingoEclatPainter(this.theme,
      {required this.poster, required this.topInset, required this.moving});

  final FlutterFlowTheme theme;
  final bool poster;
  final bool moving;
  final double topInset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final home = theme.designToken.home;
    final blue = home.bluePrism, purple = home.purplePrism, gold = home.foil;
    final ink = theme.designToken.background.home;
    final light = theme.onDecorative;
    final w = size.width;
    final h = poster ? w * 2 : size.height;
    final area = Offset.zero & Size(w, h);
    final center = Offset(w * .53, h * .398);
    final random = math.Random(623);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (poster) canvas.translate(0, -w * .32);

    void glow(double x, double y, double radius, Color color, double opacity) {
      _bloom(canvas, Offset(w * x, h * y), w * radius, color, opacity);
    }

    canvas.drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              ink,
              Color.lerp(blue.first, purple.first, .5)!,
              purple[1],
              blue[1],
              blue.first,
              ink
            ],
            stops: const [0, .19, .41, .52, .69, .92],
          ).createShader(area));
    glow(0, .055, .66, blue[1], .48);
    glow(1, .73, .76, purple[1], .33);
    glow(0, .388, .57, blue[2], .89);
    glow(1, .269, .62, purple[2], .98);
    glow(.74, .36, .44, purple[3], .84);
    glow(.57, .593, .52, blue[2], .78);
    glow(.17, .541, .58, purple[2], .96);
    glow(.53, .398, .60, blue[3], .70);

    // A moving story paints the burst and the stars on a separate layer.
    if (!moving) {
      final rays = Path();
      const step = 2 * math.pi / 37;
      for (int i = 0; i < 37; i++) {
        final angle = (i + .37) * step;
        final spread = (.15 + random.nextDouble() * .62) * step;
        final left = center + Offset.fromDirection(angle, w * .82);
        final right = center + Offset.fromDirection(angle + spread, w * .82);
        rays
          ..moveTo(center.dx, center.dy)
          ..lineTo(left.dx, left.dy)
          ..lineTo(right.dx, right.dy)
          ..close();
      }
      canvas.drawPath(
          rays,
          Paint()
            ..shader = RadialGradient(
              colors: [
                light.withValues(alpha: .34),
                light.withValues(alpha: .21),
                light.withValues(alpha: 0)
              ],
              stops: const [.06, .34, 1],
            ).createShader(Rect.fromCircle(center: center, radius: w * .60)));
    }
    final dots = Paint();
    final pitch = w / 50;
    for (int i = -28; i <= 28; i++) {
      for (int j = -28; j <= 28; j++) {
        final dot = center + Offset(i + j * .26, j - i * .26) * pitch;
        final fade = 1 - (((dot - center).distance / w - .36).abs() / .21);
        if (fade < .2 || !area.contains(dot)) continue;
        dots.color = light.withValues(alpha: fade * .26);
        canvas.drawCircle(dot, fade * pitch * .18, dots);
      }
    }
    glow(.53, .398, .39, blue.last, .96);
    glow(.53, .398, .30, light, .99);

    for (final sign in [-1.0, 1.0]) {
      final edge = sign < 0 ? blue.last : purple.last;
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..shader = LinearGradient(
          colors: [
            edge.withValues(alpha: 0),
            edge.withValues(alpha: .92),
            light.withValues(alpha: .9),
            edge.withValues(alpha: .55),
            edge.withValues(alpha: 0)
          ],
          stops: const [0, .27, .41, .64, 1],
        ).createShader(area);
      for (int i = 0; i < 3; i++) {
        final path = _LightArc(Size(w, h), sign, i).path;
        canvas.drawPath(path, arc..strokeWidth = i == 0 ? 2.2 : .74);
      }
    }
    for (int i = 0; i < 128; i++) {
      final pt = Offset(
          w * random.nextDouble(), h * (.106 + .6 * random.nextDouble()));
      final strength = random.nextDouble();
      dots.color =
          (i % 3 == 0 ? gold[1] : light).withValues(alpha: .3 + .7 * strength);
      canvas.drawCircle(pt, strength * 1.16, dots);
    }
    if (!moving) _stars(canvas, theme, w, h, poster: poster);
    const pieces = [
      (.054, .284),
      (.918, .199),
      (.30, .207),
      (.131, .14),
      (.74, .207),
      (.715, .678),
      (.948, .603),
      (.337, .696),
      (.037, .641)
    ];
    final fold = Path()
      ..moveTo(-4, -8)
      ..quadraticBezierTo(-2, -1, -5, 7)
      ..lineTo(3, 6)
      ..quadraticBezierTo(6, -2, 4, -9)
      ..close();
    for (final (i, (x, y)) in pieces.indexed) {
      final scale = const [1.15, .81, .56][i % 3] * w / 360;
      final ramp = switch (i % 4) { 1 => blue, 2 => purple, _ => gold };
      canvas.save();
      canvas.translate(w * x, h * y);
      canvas.rotate((i.isEven ? 1 : -1) * (.3 + random.nextDouble() * .89));
      canvas.scale(scale);
      canvas.drawPath(
          fold,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomLeft,
              colors: [
                ramp.last,
                ramp[2],
                ramp == gold ? gold[1] : light,
                ramp[2],
                ramp.last
              ],
              stops: const [0, .32, .5, .67, 1],
            ).createShader(fold.getBounds()));
      canvas.restore();
    }
    if (!poster && !moving) _shadeHeader(canvas, theme, w, topInset);
    canvas.restore();
  }

  @override
  bool shouldRepaint(BingoEclatPainter old) =>
      moving != old.moving ||
      poster != old.poster ||
      topInset != old.topInset ||
      theme.runtimeType != old.theme.runtimeType;
}

/// Only this transparent layer repaints on a progress tick. All periods divide
/// one story, so moving from the last frame to the first keeps the same light.
class BingoStoryLights extends CustomPainter {
  BingoStoryLights(this.theme, this.progress, {required this.topInset})
      : super(repaint: progress);

  final FlutterFlowTheme theme;
  final Animation<double> progress;
  final double topInset;

  // Three identical sectors turn through 120 degrees per story. Build the path
  // once in unit coordinates and rotate the canvas, not the painted backdrop.
  static final _rays = _burst();
  static Path _burst() {
    final rays = Path();
    const step = 2 * math.pi / 36;
    for (var i = 0; i < 36; i++) {
      final angle = (i + .25) * step;
      final width = const [.24, .60, .16, .44, .32, .68][i % 6] * step;
      final left = Offset.fromDirection(angle);
      final right = Offset.fromDirection(angle + width);
      rays
        ..moveTo(0, 0)
        ..lineTo(left.dx, left.dy)
        ..lineTo(right.dx, right.dy)
        ..close();
    }
    return rays;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final home = theme.designToken.home;
    final phase = progress.value % 1.0;
    final angle = phase * 2 * math.pi;
    final light = theme.onDecorative;
    final center = Offset(w * .53, h * .398);
    final radius = math.min(w * .78, h * .36);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle / 3);
    canvas.scale(radius);
    canvas.drawPath(
        _rays,
        Paint()
          ..shader = RadialGradient(
            colors: [
              for (final alpha in const [.10, .32, .23, 0.0])
                light.withValues(alpha: alpha)
            ],
            stops: const [0, .38, .62, 1],
          ).createShader(const Rect.fromLTWH(-1, -1, 2, 2)));
    canvas.restore();

    // Two wide moving pools of light give the rays a slower change of colour.
    final orbit = Offset.fromDirection(angle * 2 - 1.15, radius * .55);
    _bloom(canvas, center + orbit, radius * .47, home.bluePrism.last, .40);
    _bloom(canvas, center - orbit, radius * .52, home.purplePrism.last, .34);
    _stars(canvas, theme, w, h, poster: false, phase: phase);
    _traceArc(canvas, size, phase, light, home.bluePrism.last);
    _shadeHeader(canvas, theme, w, topInset);
    canvas.restore();
  }

  // Follow the outer blue arc with one short-lived reflection. Avoid measuring
  // or extracting a path every frame by evaluating its cubic directly.
  void _traceArc(
      Canvas canvas, Size size, double phase, Color light, Color tint) {
    final t = (phase * 3 + .12) % 1;
    if (t > .64) return;
    final u = t / .64;
    final tail = math.max(0.0, u - .15);

    final arc = _LightArc(size, -1, 0);
    final start = arc.at(tail), end = arc.at(u);
    final headerBottom =
        topInset + kMinInteractiveDimension + theme.designToken.spacing.md;
    final clearance = ((end.dy - headerBottom) / theme.designToken.spacing.md)
        .clamp(0.0, 1.0);
    final strength = math.sin(math.pi * u) * clearance;
    if (strength < .01 || (end - start).distance < 1) return;
    final path = Path()..moveTo(start.dx, start.dy);
    for (int i = 1; i <= 9; i++) {
      final p = arc.at(tail + (u - tail) * i / 9);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..shader = LinearGradient(colors: [
            light.withValues(alpha: 0),
            light.withValues(alpha: strength)
          ]).createShader(Rect.fromPoints(start, end)));
    _sparkle(canvas, end, size.width * .026 * strength, tint, light,
        alpha: strength, rotation: u * math.pi);
  }

  @override
  bool shouldRepaint(BingoStoryLights old) =>
      progress != old.progress ||
      topInset != old.topInset ||
      theme.runtimeType != old.theme.runtimeType;
}

// The highlight follows the very same cubic used by the fixed artwork.
class _LightArc {
  _LightArc(Size size, double sign, int index)
      : a = Offset(-.16 * size.width,
            size.height * (.419 + sign * (.12 + index * .009))),
        b = Offset(.22 * size.width, size.height * (.42 + sign * .33)),
        c = Offset(.86 * size.width,
            size.height * (.32 + sign * (.235 + index * .024))),
        d = Offset(1.1 * size.width, size.height * (.257 + sign * .11));

  final Offset a, b, c, d;

  Path get path => Path()
    ..moveTo(a.dx, a.dy)
    ..cubicTo(b.dx, b.dy, c.dx, c.dy, d.dx, d.dy);

  Offset at(double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * u * u * t) +
        c * (3 * u * t * t) +
        d * (t * t * t);
  }
}

// Draw last, above moving rays, so the timestamp keeps a dark background.
void _shadeHeader(
    Canvas canvas, FlutterFlowTheme theme, double width, double topInset) {
  final ink = theme.designToken.background.home;
  final spacing = theme.designToken.spacing;
  final header = Rect.fromLTWH(0, 0, width,
      topInset + kMinInteractiveDimension + spacing.md + spacing.lg);
  canvas.drawRect(
      header,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ink.withValues(alpha: .22),
            ink.withValues(alpha: .72),
            ink.withValues(alpha: 0)
          ],
          stops: const [0, .72, 1],
        ).createShader(header));
}

void _stars(Canvas canvas, FlutterFlowTheme theme, double w, double h,
    {required bool poster, double? phase}) {
  final home = theme.designToken.home;
  final blue = home.bluePrism, purple = home.purplePrism, gold = home.foil;
  final light = theme.onDecorative;
  final stars = [
    (.093, .202, 7.0, blue.last),
    (.273, poster ? .18 : .161, 3.4, purple[2]),
    (.802, poster ? .18 : .158, 9.7, purple.last),
    (.843, poster ? .187 : .165, 3.0, gold[2]),
    (.42, .208, 4.0, purple.last),
    (.957, .295, 8.0, gold[2]),
    (.159, .672, 8.0, gold[2]),
    (.20, .687, 3.0, purple.last),
    (.751, .625, 8.5, blue.last),
    (.903, .665, 3.0, purple[2]),
    (.537, poster ? .638 : .66, 4.8, gold[2])
  ];
  for (final (i, (x, y, r, tint)) in stars.indexed) {
    final point = Offset(x * w, y * h);
    final radius = r * w / 360;
    if (phase == null) {
      _sparkle(canvas, point, radius, tint, light);
      continue;
    }
    // Stagger the peaks so that one or two stars lead at a time.
    final angle = 2 * math.pi * (phase * (5 + i % 4) + i * .382);
    final wave = .5 + .5 * math.cos(angle);
    final peak = wave * wave * wave;
    final amplitude = .36 + 1.22 * peak;
    final alpha = .32 + .68 * wave;
    _sparkle(canvas, point, radius * amplitude, tint, light,
        alpha: alpha, rotation: .17 + math.sin(angle) * .48);
  }
}

void _bloom(
    Canvas canvas, Offset center, double radius, Color color, double opacity) {
  final rect = Rect.fromCircle(center: center, radius: radius);
  canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * .56),
            color.withValues(alpha: 0)
          ],
          stops: const [0, .44, 1],
        ).createShader(rect));
}

void _sparkle(
    Canvas canvas, Offset point, double radius, Color tint, Color light,
    {double alpha = 1, double rotation = .17}) {
  _bloom(canvas, point, radius * 2, tint, .44 * alpha);
  _bloom(canvas, point, radius * .87, light, .77 * alpha);
  canvas.save();
  canvas.translate(point.dx, point.dy);
  canvas.rotate(rotation);
  canvas.scale(radius);
  canvas.drawPath(_starPath, Paint()..color = light.withValues(alpha: alpha));
  canvas.restore();
}

final _starPath = Path()
  ..moveTo(0, -1)
  ..quadraticBezierTo(.08, -.08, .78, 0)
  ..quadraticBezierTo(.08, .08, 0, 1)
  ..quadraticBezierTo(-.08, .08, -.78, 0)
  ..quadraticBezierTo(-.08, -.08, 0, -1);

/// Specular highlights registered to the illustrated gold rim, outside the ink.
class BingoTicketGlints extends CustomPainter {
  const BingoTicketGlints(this.theme);
  final FlutterFlowTheme theme;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    for (final (x, y, r) in const [
      (.113, .502, .036),
      (.747, .787, .030),
      (.845, .404, .025)
    ]) {
      _sparkle(canvas, Offset(x * w, y * w), r * w,
          theme.designToken.vip.goldLight, theme.onDecorative);
    }
  }

  @override
  bool shouldRepaint(BingoTicketGlints old) => theme != old.theme;
}
