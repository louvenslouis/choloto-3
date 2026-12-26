import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/stories/story_action.dart';
import 'bingo_reaction_service.dart';

/// Common shape and touch target for the three actions on a Bingo status.
class BingoStoryAction extends StatelessWidget {
  const BingoStoryAction({
    super.key,
    required this.label,
    this.reaction,
    this.winCount,
    required this.onPressed,
    this.selected,
  });

  final String label;
  final BingoReaction? reaction;
  final int? winCount;
  final VoidCallback? onPressed;
  // Reactions are selectable. Sharing is the primary, momentary action.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final won = reaction == BingoReaction.positive;
    return StoryAction(
      label: label,
      onPressed: onPressed,
      selected: selected,
      amethyst: won,
      count: won ? winCount : null,
      countKey: const ValueKey('bingo-story-win-count'),
      icon: reaction == BingoReaction.negative
          ? CustomPaint(
              key: const ValueKey('bingo-story-crying-face'),
              size: const Size.square(24),
              painter: _CryingFacePainter(
                face: Color.lerp(tokens.home.foil[2], tokens.home.foil[3], .4)!,
                ink: tokens.home.hero.colors.first,
                tears: Color.lerp(
                    tokens.home.bluePrism[2], tokens.home.bluePrism.last, .68)!,
              ),
            )
          : Icon(won ? Icons.emoji_events_rounded : Icons.ios_share_rounded,
              size: 20,
              color: won && onPressed != null ? tokens.home.foil[2] : null),
    );
  }
}

/// Flat artwork keeps the expression and tear colours identical across fonts.
class _CryingFacePainter extends CustomPainter {
  const _CryingFacePainter({
    required this.face,
    required this.ink,
    required this.tears,
  });

  final Color face;
  final Color ink;
  final Color tears;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..color = face;
    canvas.drawCircle(const Offset(12, 11.6), 11.5, paint);
    paint.color = tears;
    for (final x in [6.3, 17.7]) {
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(x - 1.9, 9.7, x + 1.9, 22.8,
            bottomLeft: const Radius.circular(1.9),
            bottomRight: const Radius.circular(1.9)),
        paint,
      );
    }
    paint
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.9;
    canvas.drawPath(
      Path()
        ..moveTo(3.8, 10.1)
        ..quadraticBezierTo(7, 10.3, 9.3, 7.3)
        ..moveTo(14.7, 7.3)
        ..quadraticBezierTo(17, 10.3, 20.2, 10.1),
      paint,
    );
    paint.style = PaintingStyle.fill;
    canvas.drawPath(
      Path()
        ..moveTo(8.8, 17.6)
        ..cubicTo(9, 11.4, 15, 11.4, 15.2, 17.6)
        ..quadraticBezierTo(15.3, 19.6, 13.8, 19.1)
        ..quadraticBezierTo(12, 18.6, 10.2, 19.1)
        ..quadraticBezierTo(8.7, 19.6, 8.8, 17.6)
        ..close(),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CryingFacePainter old) =>
      face != old.face || ink != old.ink || tears != old.tears;
}
