import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'vip_motion.dart';

class VipFloatingActions extends StatelessWidget {
  const VipFloatingActions({
    super.key,
    required this.onHistory,
    required this.onTip,
  });

  static const height = kMinInteractiveDimension;
  final VoidCallback onHistory;
  final VoidCallback onTip;

  @override
  Widget build(BuildContext context) {
    final strings = FFLocalizations.of(context);
    final spacing = FlutterFlowTheme.of(context).designToken.spacing;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: _VipFab(
            key: const ValueKey('vip-history-button'),
            onPage: true,
            label: strings.getVariableText(
                frText: 'Historique', enText: 'History', crText: 'Istorik'),
            tooltip: strings.getText('viphsttip'),
            jewel: FFVipJewel.amethyst,
            asset: 'assets/images/home/shortcut_history.webp',
            fallback: Icons.history_rounded,
            onPressed: onHistory,
          ),
        ),
        SizedBox(width: spacing.sm),
        Flexible(
          child: VipTipButton(
              key: const ValueKey('vip-tip-button'),
              onPage: true,
              onPressed: onTip),
        ),
      ],
    );
  }
}

class VipTipButton extends StatelessWidget {
  const VipTipButton({super.key, required this.onPressed, this.onPage = false});
  final bool onPage;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _VipFab(
        onPage: onPage,
        label: FFLocalizations.of(context).getVariableText(
            frText: 'Pourboire', enText: 'Tip', crText: 'Poubwa'),
        jewel: FFVipJewel.amber,
        asset: 'assets/images/vip_tip_cup.png',
        fallback: Icons.local_cafe_outlined,
        onPressed: onPressed,
      );
}

class _VipFab extends StatelessWidget {
  const _VipFab({
    super.key,
    required this.label,
    this.tooltip,
    required this.onPage,
    required this.jewel,
    required this.asset,
    required this.fallback,
    required this.onPressed,
  });

  final String label;
  final String? tooltip;
  final bool onPage;
  final FFVipJewel jewel;
  final String asset;
  final IconData fallback;
  final VoidCallback onPressed;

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
      final artSize = narrow ? spacing.xl : spacing.xl + spacing.sm;
      final inset = EdgeInsetsDirectional.only(
        start: spacing.xs,
        end: narrow ? spacing.sm : spacing.md,
      );
      // At normal text size both extended buttons fit on a 320-wide phone.
      // For larger text keep the illustrated target and the full tooltip.
      final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
      final showLabel = bounds.maxWidth >= 132 * scale &&
          scale * 15 * (style.height ?? 1) <= height - spacing.sm;
      final width = showLabel
          ? (onPage ? bounds.maxWidth.clamp(0.0, 178.0).toDouble() : null)
          : height;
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
              padding: showLabel ? inset : EdgeInsets.zero,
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
                  if (showLabel) ...[
                    SizedBox(width: spacing.xs),
                    Flexible(
                        child: ExcludeSemantics(
                            child: Text(label, style: style, maxLines: 2))),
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
