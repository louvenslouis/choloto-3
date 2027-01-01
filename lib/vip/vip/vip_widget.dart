import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '/accomplissements/member_vip_badge.dart';
import '/auth/firebase_auth/auth_util.dart';
import '/autres/bingo/bingo_card_v_i_p/bingo_card_v_i_p_widget.dart';
import '/backend/backend.dart';
import '/components/don_widget.dart';
import '/components/home_page_scaffold.dart';
import '/components/vip_floating_actions.dart';
import '/components/vip_motion.dart';
import '/components/vip_page_header.dart';
import '/components/vip_prediction_panel.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart' show ProfilWidget, VipHistoryWidget;
import '/services/vip_clock.dart';
import '/vip/vip_access.dart';
import '/settings/devenir_v_i_p/devenir_v_i_p_widget.dart';
import '/settings/upgrade/subscription_transaction.dart';
import 'vip_model.dart';
export 'vip_model.dart';

class VipWidget extends StatefulWidget {
  const VipWidget({super.key});

  static String routeName = 'VIP';
  static String routePath = '/vip';

  @override
  State<VipWidget> createState() => _VipWidgetState();
}

class _VipWidgetState extends State<VipWidget> {
  late VipModel _model;

  final SubscriptionTransactionRepository _transactionsRepository =
      SubscriptionTransactionRepository();

