import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import 'bingo_eclat_painter.dart';

const _directory = 'assets/images/bingo';

// Paint back to front. Coordinates and diameters are fractions of the square
// poster; the letter index determines when each ball leaves the ground.
const _balls = [
  (letter: 'n', index: 2, center: Offset(.505, .205), diameter: .306),
  (letter: 'o', index: 4, center: Offset(.905, .233), diameter: .345),
  (letter: 'i', index: 1, center: Offset(.314, .267), diameter: .304),
  (letter: 'g', index: 3, center: Offset(.698, .266), diameter: .296),
  (letter: 'b', index: 0, center: Offset(.093, .308), diameter: .372),
];

class BingoStoryBackdrop extends StatelessWidget {
  const BingoStoryBackdrop({super.key, this.poster = false, this.progress});

  final bool poster;
  final Animation<double>? progress;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final topInset = poster ? 0.0 : MediaQuery.paddingOf(context).top;
    final clock = progress;
    final moving = !poster &&
        clock != null &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) &&
        TickerMode.valuesOf(context).enabled;
    final base = RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        painter: BingoEclatPainter(theme,
            poster: poster, topInset: topInset, moving: moving),
      ),
    );
    if (!moving) return base;
    return Stack(fit: StackFit.expand, children: [
      base,
      RepaintBoundary(
          child: CustomPaint(
        willChange: true,
        painter: BingoStoryLights(theme, clock, topInset: topInset),
      )),
    ]);
  }
}

class BingoBallBackdrop extends StatelessWidget {
  const BingoBallBackdrop({super.key, required this.animation});

  final Animation<double> animation;

  static final _images = {
    for (final ball in _balls)
      ball.letter: AssetImage('$_directory/story_ball_${ball.letter}.webp'),
  };

  static Future<void> preload(BuildContext context) => Future.wait([
        for (final image in _images.values) precacheImage(image, context),
      ]);

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final shadow = theme.designToken.shadow.ball(96).copyWith(
          color: theme.onPrimary.withValues(alpha: .26),
        );
    return IgnorePointer(
      child: RepaintBoundary(
        child: Flow(
          delegate: _BallWave(animation),
          children: [
            for (final ball in _balls)
              DecoratedBox(
                decoration:
                    BoxDecoration(shape: BoxShape.circle, boxShadow: [shadow]),
                child: Image(
                    image: _images[ball.letter]!, excludeFromSemantics: true),
              ),
          ],
        ),
      ),
    );
  }
}

/// Each ball and its shadow have their own retained layer. Only their
/// transforms change during a wave; the backdrop and the ticket stay still.
class _BallWave extends FlowDelegate {
  _BallWave(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(
          Size.square(constraints.biggest.shortestSide * _balls[i].diameter));

  @override
  void paintChildren(FlowPaintingContext context) {
    final side = context.size.shortestSide;
    final width = context.size.width;
    final top = (context.size.height - side) / 2;
    final headroom = math.min(top, side * .028);
    for (var i = 0; i < _balls.length; i++) {
      final ball = _balls[i];
      final t = ((animation.value - ball.index * .095) / .62).clamp(0.0, 1.0);
      final hop = t < .68
          ? math.sin(math.pi * t / .68)
          : .24 * math.sin(math.pi * (t - .68) / .32);
      final radius = side * ball.diameter / 2;
      // Use the headroom of a tall screen for the crest of the wave. Give
      // the gold rim more breathing room on the square, stationary print.
      final rise = switch (ball.index) {
        2 => math.max(headroom, side * .024 * (1 - hop)),
        4 => side * .009,
        _ => side * .016 - headroom * .5,
      };
      // Pin the two cropped balls to the edges, including on short phones.
      final x = switch (ball.index) {
        0 => side * ball.center.dx,
        4 => width - side * (1 - ball.center.dx),
        _ => width * ball.center.dx,
      };
      context.paintChild(i,
          transform: Matrix4.translationValues(
            x,
            top + side * (ball.center.dy - .048 * hop) - rise,
            0,
          )
            ..rotateZ((ball.index.isEven ? -.12 : .12) * hop)
            ..translateByDouble(-radius, -radius, 0, 1));
    }
  }

  @override
  bool shouldRepaint(_BallWave oldDelegate) =>
      animation != oldDelegate.animation;
}
