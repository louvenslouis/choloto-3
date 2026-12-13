import '/auth/base_auth_user_provider.dart';
import '/autres/bingo/bingo/bingo_reaction_service.dart';
import '/autres/bingo/stackbingo/stackbingo_widget.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/autres/bingo/bingo/bingo_reaction_button.dart';
import '/components/eclat_painter.dart';
import '/services/interface_sounds.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'bingo_card_v_i_p_model.dart';
import 'bingo_vip_header.dart';
export 'bingo_card_v_i_p_model.dart';

class BingoCardVIPWidget extends StatefulWidget {
  const BingoCardVIPWidget({super.key});

  @override
  State<BingoCardVIPWidget> createState() => _BingoCardVIPWidgetState();
}

class _BingoCardVIPWidgetState extends State<BingoCardVIPWidget> {
  late BingoCardVIPModel _model;
  var _reactionPending = false;

  Future<void> _react(BingoReaction requestedReaction) async {
    if (_reactionPending) return;

    safeSetState(() => _reactionPending = true);
    try {
      final reaction = await toggleCurrentBingoReaction(requestedReaction);
      if (!mounted || reaction == null) return;

      final isPositive = reaction == BingoReaction.positive;
      final theme = FlutterFlowTheme.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            FFLocalizations.of(context)
                .getText(isPositive ? 'bngsuccess' : 'bngtryagain'),
            style: theme.designToken.vip.typography.supporting.copyWith(
              color: isPositive ? theme.onPrimary : theme.primaryText,
            ),
          ),
          duration: const Duration(milliseconds: 4000),
          backgroundColor: isPositive ? theme.primary : theme.tertiary,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            FFLocalizations.of(context).getText('bingo_story_reaction_error'),
          ),
          backgroundColor: FlutterFlowTheme.of(context).error,
        ),
      );
    } finally {
      if (mounted) safeSetState(() => _reactionPending = false);
    }
  }

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => BingoCardVIPModel());

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<FFAppState>();
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final spacing = tokens.spacing;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BingoVipHeader(
          expanded: !_model.minimise,
          onTap: () {
            logFirebaseEvent('BINGO_CARD_V_I_P_Button_vv92t9cq_ON_TAP');
            logFirebaseEvent('Button_update_component_state');
            if (_model.minimise) {
              InterfaceSounds.play(context, InterfaceCue.vip);
            }
            safeSetState(() => _model.minimise = !_model.minimise);
          },
        ),
        if (!_model.minimise)
          Padding(
            padding: EdgeInsets.all(spacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                wrapWithModel(
                  model: _model.stackbingoModel,
                  updateCallback: () => safeSetState(() {}),
                  child: const StackbingoWidget(),
                ),
                if (loggedIn)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        spacing.sm, spacing.sm, spacing.sm, spacing.xs),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                        FFLocalizations.of(context).getText('ch00aogu'),
                        style: theme.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600),
                      )),
                      SizedBox(width: spacing.sm),
                      BingoReactionButton(
                        reference: FFAppState().bingo.doc,
                        selectedReaction:
                            bingoReactionFromState(FFAppState().bingo),
                        enabled: !_reactionPending,
                        onReaction: (reaction) {
                          logFirebaseEvent(reaction == BingoReaction.positive
                              ? 'BINGO_CARD_V_I_P_COMP_WI_BTN_ON_TAP'
                              : 'BINGO_CARD_V_I_P_COMP_NON_BTN_ON_TAP');
                          _react(reaction);
                        },
                      ),
                    ]),
                  ),
              ],
            ),
          ),
      ],
    );

    // One continuous rim around the animated panel. Only the inset surface
    // clips the rays, so the artwork never paints over the rounded corners.
    const rim = 1.5;
    final radius = tokens.radius.lg;
    return DecoratedBox(
      key: const ValueKey('bingo-vip-rim'),
      decoration: BoxDecoration(
        color: tokens.home.purplePrism[1],
        gradient: tokens.vip.posterRim(FFVipJewel.amethyst),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(rim),
        child: ClipRRect(
          key: const ValueKey('bingo-vip-surface'),
          borderRadius: BorderRadius.circular(radius - rim),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: tokens.vip.felt,
              image: tokens.vip.pass.image,
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: BingoVipHeader.height + spacing.md,
                  child: CustomPaint(
                      painter: EclatPainter(theme, EclatSurface.bingo)),
                ),
                MediaQuery.disableAnimationsOf(context)
                    ? content
                    : AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.topCenter,
                        curve: Curves.easeInOut,
                        child: content,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
