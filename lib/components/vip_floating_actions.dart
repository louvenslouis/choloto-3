import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'vip_motion.dart';

class VipFloatingActions extends StatelessWidget {
  const VipFloatingActions({
    super.key,
    required this.onHistory,
    required this.onTip,
    this.progress = 0,
  });

  static const height = kMinInteractiveDimension;
  final VoidCallback onHistory;
  final VoidCallback onTip;
  final double progress;

  // Lift the watch clear of the gift before it arrives on the right.
  static double lift(double progress, double gap) =>
      (height + gap) * Curves.easeOutCubic.transform(progress);

  @override
  Widget build(BuildContext context) {
    final strings = FFLocalizations.of(context);
    final spacing = FlutterFlowTheme.of(context).designToken.spacing;
    final shrink =
        const Interval(0, .7, curve: Curves.easeInOutCubic).transform(progress);
    final slide = const Interval(.08, 1, curve: Curves.easeInOutCubic)
        .transform(progress);
    return SizedBox(
      height: height + lift(progress, spacing.sm),
      child: LayoutBuilder(builder: (context, bounds) {
        final slot = BoxConstraints(
            maxWidth:
                (bounds.maxWidth - spacing.sm).clamp(0.0, double.infinity) / 2);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Align(
              alignment: Alignment(2 * slide - 1, -1),
              child: ConstrainedBox(
                constraints: slot,
                child: _VipFab(
                  key: const ValueKey('vip-history-button'),
                  onPage: true,
                  shrink: shrink,
                  label: strings.getVariableText(
                      frText: 'Historique',
                      enText: 'History',
                      crText: 'Istorik'),
                  tooltip: strings.getText('viphsttip'),
                  jewel: FFVipJewel.amethyst,
                  asset: 'assets/images/home/shortcut_history.webp',
                  fallback: Icons.history_rounded,
                  onPressed: onHistory,
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: ConstrainedBox(
                constraints: slot,
                child: VipTipButton(
                    key: const ValueKey('vip-tip-button'),
                    onPage: true,
                    shrink: shrink,
                    onPressed: onTip),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class VipTipButton extends StatelessWidget {
  const VipTipButton(
      {super.key,
      required this.onPressed,
      this.onPage = false,
      this.shrink = 0});
  final bool onPage;
  final double shrink;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _VipFab(
        onPage: onPage,
        shrink: shrink,
        label: FFLocalizations.of(context).getText('isn2t0tf'),
        jewel: FFVipJewel.amber,
        asset: 'assets/images/vip_gift.png',
        fallback: Icons.card_giftcard_rounded,
        onPressed: onPressed,
      );
}

class _VipFab extends StatelessWidget {
  const _VipFab({
    super.key,
    required this.label,
    this.tooltip,
    required this.onPage,
    required this.shrink,
    required this.jewel,
    required this.asset,
    required this.fallback,
    required this.onPressed,
  });

  final String label;
  final String? tooltip;
  final bool onPage;
  final double shrink;
  final FFVipJewel jewel;
  final String asset;
  final IconData fallback;
  final VoidCallback onPressed;

  Widget _caption(TextStyle style, double fullWidth) {
    final text =
        ExcludeSemantics(child: Text(label, style: style, maxLines: 2));
    if (shrink == 0) return Flexible(child: text);
    // Measure once at full width so the label fades without rewrapping.
    final remaining = 1 - shrink;
    return Align(
      widthFactor: remaining,
      alignment: Alignment.centerLeft,
      child: Transform.scale(
        scale: remaining,
        alignment: Alignment.centerLeft,
        child: Opacity(
          opacity: remaining * remaining,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: fullWidth),
            child: text,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final vip = tokens.vip;
    final spacing = tokens.spacing;
    final height = onPage ? VipFloatingActions.height : 56.0;
    final style =
        vip.typography.action.copyWith(color: theme.primaryText, fontSize: 15);
    return LayoutBuilder(builder: (context, bounds) {
      final narrow = bounds.maxWidth < 150;
      final expandedArt = narrow ? spacing.xl : spacing.xl + spacing.sm;
      final inset = EdgeInsetsDirectional.only(
        start: spacing.xs,
        end: narrow ? spacing.sm : spacing.md,
      );
      // At normal text size both extended buttons fit on a 320-wide phone.
      // For larger text keep the illustrated target and the full tooltip.
      final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
      final showLabel = bounds.maxWidth >= 132 * scale &&
          bounds.maxWidth > expandedArt + inset.horizontal + spacing.xs &&
          scale * 15 * (style.height ?? 1) <= height - spacing.sm;
      final expandedWidth = bounds.maxWidth.clamp(0.0, 178.0).toDouble();
      final remaining = 1 - shrink;
      final artSize = expandedArt + (spacing.xl - expandedArt) * shrink;
      final width = !showLabel
          ? height
          : onPage
              ? height + (expandedWidth - height) * remaining
              : null;
      final edge = Color.lerp(
          jewel.light, vip.goldLight, jewel == FFVipJewel.amber ? .52 : .18)!;
      final button = SizedBox(
        height: height,
        width: width,
        child: FloatingActionButton.extended(
          heroTag: null,
          tooltip: tooltip ?? label,
          backgroundColor:
              onPage ? vip.illustrationInk : vip.posterGround(jewel),
          foregroundColor: theme.primaryText,
          onPressed: onPressed,
          shape: StadiumBorder(
              side: onPage
                  ? BorderSide(
                      color: vip.champagne.withValues(alpha: .58), width: .9)
                  : BorderSide(color: edge, width: 1.5)),
          clipBehavior: Clip.antiAlias,
          extendedPadding: EdgeInsets.zero,
          label: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: bounds.maxWidth),
            child: Ink(
              height: height,
              width: width,
              padding: showLabel ? inset * remaining : EdgeInsets.zero,
              decoration: BoxDecoration(
                  gradient: onPage
                      ? vip.posterVelvet(jewel)
                      : vip.posterLight(jewel)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(asset,
                      width: artSize,
                      height: artSize,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                      errorBuilder: (_, __, ___) =>
                          Icon(fallback, color: vip.goldLight)),
                  if (showLabel && remaining > 0) ...[
                    SizedBox(width: spacing.xs * remaining),
                    _caption(
                        style,
                        expandedWidth -
                            expandedArt -
                            inset.horizontal -
                            spacing.xs),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
      return onPage ? button.vipActionFeedback() : button;
    });
  }
}
