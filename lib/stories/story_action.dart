import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// Gold for sharing or a selected action, amethyst and sapphire for responses.
class StoryAction extends StatelessWidget {
  const StoryAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = const Icon(Icons.ios_share_rounded, size: 20),
    this.amethyst = false,
    this.selected,
    this.count,
    this.countKey,
  });

  final String label;
  final Widget icon;
  final bool amethyst;
  final bool? selected;
  final int? count;
  final Key? countKey;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final foil = tokens.home.foil;
    final purple = tokens.home.purplePrism;
    final blue = tokens.home.bluePrism;
    final count = this.count;
    final compact = count != null &&
        (MediaQuery.sizeOf(context).width < 370 || count >= 1000);
    final gap = compact ? tokens.spacing.xs : tokens.spacing.sm;
    final gold = selected != false;
    final foreground = gold ? theme.onPrimary : theme.onDecorative;
    final colors = gold
        ? [foil[1], foil[2], Color.lerp(foil[3], foil[2], .32)!, foil[3]]
        : amethyst
            ? [
                Color.lerp(purple[2], purple.last, .2)!,
                purple[1],
                Color.lerp(purple[1], purple.first, .56)!
              ]
            : [Color.lerp(blue.first, blue[2], .34)!, blue.first];
    final edge = gold
        ? foil[1]
        : amethyst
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
              : amethyst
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
                  enableFeedback: false,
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
                  else
                    icon,
                  SizedBox(width: gap),
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                  if (count != null) ...[
                    SizedBox(width: gap),
                    Container(
                      key: countKey,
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
