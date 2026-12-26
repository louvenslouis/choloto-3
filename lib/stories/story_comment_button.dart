import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';

class StoryCommentButton extends StatelessWidget {
  const StoryCommentButton(
      {super.key,
      this.label,
      required this.onTap,
      required this.surfaceKey,
      required this.actionKey});

  final VoidCallback? onTap;
  final String? label;
  final Key surfaceKey;
  final Key actionKey;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final commentHint =
        label ?? FFLocalizations.of(context).getText('bingo_comment_short');
    return Material(
      key: surfaceKey,
      color: theme.primaryBackground,
      borderRadius: BorderRadius.circular(tokens.radius.full),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: tokens.home.surface,
          borderRadius: BorderRadius.circular(tokens.radius.full),
          border:
              Border.all(color: tokens.home.mutedText.withValues(alpha: .2)),
        ),
        child: InkWell(
          key: actionKey,
          enableFeedback: false,
          onTap: onTap,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: kMinInteractiveDimension),
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacing.md, vertical: tokens.spacing.sm),
              child: Row(children: [
                Icon(Icons.chat_bubble_outline_rounded,
                    size: 20, color: tokens.home.mutedText),
                SizedBox(width: tokens.spacing.sm),
                Expanded(
                    child: Text(commentHint,
                        style: theme.labelLarge.copyWith(
                            color: onTap != null
                                ? tokens.home.mutedText
                                : theme.secondaryText))),
                Icon(Icons.chevron_right_rounded,
                    size: 20, color: tokens.home.mutedText),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
