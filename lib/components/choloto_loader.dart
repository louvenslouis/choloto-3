import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';

/// Indeterminate file transfer. The caller owns the wait and removes the
/// indicator as soon as the file is ready or the operation fails.
class CholotoLoader extends StatefulWidget {
  const CholotoLoader({super.key, this.width = 168, this.onPrimary = false});

  final double width;
  final bool onPrimary;

  static const period = Duration(seconds: 6);

  @override
  State<CholotoLoader> createState() => _CholotoLoaderState();
}

class _CholotoLoaderState extends State<CholotoLoader>
    with SingleTickerProviderStateMixin {
  late final _cycle =
      AnimationController(vsync: this, duration: CholotoLoader.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _cycle.reset();
    } else if (!_cycle.isAnimating) {
      _cycle.repeat();
    }
  }

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Semantics(
      label: FFLocalizations.of(context).getVariableText(
        frText: 'Chargement',
        enText: 'Loading',
        crText: 'Ap chaje',
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.width, widget.width * _Balls.aspectHeight),
          painter: _Balls(
              _cycle, widget.onPrimary ? theme.onPrimary : theme.primary),
        ),
      ),
    );
  }
}

class _Balls extends CustomPainter {
  _Balls(this.cycle, this.ink) : super(repaint: cycle);

  final Animation<double> cycle;
  final Color ink;

  static const aspectHeight = 580 / 960;
  static const _radius = 78.0;

  // Cut the letterforms from Logo_Choloto_509.png out of each disc. Keeping
  // the original tilt and transparent counters works on both gold and dark.
  static Path _disc() => Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(Rect.fromCircle(center: Offset.zero, radius: _radius));

  static final _o = _disc()
    ..addOval(const Rect.fromLTRB(-44, -43, 44, 43))
    ..addOval(const Rect.fromLTRB(-15, -17, 15, 17));

  static final _balls = [
    _disc()
      ..moveTo(22, -41)
      ..lineTo(22, -13)
      ..cubicTo(-16, -24, -17, 38, 35, 1)
      ..lineTo(40, 27)
      ..cubicTo(18, 52, -36, 46, -39, 4)
      ..cubicTo(-41, -27, -10, -47, 22, -41)
      ..close(),
    _disc()
      ..moveTo(-35, -44)
      ..lineTo(-5, -40)
      ..lineTo(-8, -8)
      ..lineTo(9, -6)
      ..lineTo(12, -38)
      ..lineTo(43, -34)
      ..lineTo(35, 44)
      ..lineTo(5, 41)
      ..lineTo(8, 10)
      ..lineTo(-10, 8)
      ..lineTo(-13, 39)
      ..lineTo(-43, 35)
      ..close(),
    _o,
    _disc()
      ..moveTo(-38, -39)
      ..lineTo(-6, -43)
      ..lineTo(0, 12)
      ..lineTo(34, 8)
      ..lineTo(37, 35)
      ..lineTo(-29, 42)
      ..close(),
    _o,
    _disc()
      ..moveTo(-42, -36)
      ..lineTo(38, -43)
      ..lineTo(40, -15)
      ..lineTo(16, -13)
      ..lineTo(21, 40)
      ..lineTo(-11, 43)
      ..lineTo(-16, -10)
      ..lineTo(-40, -8)
      ..close(),
    _o,
  ];

  // Two staggered rows on an equilateral grid. Each CHO ball nests
  // halfway between a different pair of LOTO balls.
  static const _home = [
    Offset(-180, -78),
    Offset(0, -78),
    Offset(180, -78),
    Offset(-270, 78),
    Offset(-90, 78),
    Offset(90, 78),
    Offset(270, 78),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final width = math.min(size.width, size.height / aspectHeight);
    final paint = Paint()..color = ink;
    // Five beats. Small controls repeat just the first one.
    final time = cycle.value * 5;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (width < 64) {
      // Retain the pyramid even when the details would be too fine to read.
      canvas.scale(width / 760);
      _wave(canvas, paint, time % 1, compact: true, dots: width < 40);
    } else {
      canvas.scale(width / 960);
      if (time < 1) {
        _wave(canvas, paint, time);
      } else if (time < 3.7) {
        _juggle(canvas, paint, time - 1);
      } else {
        _wave(canvas, paint, time - 3.7, finale: true);
        if (time > 4.35 && time < 4.85) {
          _sparkles(canvas, paint, (time - 4.35) * 2);
        }
      }
    }
    canvas.restore();
  }

