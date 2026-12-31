import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/services/startup_images.dart';

/// Run once from the first decoded frame, then hold the final logo if needed.
class LaunchLogo extends StatefulWidget {
  const LaunchLogo({super.key, this.reduceMotion = false, this.onFinished});

  static const duration = Duration(seconds: 1);
  final bool reduceMotion;
  final VoidCallback? onFinished;

  @override
  State<LaunchLogo> createState() => _LaunchLogoState();
}

class _LaunchLogoState extends State<LaunchLogo>
    with SingleTickerProviderStateMixin {
  late final _progress =
      AnimationController(vsync: this, duration: LaunchLogo.duration);
  ImageStream? _stream;
  ImageInfo? _logo;
  Timer? _loadLimit;
  bool _failed = false;
  late final _listener = ImageStreamListener(
    (info, _) {
      _loadLimit?.cancel();
      _logo?.dispose();
      setState(() => _logo = info);
      if (!_progress.isCompleted && !_progress.isAnimating) {
        _progress.forward().then((_) {
          if (mounted) widget.onFinished?.call();
        });
      }
    },
    onError: (_, __) => _unavailable(),
  );

  void _unavailable() {
    _loadLimit?.cancel();
    _stream?.removeListener(_listener);
    setState(() => _failed = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFinished?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.reduceMotion || MediaQuery.disableAnimationsOf(context)) {
      _progress.value = 1;
    }
    if (_stream == null) {
      _stream =
          StartupImages.logo.resolve(createLocalImageConfiguration(context));
      _stream!.addListener(_listener);
      // A stalled web asset must never strand an otherwise ready app.
      if (_logo == null && !_failed) {
        _loadLimit = Timer(LaunchLogo.duration, _unavailable);
      }
    }
  }

  @override
  void dispose() {
    _loadLimit?.cancel();
    _stream?.removeListener(_listener);
    _logo?.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final side = math.min(MediaQuery.sizeOf(context).shortestSide, 480.0);
    return DecoratedBox(
      decoration:
          BoxDecoration(gradient: theme.designToken.background.homeGradient),
      child: Center(
        child: RepaintBoundary(
          key: const ValueKey('launch-logo'),
          child: _failed
              ? Text(
                  FFLocalizations(
                          WidgetsBinding.instance.platformDispatcher.locale)
                      .getText('loh576na'),
                  textDirection: TextDirection.ltr,
                  style: theme.headlineMedium.copyWith(color: theme.primary),
                )
              : CustomPaint(
                  size: Size.square(side),
                  painter: _LogoPainter(_progress, _logo?.image, theme),
                ),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.progress, this.image, this.theme)
      : super(repaint: progress);

  final Animation<double> progress;
  final ui.Image? image;
  final FlutterFlowTheme theme;
  // The canvas is normalized to 400 units, so the halo is identical on
  // every frame. Only the trails and the moving artwork need new geometry.
  late final _blue = theme.designToken.home.bluePrism;
  late final _halo = RadialGradient(
    colors: [
      _blue[2],
      _blue[1].withValues(alpha: .52),
      _blue[0].withValues(alpha: 0),
    ],
    stops: const [0, .46, 1],
  ).createShader(const Rect.fromLTWH(-200, -200, 400, 400));

  // Inset the crops on the 1024px source where the next ball overlaps.
  static const _balls = [
    (Offset(328, 231), 82.0),
    (Offset(508, 278), 86.0),
    (Offset(693, 229), 94.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;
    final gold = theme.designToken.vip.goldLight;
    final join =
        const Interval(.21, .59, curve: Curves.easeInOutCubic).transform(t);
    final reveal = const Interval(.39, .63, curve: Curves.easeOut).transform(t);
    final settle =
        const Interval(.42, .94, curve: Curves.easeOutBack).transform(t);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 400);

    final paint = Paint()..shader = _halo;
    canvas.drawCircle(Offset.zero, 200, paint);
    paint.shader = null;

    // Gold trails converge behind the artwork. At rest only the halo remains.
    final light =
        1 - const Interval(.61, 1, curve: Curves.easeInOut).transform(t);
    if (light > 0) {
      canvas.save();
      canvas.rotate(-.38);
      final orbit = Rect.fromCenter(
          center: Offset.zero,
          width: 300 + 44 * reveal,
          height: 147 + 79 * reveal);
      final angle = -3.1 + 4.4 * Curves.easeOutCubic.transform(t);
      for (final phase in [angle, angle + math.pi]) {
        final tip = Offset(orbit.width * .5 * math.cos(phase),
            orbit.height * .5 * math.sin(phase));
        paint
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.6
          ..shader = LinearGradient(
                  colors: [
                theme.primary.withValues(alpha: 0),
                theme.primary.withValues(alpha: light),
                gold.withValues(alpha: light),
              ],
                  begin: Alignment(-tip.dx / 180, -tip.dy / 120),
                  end: Alignment(tip.dx / 180, tip.dy / 120))
              .createShader(orbit);
        canvas.drawArc(orbit, phase - 2.45, 2.45, false, paint);
        paint
          ..strokeWidth = .65
          ..shader = null
          ..color = _blue.last.withValues(alpha: light * .55);
        canvas.drawArc(orbit.inflate(7), phase - 2, 1.74, false, paint);
        paint
          ..style = PaintingStyle.fill
          ..color = gold.withValues(alpha: light);
        canvas.drawCircle(tip, 2.8, paint);
      }
      canvas.restore();
      if (reveal > 0) {
        final burst =
            const Interval(.39, .98, curve: Curves.easeOut).transform(t);
        paint
          ..strokeWidth = 1.7
          ..color = gold.withValues(alpha: math.sin(math.pi * burst) * .84);
        for (var i = 0; i < 16; i++) {
          final direction = Offset.fromDirection(i * math.pi / 8 + .12);
          final distance = 90 + burst * (i.isEven ? 71 : 49);
          canvas.drawLine(direction * distance,
              direction * (distance + 12 * (1 - burst)), paint);
        }
      }
    }

    final logo = image;
    if (logo != null) {
      final source =
          Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble());
      final width = 208 * (.78 + .22 * settle);
      final tile = Rect.fromCenter(
          center: Offset(0, 16 * (1 - settle)), width: width, height: width);
      final ink = Paint()..filterQuality = FilterQuality.medium;
      if (reveal > 0) {
        ink.color = theme.onDecorative.withValues(alpha: reveal);
        canvas.drawImageRect(logo, source, tile, ink);
      }
      if (join < 1) {
        ink.color = theme.onDecorative.withValues(alpha: 1 - reveal);
        final approach =
            Curves.easeOutCubic.transform((t / .32).clamp(0.0, 1.0));
        for (var i = 0; i < _balls.length; i++) {
          final (centre, cropRadius) = _balls[i];
          final x = i - 1.0;
          final start = Offset(x * 77, i == 1 ? 20 : -16);
          final spread = Offset(x * 35, i == 1 ? 54 : -64 * x);
          final end = tile.topLeft + centre * (width / 1024);
          final p = Offset.lerp(start + spread * (1 - approach), end, join)!;
          final radius = (36 + 6 * approach) * (1 - join) +
              width * cropRadius / 1024 * join;
          final crop = Rect.fromCircle(
              center: centre * (logo.width / 1024),
              radius: cropRadius * logo.width / 1024);
          final bounds = Rect.fromCircle(center: p, radius: radius);
          canvas.save();
          canvas.clipRRect(
              RRect.fromRectAndRadius(bounds, Radius.circular(radius)));
          canvas.drawImageRect(logo, crop, bounds, ink);
          canvas.restore();
        }
      }
      final glint = math.sin(math.pi * const Interval(.55, 1).transform(t));
      if (glint > .001) {
        final point = tile.topRight + const Offset(-17, 17);
        paint
          ..style = PaintingStyle.fill
          ..color = theme.onDecorative.withValues(alpha: glint);
        final r = 15 * glint;
        canvas.save();
        canvas.translate(point.dx, point.dy);
        final star = Path()
          ..moveTo(0, -r)
          ..quadraticBezierTo(0, 0, r, 0)
          ..quadraticBezierTo(0, 0, 0, r)
          ..quadraticBezierTo(0, 0, -r, 0)
          ..quadraticBezierTo(0, 0, 0, -r);
        canvas.drawPath(star, paint);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.image != image || old.progress != progress || old.theme != theme;
}
