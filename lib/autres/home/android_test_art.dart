import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/components/eclat_entrance.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/startup_images.dart';

/// A perspective handset with the original app icon on its glass front.
class AndroidTestArt extends StatefulWidget {
  const AndroidTestArt({super.key});

  @override
  State<AndroidTestArt> createState() => _AndroidTestArtState();
}

class _AndroidTestArtState extends State<AndroidTestArt>
    with SingleTickerProviderStateMixin {
  late final _motion =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));
  final _numbers = <TextPainter>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 0;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
    if (_numbers.isEmpty) {
      final theme = FlutterFlowTheme.of(context);
      for (final number in ['7', '21', '13', '45']) {
        _numbers.add(TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
              text: number,
              style: theme.designToken.bingo
                  .numeral(number.length == 1 ? 30 : 23)
                  .copyWith(color: theme.onPrimary, shadows: const [])),
        )..layout());
      }
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    for (final number in _numbers) {
      number.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: EclatEntrance(
          child: AspectRatio(
            aspectRatio: 320 / 212,
            child: FittedBox(
              child: SizedBox(
                width: 320,
                height: 212,
                child: AnimatedBuilder(
                  animation: _motion,
                  child: const Image(
                      image: StartupImages.logo,
                      width: 76,
                      height: 76,
                      filterQuality: FilterQuality.medium),
                  builder: (context, logo) {
                    final t = _motion.value * 2 * math.pi;
                    final pose = Matrix4.identity()
                      ..translateByDouble(0, -3 + 5 * math.sin(t * 2), 0, 1)
                      ..setEntry(3, 2, -1 / 470)
                      ..rotateZ(.14 + .07 * math.sin(t))
                      ..rotateY(-.30 - .32 * math.cos(t))
                      ..rotateX(.12 * math.sin(t * 2 + .4));
                    return CustomPaint(
                      painter: _PlayScene(theme, pose, t, _numbers),
                      child: Center(
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.copy(pose)
                            ..translateByDouble(0, -6, 0, 1),
                          child: logo,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayScene extends CustomPainter {
  _PlayScene(this.theme, this.pose, this.t, this.numbers);

  final FlutterFlowTheme theme;
  final Matrix4 pose;
  final double t;
  final List<TextPainter> numbers;
  late final home = theme.designToken.home;
  late final blue = home.bluePrism;
  late final gold = home.foil;
  late final white = theme.onDecorative;
  late final ink = theme.onPrimary;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.save();
    canvas.scale(1.5, 1);
    const halo = Rect.fromLTRB(-106, -106, 106, 106);
    canvas.drawCircle(
        Offset.zero,
        106,
        Paint()
          ..shader = RadialGradient(
            colors: [blue.last, blue[2], blue[1].withValues(alpha: 0)],
            stops: const [0, .47, 1],
          ).createShader(halo));
    canvas.restore();
    for (var i = 0; i < 32; i++) {
      final a = i * 2.4;
      final p = Offset(139 * math.cos(a), 87 * math.sin(a * 4));
      final pulse = .55 + .45 * math.cos(2 * t + a);
      if (i % 5 == 0) {
        _spark(canvas, p, 2 + 4 * pulse);
      } else {
        canvas.drawCircle(p, .6 + pulse,
            Paint()..color = white.withValues(alpha: .76 * pulse));
      }
    }
    _orbit(canvas, front: false);
    _ball(canvas, 2, 3.90, 19, home.purplePrism.last);
    _ball(canvas, 3, .54, 13, gold[3]);
    _phone(canvas);
    _orbit(canvas, front: true);
    _ball(canvas, 0, 2.55, 23, gold[3]);
    _ball(canvas, 1, -.50, 26, blue[2]);
    canvas.restore();
  }

  void _spark(Canvas canvas, Offset p, double r) {
    final star = Path()
      ..moveTo(0, -r)
      ..quadraticBezierTo(0, 0, r * .72, 0)
      ..quadraticBezierTo(0, 0, 0, r)
      ..quadraticBezierTo(0, 0, -r * .72, 0)
      ..quadraticBezierTo(0, 0, 0, -r);
    canvas.drawPath(star.shift(p), Paint()..color = white);
  }

  // Draw the near and far halves separately so the phone occludes the back.
  void _orbit(Canvas canvas, {required bool front}) {
    canvas.save();
    canvas.rotate(-.26 + .05 * math.sin(t));
    for (final i in [0, 1]) {
      final ring = Rect.fromCenter(
          center: Offset.zero, width: 270 - 12.0 * i, height: 139 - 9.0 * i);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = i == 0 ? 1.4 : .7
        ..shader = LinearGradient(colors: [
          blue.last.withValues(alpha: .2),
          blue.last,
          white,
          gold[1],
          gold[2].withValues(alpha: .1)
        ]).createShader(ring);
      canvas.drawArc(ring, front ? 0 : math.pi, math.pi, false, paint);
    }
    final phase = (t + .9) % (2 * math.pi);
    if (front == (phase < math.pi)) {
      _spark(canvas, Offset(135 * math.cos(phase), 69.5 * math.sin(phase)), 6);
    }
    canvas.restore();
  }

  void _phone(Canvas canvas) {
    const body = Rect.fromLTRB(-45, -86, 45, 86);
    final edge = RRect.fromRectAndRadius(body, const Radius.circular(16));
    final metal = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          gold[3],
          white,
          gold[2],
          theme.designToken.vip.goldShade,
          gold[1],
          gold[3],
          white
        ],
      ).createShader(body);
    // Each cross section projects at its own depth, including the rear lip.
    for (int z = -10; z <= 0; z++) {
      canvas.save();
      canvas.transform((Matrix4.copy(pose)
            ..translateByDouble(0, 0, z.toDouble(), 1))
          .storage);
      canvas.drawRRect(
          edge,
          z == -10 || z == -2
              ? (Paint()..color = theme.designToken.vip.goldShade)
              : metal);
      if (z == -6) {
        for (final y in [-48.0, -12.0]) {
          final button = RRect.fromRectAndRadius(
              Rect.fromLTWH(43, y, 4, y < -20 ? 29 : 16),
              const Radius.circular(1.8));
          canvas.drawRRect(
              button, Paint()..color = theme.designToken.vip.goldShade);
          canvas.drawRRect(button.deflate(.7), Paint()..color = gold[1]);
        }
      }
      canvas.restore();
    }
    canvas.save();
    canvas.transform(pose.storage);
    canvas.drawRRect(edge.deflate(1.5), Paint()..color = ink);
    final screen = edge.deflate(4);
    canvas.clipRRect(screen);
    canvas.drawRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [blue[0], blue[2], blue[1], blue[0]],
          ).createShader(body));
    final shine = math.sin(t) * 105;
    canvas.drawRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              white.withValues(alpha: 0),
              white.withValues(alpha: .24),
              white.withValues(alpha: 0)
            ],
            stops: const [.32, .46, .50],
          ).createShader(body.shift(Offset(0, shine))));
    canvas.drawCircle(const Offset(0, -75), 3, Paint()..color = ink);
    canvas.drawCircle(const Offset(1, -76), 1, Paint()..color = home.edge);
    final arrow = Paint()
      ..color = gold[1]
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3;
    final y = 52 + 3 * math.sin(3 * t);
    canvas.drawPath(
        Path()
          ..moveTo(0, y - 14)
          ..lineTo(0, y)
          ..moveTo(-6, y - 6)
          ..lineTo(0, y)
          ..lineTo(6, y - 6)
          ..moveTo(-9, 60)
          ..lineTo(9, 60),
        arrow);
    canvas.restore();
  }

  void _ball(Canvas canvas, int i, double angle, double radius, Color hue) {
    final a = angle + .23 * math.sin(t + i * 1.7);
    final depth = math.sin(a);
    final scale = 420 / (420 - 110 * depth);
    canvas.save();
    canvas.translate(114 * math.cos(a) * scale,
        68 * depth * scale + 4 * math.sin(2 * t + i));
    canvas.scale(radius * scale / 32);
    const sphere = Rect.fromLTRB(-32, -32, 32, 32);
    final shade = Color.lerp(hue, ink, .58)!;
    canvas.drawCircle(
        Offset.zero,
        32,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.34, -.4),
            radius: .76,
            colors: [Color.lerp(hue, white, .70)!, hue, shade, hue],
            stops: const [0, .43, .84, 1],
          ).createShader(sphere));
    canvas.drawOval(const Rect.fromLTWH(-15, -27, 13, 5),
        Paint()..color = white.withValues(alpha: .78));
    canvas.rotate(.32 * math.sin(t * 2 + i) - .2);
    canvas.translate(-6 * math.cos(a), 1);
    canvas.drawCircle(Offset.zero, 19, Paint()..color = shade);
    canvas.drawCircle(Offset.zero, 17.8, Paint()..color = white);
    final number = numbers[i];
    number.paint(canvas, Offset(-number.width / 2, -number.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlayScene old) => t != old.t || theme != old.theme;
}
