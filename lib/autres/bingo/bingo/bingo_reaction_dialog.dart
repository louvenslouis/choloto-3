import 'package:flutter/material.dart';

import '/backend/schema/structs/data_stack_struct.dart';
import '/components/don_widget.dart';
import '/components/vip_floating_actions.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'bingo_reaction_service.dart';
import 'bingo_shareable_story.dart';

class BingoReactionDialog extends StatelessWidget {
  const BingoReactionDialog(
      {super.key,
      required this.reaction,
      required this.result,
      this.bingoId,
      this.ticket = 0});

  final String? bingoId;
  final int ticket;

  final BingoReaction reaction;
  final DataStackStruct? result;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    final won = reaction == BingoReaction.positive;
    final title =
        strings.getText(won ? 'bingo_won_popup' : 'bingo_missed_popup');
    return Dialog(
      backgroundColor: theme.primaryBackground,
      insetPadding: EdgeInsets.all(tokens.spacing.md),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radius.lg)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: DecoratedBox(
          decoration: tokens.vip.pass,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(tokens.spacing.md),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Icon(
                        won
                            ? Icons.emoji_events_rounded
                            : Icons.confirmation_number_outlined,
                        color: won
                            ? tokens.vip.goldLight
                            : tokens.home.amethystGlow),
                    SizedBox(width: tokens.spacing.sm),
                    Expanded(
                        child: Semantics(
                            namesRoute: true,
                            header: true,
                            child: Text(title, style: theme.titleLarge))),
                    IconButton(
                        tooltip: strings.getText('story_close'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                        color: theme.primaryText),
                  ]),
                  SizedBox(height: tokens.spacing.sm),
                  BingoShareableStory(
                    result: result,
                    bingoId: bingoId,
                    ticket: ticket,
                    showWinBanner: won,
                    navigationBehind: true,
                    layoutBuilder: (poster, shareButton) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(disableAnimations: true),
                          child: poster,
                        ),
                        SizedBox(height: tokens.spacing.md),
                        shareButton,
                        if (won) ...[
                          SizedBox(height: tokens.spacing.sm),
                          Center(
                            child: VipTipButton(
                              onPressed: () => showTipSheet(context),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ]),
          ),
        ),
      ),
    );
  }
}