  void _wave(Canvas canvas, Paint paint, double time,
      {bool compact = false, bool dots = false, bool finale = false}) {
    for (var i = 0; i < _balls.length; i++) {
      final home = _home[i];
      final direction = home.dy.sign;
      final distance = home.dx.abs() / 180;
      // The rows open away from each other, then land in their own slots.
      final t = finale ? (time - distance * .1) / .65 : (time - i * .08) * 2;
      final flight = ((t - .14) / .64).clamp(0.0, 1.0);
      final lift = 4 * flight * (1 - flight);
      final contact = t < .14 ? t / .14 : (t - .78) / .22;
      final squash =
          contact > 0 && contact < 1 ? .12 * math.sin(math.pi * contact) : 0.0;
      final height = finale ? 126 - 46 * distance : (compact ? 56 : 96);
      final y = home.dy + direction * (height * lift - _radius * squash);
      canvas.save();
      canvas.translate(home.dx, y);
      canvas.scale(1 + squash * .65, 1 - squash);
      if (dots) {
        canvas.drawCircle(Offset.zero, _radius, paint);
      } else {
        final spin = finale ? Curves.easeInOut.transform(flight) : 0.0;
        canvas.rotate(finale
            ? direction * 2 * math.pi * spin
            : (i.isOdd ? .16 : -.16) * lift);
        canvas.drawPath(_balls[i], paint);
      }
      canvas.restore();
    }
  }

  // Equal spacing on the figure eight keeps the two streams alternating
  // through its centre. Assign each row to the nearest half of the path.
  static const _slots = [4, 3, 0, 5, 6, 2, 1];
  static Offset _position(double angle) =>
      Offset(390 * math.sin(angle), -195 * math.sin(2 * angle));

  void _juggle(Canvas canvas, Paint paint, double time) {
    final open = Curves.easeInOut.transform((time / .32).clamp(0.0, 1.0));
    final close =
        Curves.easeInOut.transform(((time - 2.32) / .32).clamp(0.0, 1.0));
    final spread = open - close;
    final turn = const Cubic(.12, 0, .88, 1)
        .transform(((time - .32) / 2).clamp(0.0, 1.0));
    for (var i = 0; i < _balls.length; i++) {
      final angle = 2 * math.pi * (turn + (_slots[i] + .75) / 7);
      final centre = Offset.lerp(_home[i], _position(angle), spread)!;
      final depth = 1 - .09 * spread * (1 - math.cos(angle));
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.scale(depth);
      canvas.rotate(.28 * spread * math.cos(angle * 2));
      canvas.drawPath(_balls[i], paint);
      canvas.restore();
    }
  }

  static final _star = Path()
    ..moveTo(0, -1)
    ..quadraticBezierTo(0, 0, 1, 0)
    ..quadraticBezierTo(0, 0, 0, 1)
    ..quadraticBezierTo(0, 0, -1, 0)
    ..quadraticBezierTo(0, 0, 0, -1);

  void _sparkles(Canvas canvas, Paint paint, double time) {
    for (final side in [-1, 1]) {
      for (final (x, y, radius) in const [
        (332, -102, 42),
        (398, -46, 22),
        (405, 88, 26)
      ]) {
        canvas.save();
        canvas.translate(side * x.toDouble(), y * (1 + time * .68));
        canvas.scale(radius * math.sin(math.pi * time));
        canvas.drawPath(_star, paint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Balls old) => old.cycle != cycle || old.ink != ink;
}
