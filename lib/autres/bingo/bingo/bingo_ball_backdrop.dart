import 'dart:math' as math;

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
        child: LayoutBuilder(builder: (context, bounds) {
          final side = bounds.maxWidth;
          return Stack(fit: StackFit.expand, children: [
            const Image(
                image: _stage, fit: BoxFit.cover, excludeFromSemantics: true),
            for (final ball in _balls)
              Positioned(
                left: side * (ball.center.dx - ball.diameter / 2),
                top: side * (ball.center.dy - ball.diameter / 2),
                width: side * ball.diameter,
                height: side * ball.diameter,
                child: AnimatedBuilder(
                  animation: animation,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, boxShadow: [shadow]),
                    child: Image(
                        image: _images[ball.letter]!,
                        excludeFromSemantics: true),
                  ),
                  builder: (context, child) {
                    // A full hop and a smaller rebound, staggered from B to O.
                    final t = ((animation.value - ball.index * .095) / .62)
                        .clamp(0.0, 1.0);
                    final hop = t < .68
                        ? math.sin(math.pi * t / .68)
                        : .24 * math.sin(math.pi * (t - .68) / .32);
                    final tilt = ball.index.isEven ? -.12 : .12;
                    return Transform.translate(
                      offset: Offset(0, -side * .065 * hop),
                      child: Transform.rotate(angle: tilt * hop, child: child),
                    );
                  },
                ),
              ),
          ]);
        }),
      ),
    );
  }
}
