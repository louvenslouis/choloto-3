import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

const _directory = 'assets/images/bingo';
const _stage = AssetImage('$_directory/story_stage.webp');

// Paint back to front. Coordinates and diameters are fractions of the square
// poster; the letter index determines when each ball leaves the ground.
const _balls = [
  (letter: 'n', index: 2, center: Offset(.505, .216), diameter: .285),
  (letter: 'o', index: 4, center: Offset(.905, .258), diameter: .308),
  (letter: 'i', index: 1, center: Offset(.325, .308), diameter: .297),
  (letter: 'g', index: 3, center: Offset(.678, .338), diameter: .282),
  (letter: 'b', index: 0, center: Offset(.095, .329), diameter: .362),
];

/// A static reflection of the stage behind the viewer's bottom controls.
class BingoStoryBottomGlow extends StatelessWidget {
  const BingoStoryBottomGlow({super.key, required this.backgroundColor});

  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: FractionallySizedBox(
        alignment: Alignment.bottomCenter,
        heightFactor: .32,
        widthFactor: 1,
        child: RepaintBoundary(
          child: ClipRect(
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    backgroundColor,
                    backgroundColor.withValues(alpha: .50)
                  ],
                ),
              ),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                    sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
                child: Image(
                  image: _stage,
                  fit: BoxFit.cover,
                  color: FFVipJewel.amethyst.light,
                  colorBlendMode: BlendMode.color,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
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
        for (final image in [_stage, ..._images.values])
          precacheImage(image, context),
      ]);

  @override
  Widget build(BuildContext context) {
    final shadow = FlutterFlowTheme.of(context).designToken.shadow.md;
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(fit: StackFit.expand, children: [
          Image(
            image: _stage,
            fit: BoxFit.cover,
            color: FFVipJewel.amethyst.light,
            colorBlendMode: BlendMode.color,
            excludeFromSemantics: true,
          ),
          Flow(
            delegate: _BallWave(animation),
            children: [
              for (final ball in _balls)
                DecoratedBox(
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, boxShadow: [shadow]),
                  child: Image(
                      image: _images[ball.letter]!, excludeFromSemantics: true),
                ),
            ],
          ),
        ]),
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
          Size.square(constraints.maxWidth * _balls[i].diameter));

  @override
  void paintChildren(FlowPaintingContext context) {
    final side = context.size.width;
    for (var i = 0; i < _balls.length; i++) {
      final ball = _balls[i];
      final t = ((animation.value - ball.index * .095) / .62).clamp(0.0, 1.0);
      final hop = t < .68
          ? math.sin(math.pi * t / .68)
          : .24 * math.sin(math.pi * (t - .68) / .32);
      final radius = side * ball.diameter / 2;
      context.paintChild(i,
          transform: Matrix4.translationValues(
            side * ball.center.dx,
            side * (ball.center.dy - .065 * hop),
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
