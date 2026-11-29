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
    final gold = selected != false;
    final foreground = gold ? theme.onPrimary : theme.onDecorative;
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(tokens.radius.md),
      side: BorderSide(
          color: gold ? tokens.vip.goldLight : tokens.vip.illustrationBorder),
    );
    return Semantics(
      selected: selected,
      child: Material(
        color: theme.primaryBackground,
        shape: border,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: ShapeDecoration(
            shape: border,
            gradient: gold ? tokens.home.membership : tokens.home.vipAmethyst,
          ),
          child: TextButton.icon(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              minimumSize: const Size(
                  kMinInteractiveDimension, kMinInteractiveDimension),
              padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacing.sm, vertical: tokens.spacing.sm),
              foregroundColor: foreground,
              disabledForegroundColor: foreground.withValues(alpha: .65),
              shape: border,
              textStyle: tokens.vip.typography.action.copyWith(fontSize: 15),
            ),
            icon: Icon(selected == true ? Icons.check_rounded : icon, size: 20),
            label: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}
