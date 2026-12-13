import 'dart:math' as math;
import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';

/// One accessible control for the whole banner, including the five balls.
class BingoVipHeader extends StatelessWidget {
  const BingoVipHeader(
      {super.key, required this.expanded, required this.onTap});

  static const height = kToolbarHeight;

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final purple = tokens.home.purplePrism;
    return Semantics(
      key: const ValueKey('bingo-vip-toggle'),
      button: true,
      expanded: expanded,
      label: strings.getText('bingo_story_label'),
      hint: strings.getText(expanded ? 'bngreduce' : 'bngexpand'),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          enableFeedback: false,
          onTap: onTap,
          focusColor: theme.primary.withValues(alpha: .24),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(alignment: Alignment.center, children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: kMinInteractiveDimension),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: 187,
                    height: 52,
                    child: Stack(clipBehavior: Clip.none, children: [
                      // Paint outside-in so the N sits in front of both neighbours.
                      for (final i in const [0, 4, 1, 3, 2])
                        Positioned(
                          left: 36.0 * i,
                          top: 2 + (i - 2).abs() * 3.2,
                          width: 43,
                          height: 43,
                          child: _Letter(index: i, reduced: reduced),
                        ),
                    ]),
                  ),
                ),
              ),
              Positioned(
                right: tokens.spacing.sm + tokens.spacing.xs,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: purple.first.withValues(alpha: .64),
                    border: Border.all(
                        color: tokens.home.amethystGlow.withValues(alpha: .65)),
                  ),
                  child: SizedBox.square(
                    dimension: tokens.spacing.xl,
                    child: AnimatedRotation(
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      turns: expanded ? .5 : 0,
                      curve: Curves.easeInOut,
                      child: Icon(Icons.expand_more_rounded,
                          key: const ValueKey('bingo-vip-chevron'),
                          color: tokens.vip.goldLight,
                          size: tokens.spacing.lg),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Letter extends StatelessWidget {
  const _Letter({required this.index, required this.reduced});
  final int index;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final letter = 'bingo'[index];
    final delay = 100 + 95 * index;
    final total = delay + 480;
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: total),
      tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
      curve: Interval(delay / total, 1),
      child: DecoratedBox(
        decoration: BoxDecoration(
            shape: BoxShape.circle, boxShadow: [tokens.shadow.md]),
        child: Image.asset('assets/images/bingo/story_ball_$letter.webp',
            key: ValueKey('bingo-letter-$letter'), excludeFromSemantics: true),
      ),
      builder: (context, progress, child) {
        // A shorter second hop settles the ball. The centre has less headroom.
        final hop = reduced || progress >= 1
            ? 0.0
            : progress < .7
                ? math.sin(math.pi * progress / .7)
                : .22 * math.sin(math.pi * (progress - .7) / .3);
        final lift = 3.0 + (index - 2).abs() * 2;
        return Transform(
          alignment: Alignment.center,
          transformHitTests: false,
          transform: Matrix4.identity()
            ..translateByDouble(0, -hop * lift, 0, 1)
            ..rotateZ((index - 2) * .105 + (index.isEven ? -.12 : .12) * hop),
          child: child,
        );
      },
    );
  }
}
