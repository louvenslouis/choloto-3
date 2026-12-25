import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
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
    final foil = tokens.home.foil;
    final purple = tokens.home.purplePrism;
    final blue = tokens.home.bluePrism;
    final won = reaction == BingoReaction.positive;
    final count = winCount;
    final compact = count != null &&
        (MediaQuery.sizeOf(context).width < 370 || count >= 1000);
    final gap = compact ? tokens.spacing.xs : tokens.spacing.sm;
    final gold = selected != false;
    final foreground = gold ? theme.onPrimary : theme.onDecorative;
    final colors = gold
        ? [foil[1], foil[2], Color.lerp(foil[3], foil[2], .32)!, foil[3]]
        : won
            ? [
                Color.lerp(purple[2], purple.last, .2)!,
                purple[1],
                Color.lerp(purple[1], purple.first, .56)!
              ]
            : [Color.lerp(blue.first, blue[2], .34)!, blue.first];
    final edge = gold
        ? foil[1]
        : won
            ? tokens.home.amethystGlow
            : blue.last;
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(tokens.radius.md),
      side: BorderSide(color: edge.withValues(alpha: gold ? .95 : .58)),
    );
    return Semantics(
      selected: selected,
      child: DecoratedBox(
        decoration: ShapeDecoration(shape: border, shadows: [
          tokens.shadow.tabGlow(gold
              ? foil[3]
              : won
                  ? purple[2]
                  : blue[2]),
          if (gold) tokens.shadow.goldEdge(1),
        ]),
        child: Material(
          color: colors.last,
          shape: border,
          borderOnForeground: true,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: colors),
            ),
            child: Ink(
              decoration: BoxDecoration(
                gradient: selected == true
                    ? LinearGradient(
                        begin: const Alignment(-1, -.9),
                        end: const Alignment(1, .9),
                        colors: [
                          for (final alpha in const [
                            0.0,
                            .36,
                            .36,
                            0.0,
                            0.0,
                            .29,
                            .29,
                            0.0
                          ])
                            theme.onDecorative.withValues(alpha: alpha),
                        ],
                        stops: const [
                          .116,
                          .117,
                          .16,
                          .161,
                          .174,
                          .175,
                          .19,
                          .191
                        ],
                      )
                    : null,
              ),
              child: TextButton(
                onPressed: onPressed,
                style: TextButton.styleFrom(
                  minimumSize:
                      const Size(double.infinity, kMinInteractiveDimension),
                  padding: EdgeInsets.symmetric(
                      horizontal: gap, vertical: tokens.spacing.sm),
                  foregroundColor: foreground,
                  disabledForegroundColor: foreground.withValues(alpha: .65),
                  shape: border.copyWith(side: BorderSide.none),
                  textStyle: tokens.vip.typography.action.copyWith(
                    fontSize: selected == null ? 16 : 15,
                    letterSpacing: compact ? -.2 : null,
                  ),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (selected == true)
                    const Icon(Icons.check_rounded, size: 20)
                  else if (reaction == BingoReaction.negative)
                    CustomPaint(
                      key: const ValueKey('bingo-story-crying-face'),
                      size: const Size.square(24),
                      painter: _CryingFacePainter(
                        face: Color.lerp(foil[2], foil[3], .4)!,
                        ink: tokens.home.hero.colors.first,
                        tears: Color.lerp(blue[2], blue.last, .68)!,
                      ),
                    )
                  else
                    Icon(
                        won
                            ? Icons.emoji_events_rounded
                            : Icons.ios_share_rounded,
                        size: 20,
                        color: won && onPressed != null ? foil[2] : null),
                  SizedBox(width: gap),
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                  if (won && count != null) ...[
                    SizedBox(width: gap),
                    Container(
                      key: const ValueKey('bingo-story-win-count'),
                      constraints: const BoxConstraints(
                          minWidth: 21, minHeight: 21, maxWidth: 58),
                      padding:
                          EdgeInsets.symmetric(horizontal: tokens.spacing.xs),
                      decoration: BoxDecoration(
                        color: gold ? tokens.home.purplePrism.first : foil[2],
                        borderRadius: BorderRadius.circular(tokens.radius.full),
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('$count',
                              style: theme.labelMedium.copyWith(
                                color: gold ? foil[1] : theme.onPrimary,
                                fontWeight: FontWeight.w800,
                              )),
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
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