  StreamSubscription<List<SubscriptionTransaction>>?
      _transactionMembershipSubscription;
  String? _transactionsUserUid;
  DateTime? _latestRecordedSubscriptionEnd;
  bool _latestTransactionIsCancellation = false;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => VipModel());

    logFirebaseEvent('screen_view', parameters: {'screen_name': 'VIP'});
  }

  @override
  void dispose() {
    _transactionMembershipSubscription?.cancel();
    _model.dispose();

    super.dispose();
  }

  void _ensureTransactionMembershipStream(DateTime? now) {
    final shouldWatch = now != null &&
        shouldWatchSubscriptionTransactions(
          loggedIn: loggedIn,
          userUid: currentUserUid,
          profileEnd: currentVipProfile?.endSub,
          now: now,
        );
    if (!shouldWatch) {
      if (_transactionMembershipSubscription != null) {
        unawaited(_transactionMembershipSubscription?.cancel());
        _transactionMembershipSubscription = null;
        _transactionsUserUid = null;
        _latestRecordedSubscriptionEnd = null;
        _latestTransactionIsCancellation = false;
      }
      return;
    }
    if (_transactionsUserUid == currentUserUid) {
      return;
    }

    final uid = currentUserUid;
    _transactionsUserUid = uid;
    _latestRecordedSubscriptionEnd = null;
    _latestTransactionIsCancellation = false;
    _transactionMembershipSubscription?.cancel();
    _transactionMembershipSubscription =
        _transactionsRepository.watchForUser(uid).listen(
      (transactions) {
        if (!mounted || _transactionsUserUid != uid || currentUserUid != uid) {
          return;
        }
        final latestEnd = latestRecordedSubscriptionEnd(transactions);
        final latestIsCancellation =
            latestSubscriptionTransactionIsCancellation(transactions);
        if (latestEnd == _latestRecordedSubscriptionEnd) {
          if (latestIsCancellation != _latestTransactionIsCancellation) {
            safeSetState(
              () => _latestTransactionIsCancellation = latestIsCancellation,
            );
          }
          return;
        }
        safeSetState(() {
          _latestRecordedSubscriptionEnd = latestEnd;
          _latestTransactionIsCancellation = latestIsCancellation;
        });
      },
      onError: (_) {
        // The profile stream remains the fallback when transaction history is
        // unavailable (for example before the owner-read rules are deployed).
      },
    );
  }

  Future<void> _showTip() async {
    logFirebaseEvent('VIP_FloatingActionButton_qjsc5kip_ON_TAP');
    logFirebaseEvent('FloatingActionButton_bottom_sheet');
    await showTipSheet(context);
  }

  Widget _offer() => wrapWithModel(
        model: _model.devenirVIPModel,
        updateCallback: () => safeSetState(() {}),
        child: const DevenirVIPWidget(),
      );

  DateTime? get _effectiveEnd => effectiveSubscriptionEnd(
        profileEnd: currentVipProfile?.endSub,
        latestRecordedEnd: _latestRecordedSubscriptionEnd,
        latestTransactionIsCancellation: _latestTransactionIsCancellation,
      );

  Widget _membershipContent() {
    final profile = currentVipProfile;
    if (_transactionsUserUid != currentUserUid || profile?.endSub == null) {
      _ensureTransactionMembershipStream(null);
    }
    if (!loggedIn) return _offer();
    if (profile == null) return const _VipStatus();
    if (profile.endSub == null) return _offer();

    return VipTimeBuilder(
      key: ValueKey(currentUserUid),
      expiration: _effectiveEnd ?? profile.endSub,
      unavailableBuilder: (context) => VipClock.instance.failed
          ? _VipStatus(
              message: FFLocalizations.of(context).getText('viphsterd'),
              onRetry: VipClock.instance.refresh)
          : const _VipStatus(),
      builder: (context, now) {
        // Only an active profile needs the existing renewal/cancellation stream.
        _ensureTransactionMembershipStream(now);
        final end = _effectiveEnd;
        if (!hasActiveVipSubscription(expiration: end, now: now!)) {
          return _offer();
        }
        return _LatestPrediction(key: ValueKey(currentUserUid), expires: end!);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bingo = context.watch<FFAppState>().bingo;
    return AuthUserStreamWidget(builder: (context) {
      final profile = currentVipProfile;
      final signedIn = loggedIn;
      final profileName = profile?.displayName.trim() ?? '';
      final profilePhoto = profile?.photoUrl.trim() ?? '';
      final name = !signedIn
          ? null
          : profileName.isNotEmpty
              ? profileName
              : currentUser?.displayName?.trim() ?? '';
      final photo = !signedIn
          ? ''
          : profilePhoto.isNotEmpty
              ? profilePhoto
              : currentUser?.photoUrl?.trim() ?? '';
      return VipPageView(
        onHistory: () {
          logFirebaseEvent('VIP_HISTORY_FAB_ON_TAP');
          context.pushNamed(VipHistoryWidget.routeName);
        },
        onTip: _showTip,
        headerBuilder: (inset, split) {
          Widget header(String? badgeName, Widget? medal) => VipPageHeader(
                inset: inset,
                split: split,
                memberName: name,
                badgeName: badgeName,
                memberMedal: medal,
                avatar: VipHeaderAvatar(name: name ?? '', photoUrl: photo),
                onProfile: () {
                  logFirebaseEvent('VIP_PAGE_Card_elizvnyh_ON_TAP');
                  logFirebaseEvent('Card_navigate_to');
                  context.pushNamed(ProfilWidget.routeName);
                },
                onBack: ModalRoute.of(context)?.canPop == true
                    ? () => context.safePop()
                    : null,
              );
          return profile == null
              ? header(null, null)
              : MemberVipBadge(user: profile, expandedBuilder: header);
        },
        bingo: bingo.hasDate() &&
                bingo.hasExpiration() &&
                bingo.expiration! >= getCurrentTimestamp
            ? wrapWithModel(
                model: _model.bingoCardVIPModel,
                updateCallback: () => safeSetState(() {}),
                child: const BingoCardVIPWidget(),
              )
            : null,
        content: _membershipContent(),
      );
    });
  }
}

class VipPageView extends StatefulWidget {
  const VipPageView({
    super.key,
    required this.content,
    required this.headerBuilder,
    required this.onHistory,
    required this.onTip,
    this.bingo,
  });

  final Widget content;
  final Widget Function(double inset, bool split) headerBuilder;
  final Widget? bingo;
  final VoidCallback onHistory;
  final VoidCallback onTip;

  @override
  State<VipPageView> createState() => _VipPageViewState();
}

class _VipPageViewState extends State<VipPageView>
    with SingleTickerProviderStateMixin {
  late final _fold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  double _anchor = 0;
  bool _stacked = false;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion && _fold.isAnimating) _fold.value = _stacked ? 1 : 0;
  }

  @override
  void dispose() {
    _fold.dispose();
    super.dispose();
  }

  void _trackScroll(ScrollMetrics metrics, double threshold) {
    // Ignore overscroll bounce and tiny reversals of a finger or trackpad.
    final offset =
        metrics.pixels.clamp(metrics.minScrollExtent, metrics.maxScrollExtent);
    if (_stacked) {
      if (offset > _anchor) _anchor = offset;
      if (offset > metrics.minScrollExtent && _anchor - offset < threshold) {
        return;
      }
    } else {
      if (offset < _anchor) _anchor = offset;
      if (offset == metrics.minScrollExtent ||
          (offset < metrics.maxScrollExtent && offset - _anchor < threshold)) {
        return;
      }
    }
    _anchor = offset;
    _stacked = !_stacked;
    if (_reduceMotion) {
      _fold.value = _stacked ? 1 : 0;
    } else if (_stacked) {
      _fold.forward();
    } else {
      _fold.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final spacing = tokens.spacing;
    final wide = MediaQuery.sizeOf(context).width >= kBreakpointMedium;
    final gutter = wide ? spacing.lg : spacing.md;
    return Scaffold(
      backgroundColor: tokens.background.home,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SafeArea(
        top: false,
        bottom: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: HomePageScaffold.maxContentWidth + 2 * gutter),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: AnimatedBuilder(
              animation: _fold,
              builder: (context, _) => VipFloatingActions(
                progress: _fold.value,
                onHistory: widget.onHistory,
                onTip: widget.onTip,
              ),
            ),
          ),
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: tokens.vip.memberBackground),
        child: SafeArea(
          bottom: false,
          child: SizedBox.expand(
            child: _scrollView(
              spacing: spacing,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: HomePageScaffold.maxContentWidth + 2 * gutter),
                  child: LayoutBuilder(builder: (context, bounds) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final contentWidth = bounds.maxWidth - 2 * gutter;
                    final split = contentWidth >= 744 * scale.clamp(1.0, 2.0);
                    final headerWidth = split
                        ? (contentWidth * .30).clamp(264.0, 376.0).toDouble() +
                            2 * gutter
                        : bounds.maxWidth;
                    // The header already includes the first part of the desktop gutter.
                    final gap = split
                        ? spacing.xl - gutter
                        : wide
                            ? spacing.xl
                            : widget.bingo == null
                                ? spacing.xs
                                : spacing.sm + spacing.xs;
                    return Flex(
                      direction: split ? Axis.horizontal : Axis.vertical,
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                            width: headerWidth,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                widget
                                    .headerBuilder(gutter, split)
                                    .vipEntrance(),
                                if (widget.bingo != null) ...[
                                  SizedBox(height: spacing.md),
                                  Padding(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: gutter),
                                      child: widget.bingo!),
                                ],
                              ],
                            )),
                        SizedBox(
                            width: split ? gap : 0, height: split ? 0 : gap),
                        SizedBox(
                            width: split
                                ? bounds.maxWidth - headerWidth - gap
                                : bounds.maxWidth,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(split ? 0 : gutter,
                                  split ? gutter : 0, gutter, 0),
                              child: widget.content,
                            )),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _scrollView({required FFSpacing spacing, required Widget child}) {
    // Only the end of the list needs clearance. Keep the viewport full height
    // while the two actions float over it, including during their transition.
    final stackedHeight =
        VipFloatingActions.height + VipFloatingActions.lift(1, spacing.sm);
    final endPadding = MediaQuery.paddingOf(context).bottom +
        kFloatingActionButtonMargin +
        stackedHeight +
        spacing.sm;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (event) {
        if (event.depth == 0 && event.metrics.extentBefore == 0) {
          _trackScroll(event.metrics, spacing.md);
        }
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (event) {
          if (event.depth == 0 && event.metrics.axis == Axis.vertical) {
            _trackScroll(event.metrics, spacing.md);
          }
          return false;
        },
        child: SingleChildScrollView(
          key: const PageStorageKey('vip-scroll'),
          padding: EdgeInsets.only(bottom: endPadding),
          child: child,
        ),
      ),
    );
  }
}

