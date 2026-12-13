import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// Common shape and touch target for the three actions on a Bingo status.
class BingoStoryAction extends StatelessWidget {
  const BingoStoryAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.selected,
  });

  final String label;
  final IconData icon;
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
    final won = icon == Icons.emoji_events_rounded;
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
                gradient: gold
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
              child: TextButton.icon(
                onPressed: onPressed,
                style: TextButton.styleFrom(
                  minimumSize:
                      const Size(double.infinity, kMinInteractiveDimension),
                  padding: EdgeInsets.symmetric(
                      horizontal: tokens.spacing.sm,
                      vertical: tokens.spacing.sm),
                  foregroundColor: foreground,
                  disabledForegroundColor: foreground.withValues(alpha: .65),
                  shape: border.copyWith(side: BorderSide.none),
                  textStyle: tokens.vip.typography.action
                      .copyWith(fontSize: selected == null ? 16 : 15),
                ),
                icon: Icon(selected == true ? Icons.check_rounded : icon,
                    size: 20,
                    color: won && !gold && onPressed != null ? foil[2] : null),
                label: Text(label, textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
