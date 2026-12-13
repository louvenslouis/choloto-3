import '/components/home_story_bubble.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

bool isBingoStoryAvailable({
  required bool viewed,
  required DateTime? bingoDate,
  required DateTime? expiration,
  required DateTime now,
}) {
  return viewed &&
      isBingoActive(
        bingoDate: bingoDate,
        expiration: expiration,
        now: now,
      );
}

bool isBingoActive({
  required DateTime? bingoDate,
  required DateTime? expiration,
  required DateTime now,
}) {
  return bingoDate != null && expiration != null && !expiration.isBefore(now);
}

bool isBingoStoryCollectionAvailable({
  required int activeStoryCount,
}) =>
    activeStoryCount > 0;

class BingoStoryButton extends StatelessWidget {
  const BingoStoryButton({
    super.key,
    required this.onTap,
    this.viewed = false,
    this.storyCount = 1,
  });

  final VoidCallback onTap;
  final bool viewed;
  final int storyCount;

  @override
  Widget build(BuildContext context) {
    final strings = FFLocalizations.of(context);
    return HomeStoryBubble(
      id: 'bingo-story',
      viewed: viewed,
      storyCount: storyCount,
      onTap: onTap,
      semanticLabel: strings.getText('bingo_story_open'),
      child: HomeStoryCover(
        id: 'bingo-story',
        illustration: const BingoBubbleBalls(),
        backgroundGradient:
            FlutterFlowTheme.of(context).designToken.home.vipAmethyst,
      ),
    );
  }
}

class BingoBubbleBalls extends StatelessWidget {
  const BingoBubbleBalls({super.key});

  @override
  Widget build(BuildContext context) {
    // Two staggered rows keep all five letters readable in the circle.
    const positions = [
      ('b', 0.0, 4.0),
      ('i', 18.0, 0.0),
      ('n', 36.0, 4.0),
      ('g', 9.0, 20.0),
      ('o', 29.0, 20.0),
    ];
    return FittedBox(
      child: SizedBox(
        width: 58,
        height: 42,
        child: Stack(children: [
          for (final (letter, left, top) in positions)
            Positioned(
              left: left,
              top: top,
              width: 22,
              height: 22,
              child: Image.asset('assets/images/bingo/story_ball_$letter.webp',
                  excludeFromSemantics: true),
            ),
        ]),
      ),
    );
  }
}