class _LatestPrediction extends StatefulWidget {
  const _LatestPrediction({super.key, required this.expires});
  final DateTime expires;

  @override
  State<_LatestPrediction> createState() => _LatestPredictionState();
}

class _LatestPredictionState extends State<_LatestPrediction> {
  late Stream<PredictionRecord?> _stream = _watchLatest();

  // Keep the released date ordering and limit. StreamBuilder also needs the
  // original error event to offer a retry when this subscription fails.
  Stream<PredictionRecord?> _watchLatest() => PredictionRecord.collection
      .orderBy('date', descending: true)
      .limit(1)
      .snapshots()
      .map((snapshot) => snapshot.docs.isEmpty
          ? null
          : PredictionRecord.fromSnapshot(snapshot.docs.first));

  @override
  Widget build(BuildContext context) {
    final strings = FFLocalizations.of(context);
    return StreamBuilder<PredictionRecord?>(
      key: ObjectKey(_stream),
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _VipStatus(
            message: strings.getText('viphsterd'),
            onRetry: () => setState(() => _stream = _watchLatest()),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _VipStatus();
        }
        final prediction = snapshot.data;
        if (prediction == null) {
          return _VipStatus(
              message: strings.getVariableText(
            frText: 'Aucune prédiction disponible.',
            enText: 'No predictions available.',
            crText: 'Pa gen prediksyon disponib.',
          ));
        }
        return VipPredictionPanel(
            prediction: prediction, expires: widget.expires);
      },
    );
  }
}

/// Profile loading, prediction loading, empty and recoverable errors share a footprint.
class _VipStatus extends StatelessWidget {
  const _VipStatus({this.message, this.onRetry});

  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    return Container(
      decoration: tokens.home.panel,
      padding: EdgeInsets.all(tokens.spacing.lg),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (message == null)
          CircularProgressIndicator(
            color: tokens.home.amethystGlow,
            semanticsLabel: strings.getVariableText(
              frText: 'Chargement',
              enText: 'Loading',
              crText: 'Ap chaje',
            ),
          )
        else ...[
          Icon(
              onRetry == null
                  ? Icons.calendar_today_outlined
                  : Icons.cloud_off_rounded,
              color: tokens.home.mutedText),
          SizedBox(height: tokens.spacing.sm),
          Text(message!,
              style: tokens.vip.typography.supporting
                  .copyWith(color: tokens.home.mutedText),
              textAlign: TextAlign.center),
          if (onRetry != null)
            TextButton(
              key: const ValueKey('vip-prediction-retry'),
              onPressed: onRetry,
              style: TextButton.styleFrom(
                  textStyle: tokens.vip.typography.action,
                  foregroundColor: tokens.home.amethystGlow,
                  minimumSize: const Size.square(kMinInteractiveDimension)),
              child: Text(strings.getText('viphstrty')),
            ),
        ],
      ]),
    );
  }
}
