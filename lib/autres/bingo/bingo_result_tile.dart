import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '/backend/schema/structs/index.dart';
import '/components/draw_result_chip.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';

class BingoResultTile extends StatelessWidget {
  const BingoResultTile(
      {super.key, required this.entry, required this.index, this.vip = false});

  final DataStackStruct entry;
  final int index;
  final bool vip;

  static const _vipLineHeight = 1.1;
  static int _marketLines(TextScaler scaler) => scaler.scale(16) > 20 ? 2 : 1;

  // The swipe deck requires a bounded height. Keep room for the market and
  // both detail lines at the selected reading size, plus the border and insets.
  static double vipHeight(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final spacing = theme.designToken.spacing;
    final scaler = MediaQuery.textScalerOf(context);
    final textHeight = _vipLineHeight *
            (_marketLines(scaler) * scaler.scale(theme.titleLarge.fontSize!) +
                2 * scaler.scale(theme.labelLarge.fontSize!)) +
        spacing.xs;
    return (spacing.sm + spacing.xs + 1) * 2 +
        textHeight.clamp(62.0, double.infinity);
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final title = entry.tirage.isEmpty
        ? FFLocalizations.of(context).getVariableText(
            frText: 'Bingo ${index + 1}',
            enText: 'Bingo ${index + 1}',
            crText: 'Bingo ${index + 1}',
          )
        : entry.tirage;
    final details = [entry.valeur, entry.periode]
        .where((value) => value.trim().isNotEmpty)
        .join('  •  ');

    final tokens = theme.designToken;
    final gap = tokens.spacing.sm + tokens.spacing.xs;
    final number = DrawResultChip(
        value: entry.boul.isEmpty ? '—' : entry.boul, size: vip ? 58 : 48);
    // Keep the digits inside the metallic rim, including at 200% text scale.
    final chip = vip
        ? MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: number)
        : number;
    final shine = vip &&
        index == 0 &&
        entry.boul.isNotEmpty &&
        !MediaQuery.disableAnimationsOf(context);

    return Container(
      padding: EdgeInsets.all(gap),
      decoration: tokens.home.panel.copyWith(
        gradient: vip ? tokens.home.surface : tokens.vip.felt,
        border: Border.all(color: tokens.vip.illustrationBorder),
      ),
      child: Row(
        children: [
          if (shine)
            chip.animate(key: const ValueKey('bingo-coin-shine')).shimmer(
                  delay: 200.ms,
                  duration: 560.ms,
                  padding: 0,
                  size: .62,
                  color: tokens.vip.goldLight.withValues(alpha: .32),
                )
          else
            chip,
          SizedBox(width: gap),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines:
                      vip ? _marketLines(MediaQuery.textScalerOf(context)) : 1,
                  overflow: TextOverflow.ellipsis,
                  style: (vip ? theme.titleLarge : theme.titleMedium).override(
                    lineHeight: vip ? _vipLineHeight : null,
                    fontFamily: 'Google sans flex',
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.0,
                  ),
                ),
                if (details.isNotEmpty) ...[
                  SizedBox(height: tokens.spacing.xs),
                  Text(
                    details,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (vip ? theme.labelLarge : theme.labelMedium).override(
                      lineHeight: vip ? _vipLineHeight : null,
                      color: tokens.home.mutedText,
                      letterSpacing: 0.0,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
