import 'dart:async';

import '/auth/firebase_auth/auth_util.dart';
import '/autres/bingo/bingo/bingo_dialog.dart';
import '/autres/bingo/bingo/bingo_story_button.dart';
import '/autres/bingo/bingo/bingo_status_pages.dart';
import '/autres/bingo/bingo/bingo_screen_confetti.dart';
import '/backend/backend.dart';
import '/community/community_story_composer.dart';
import '/community/community_story_link.dart';
import '/community/community_visibility.dart';
import '/components/home_feature_section.dart';
import '/components/home_header_actions.dart';
import '/components/home_page_scaffold.dart';
import '/components/home_stories_rail.dart';
import '/components/rappel_fin_abonnement_widget.dart';
import '/components/tirages_home_widget.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import '/services/engagement_service.dart';
import '/services/vip_clock.dart';
import '/support/support_conversation.dart';
import '/youtube/youtube_feed_service.dart';
import '/youtube/youtube_story.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'android_test_browser.dart'
    if (dart.library.js_interop) 'android_test_browser_web.dart';
import 'android_test_invitation.dart';
import 'home_bingo.dart';
import 'home_model.dart';
export 'home_model.dart';

class HomeWidget extends StatefulWidget {
  const HomeWidget(
      {super.key, this.inTabShell = false, this.bingoId, this.bingoTicket = 0});

  final int bingoTicket;

  final bool inTabShell;
  final String? bingoId;

  static String routeName = 'Home';
  static String routePath = '/home';

  @override
  State<HomeWidget> createState() => _HomeWidgetState();
}

class _HomeWidgetState extends State<HomeWidget> with WidgetsBindingObserver {
  late HomeModel _model;

  StreamSubscription<UserRecord?>? _subscriptionReminderSubscription;
  StreamSubscription<SupportConversation?>? _supportConversationSubscription;
  StreamSubscription<List<BingoRecord>>? _bingoStoriesSubscription;
  StreamSubscription<DateTime?>? _subscriptionClock;
  Timer? _bingoExpirationTimer;
  List<BingoRecord> _bingoRecords = const [];
  DateTime? _latestSubscriptionExpiration;
  bool _homeDialogsReady = false;
  bool _showingPlayInvitation = false;
  bool _subscriptionReminderHandled = false;
  bool _refreshingYoutubeStories = false;
  bool _youtubeStoriesLoading = true;
  bool _youtubeStoriesLoadFailed = false;
  bool _youtubeStoriesViewed = false;
  final _supportRepository = SupportConversationRepository();
  SupportConversation? _supportConversation;
  String _supportSubscriptionUid = '';
  int _supportShakeTrigger = 0;
  bool _bingoInitialSnapshotHandled = false;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _model = createModel(context, () => HomeModel());
    _updateSubscriptionExpiration(currentUserDocument?.endSub);
    _subscriptionReminderSubscription = authenticatedUserStream.listen((user) {
      _subscribeToSupportConversation(currentUserUid);
      _updateSubscriptionExpiration(user?.endSub);
    });
    _subscribeToSupportConversation(currentUserUid);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(recordDailyEngagement(userReference: currentUserReference));
      unawaited(_loadYoutubeStories());
      unawaited(_loadBetaFeatures());
    });

    logFirebaseEvent('screen_view', parameters: {'screen_name': 'Home'});
    // On page load action.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      BingoScreenConfetti.warmUp(context);
      unawaited(_initializeBingoStories());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BingoScreenConfetti.releaseWarmup();
    _bingoExpirationTimer?.cancel();
    unawaited(_subscriptionClock?.cancel());
    unawaited(_bingoStoriesSubscription?.cancel());
    unawaited(_subscriptionReminderSubscription?.cancel());
    unawaited(_supportConversationSubscription?.cancel());
    _model.dispose();

    super.dispose();
  }

  void _subscribeToSupportConversation(String uid) {
    if (_supportSubscriptionUid == uid &&
        (_supportConversationSubscription != null || uid.isEmpty)) {
      return;
    }
    unawaited(_supportConversationSubscription?.cancel());
    _supportConversationSubscription = null;
    _supportSubscriptionUid = uid;
    _supportConversation = null;
    if (uid.isEmpty) {
      if (mounted) safeSetState(() {});
      return;
    }

    _supportConversationSubscription =
        _supportRepository.watchConversation(uid).listen(
      (conversation) {
        final previousLastMessageId =
            _supportConversation?.data['last_message_id'];
        final latestLastMessageId = conversation?.data['last_message_id'];
        if ((conversation?.pendingAdminMessages ?? 0) > 0 &&
            latestLastMessageId != null &&
            latestLastMessageId != previousLastMessageId) {
          _supportShakeTrigger++;
        }
        _supportConversation = conversation;
        if (mounted) safeSetState(() {});
      },
      onError: (Object error) {
        debugPrint('Support conversation stream error: $error');
        if (mounted) {
          _supportConversation = null;
          safeSetState(() {});
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(recordDailyEngagement(userReference: currentUserReference));
      unawaited(_loadYoutubeStories());
      safeSetState(() {});
    }
  }

  Future<void> _initializeBingoStories() async {
    logFirebaseEvent('HOME_PAGE_Home_ON_INIT_STATE');
    logFirebaseEvent('Home_bingorequette');
    if (_bingoStoriesSubscription != null) return;
    _bingoStoriesSubscription = watchHomeBingos(getCurrentTimestamp).listen(
      (records) {
        final isInitialSnapshot = !_bingoInitialSnapshotHandled;
        _bingoInitialSnapshotHandled = true;
        unawaited(
          _handleBingoRecords(
            records,
            showAutomaticDialog: isInitialSnapshot,
          ),
        );
      },
      onError: (Object error) {
        debugPrint('Bingo story stream error: $error');
        if (!_bingoInitialSnapshotHandled) {
          _bingoInitialSnapshotHandled = true;
          unawaited(_finishHomeDialogInitialization());
        }
      },
    );
  }

  Future<void> _handleBingoRecords(
    List<BingoRecord> records, {
    required bool showAutomaticDialog,
  }) async {
    await _applyBingoRecords(
      records,
      showAutomaticDialog: showAutomaticDialog && widget.bingoId == null,
    );
    if (showAutomaticDialog) await _finishHomeDialogInitialization();
  }

  Future<void> _finishHomeDialogInitialization() async {
    if (!mounted || _homeDialogsReady) return;
    final id = widget.bingoId;
    if (id != null && id.trim().isNotEmpty && !id.contains('/')) {
      try {
        final bingo = await readActiveBingoForNotification(
            BingoRecord.collection.doc(id));
        if (!mounted) return;
        if (bingo != null && ModalRoute.of(context)?.isCurrent == true) {
          await showBingoDialog(
              context: context,
              bingos: [bingo],
              initialTicket: widget.bingoTicket);
          if (!mounted) return;
          if (FFAppState().bingo.doc == bingo.reference) {
            FFAppState().updateBingoStruct((current) => current..vue = true);
            safeSetState(() {});
          }
        }
      } catch (error) {
        debugPrint('Bingo notification could not be opened: $error');
      }
      if (!mounted) return;
    }
    _homeDialogsReady = true;
    await _maybeShowSubscriptionExpirationReminder();
    if (!mounted ||
        !canOfferPlayTest ||
        widget.bingoId != null ||
        _subscriptionReminderHandled ||
        !loggedIn ||
        currentUserUid.isEmpty) {
      return;
    }
    final invitation = AndroidTestInvitation(FFAppState().prefs, currentUserUid);
    if (!invitation.isDue(currentUser?.email, DateTime.now())) return;
    _showingPlayInvitation = true;
    try {
      await invitation.show(context);
    } finally {
      _showingPlayInvitation = false;
    }
    // The VIP clock or the existing profile stream may have updated meanwhile.
    if (mounted) await _maybeShowSubscriptionExpirationReminder();
  }

  Future<void> _applyBingoRecords(
    List<BingoRecord> records, {
    bool showAutomaticDialog = false,
  }) async {
    if (!mounted) return;
    final now = getCurrentTimestamp;
    _bingoRecords = List.unmodifiable(records);
    _model.bingooutput = records.firstOrNull;
    FFAppState().activeBingoStories = _activeBingoRecords(now);
    _scheduleBingoExpirationRefresh(now);

    final latest = _model.bingooutput;
    if (latest?.hasDate() ?? false) {
      if (FFAppState().bingo.date != latest?.date ||
          FFAppState().bingo.doc != latest?.reference) {
        logFirebaseEvent('Home_update_app_state');
        FFAppState().updateBingoStruct(
          (bingo) => bingo
            ..date = latest?.date
            ..vue = false
            ..doc = latest?.reference
            ..gagner = null
            ..refGain = null
            ..dataStack = latest!.dataStack.toList()
            ..expiration = latest.expiration,
        );
      }
    } else if (FFAppState().bingo.hasDate()) {
      logFirebaseEvent('Home_update_app_state');
      FFAppState().bingo = BingoStruct();
    }
    safeSetState(() {});

    final latestIsActive = latest != null &&
        FFAppState()
            .activeBingoStories
            .any((record) => record.reference == latest.reference);
    if (!showAutomaticDialog ||
        !latestIsActive ||
        FFAppState().bingo.vue ||
        !mounted) {
      return;
    }

    logFirebaseEvent('Home_alert_dialog');
    await showBingoDialog(
        context: context, bingos: FFAppState().activeBingoStories);
    if (!mounted) return;
    logFirebaseEvent('Home_update_app_state');
    FFAppState().updateBingoStruct((bingo) => bingo..vue = true);
    safeSetState(() {});
  }

  List<BingoRecord> _activeBingoRecords(DateTime now) => _bingoRecords
      .where(
        (record) => isBingoActive(
          bingoDate: record.date,
          expiration: record.expiration,
          now: now,
        ),
      )
      .toList(growable: false);

  void _scheduleBingoExpirationRefresh(DateTime now) {
    _bingoExpirationTimer?.cancel();
    final nextExpiration = _bingoRecords
        .map((record) => record.expiration)
        .whereType<DateTime>()
        .where((expiration) => !expiration.isBefore(now))
        .minOrNull;
    if (nextExpiration == null) return;

    _bingoExpirationTimer = Timer(
      nextExpiration.difference(now) + const Duration(milliseconds: 1),
      () {
        if (!mounted) return;
        final refreshedAt = getCurrentTimestamp;
        FFAppState().activeBingoStories = _activeBingoRecords(refreshedAt);
        _scheduleBingoExpirationRefresh(refreshedAt);
        safeSetState(() {});
      },
    );
  }

  void _updateSubscriptionExpiration(DateTime? expiration) {
    if (_latestSubscriptionExpiration == expiration) return;
    _latestSubscriptionExpiration = expiration;
    _subscriptionReminderHandled = false;
    unawaited(_subscriptionClock?.cancel());
    _subscriptionClock = VipClock.instance.watch(expiration).listen((_) {
      if (!mounted) return;
      safeSetState(() {});
      unawaited(_maybeShowSubscriptionExpirationReminder());
    });
  }

  Future<void> _maybeShowSubscriptionExpirationReminder() async {
    final expiration = _latestSubscriptionExpiration;
    final now = VipClock.instance.now;
    if (!mounted ||
        now == null ||
        !_homeDialogsReady ||
        _showingPlayInvitation ||
        _subscriptionReminderHandled ||
        expiration == null ||
        !shouldShowSubscriptionExpirationReminder(
          expiration: expiration,
          now: now,
        )) {
      return;
    }

    _subscriptionReminderHandled = true;
    logFirebaseEvent('HOME_SUB_EXPIRY_REMINDER_SHOWN');
    final shouldRenew = await showDialog<bool>(
      context: context,
      barrierColor: FlutterFlowTheme.of(context)
          .primaryBackground
          .withValues(alpha: 0.78),
      builder: (dialogContext) => Dialog(
        elevation: 0.0,
        insetPadding: EdgeInsets.all(
          FlutterFlowTheme.of(dialogContext).designToken.spacing.md,
        ),
        backgroundColor: Colors.transparent,
        child: RappelFinAbonnementWidget(
          expiration: expiration,
          onRenew: () => Navigator.of(dialogContext).pop(true),
          onDismiss: () => Navigator.of(dialogContext).pop(false),
        ),
      ),
    );

    if (!mounted || shouldRenew != true) {
      return;
    }

    logFirebaseEvent('HOME_SUB_EXPIRY_REMINDER_RENEW');
    context.pushNamed(UpgradeWidget.routeName);
  }

  Future<void> _loadYoutubeStories() async {
    if (!mounted || _refreshingYoutubeStories) return;
    _refreshingYoutubeStories = true;
    final now = getCurrentTimestamp;
    safeSetState(() {
      _model.youtubeStories = youtubeVideosPublishedWithin(
        _model.youtubeStories,
        now: now,
      );
      _youtubeStoriesLoading = _model.youtubeStories.isEmpty;
      _youtubeStoriesLoadFailed = false;
    });
    try {
      final videos = await loadYoutubeStoryVideos(
        fallbackTitle: FFLocalizations.of(context).getText('ytfallback'),
        now: now,
        onCachedVideos: (cached) {
          if (!mounted) return;
          safeSetState(() {
            _model.youtubeStories = cached;
            _youtubeStoriesLoading = false;
          });
        },
      );
      if (!mounted) {
        return;
      }

      safeSetState(() {
        _model.youtubeStories = videos;
        _youtubeStoriesLoading = false;
        _youtubeStoriesLoadFailed = false;
      });
    } catch (error) {
      debugPrint('YouTube story feed error: $error');
      if (mounted) {
        safeSetState(() {
          _youtubeStoriesLoading = false;
          _youtubeStoriesLoadFailed = true;
        });
      }
    } finally {
      _refreshingYoutubeStories = false;
    }
  }

  Future<void> _loadBetaFeatures() async {
    final loadedAt = getCurrentTimestamp;
    if (!FFAppState().shouldRefreshBetaFeatures(loadedAt)) return;
    try {
      logFirebaseEvent('Home_Betafeatures');
      final beta = await querySettingsRecordOnce(
        singleRecord: true,
      ).then((settings) => settings.firstOrNull);
      if (!mounted) {
        return;
      }

      _model.beta = beta;
      FFAppState().markBetaFeaturesFetched(loadedAt);
      if (beta?.betaFeatures != FFAppState().betaFeatures) {
        logFirebaseEvent('Home_betaFeatures');
        FFAppState().betaFeatures = BetaFeaturesStruct(
          stories: valueOrDefault<bool>(
            beta?.betaFeatures.stories,
            false,
          ),
          statsBingo: valueOrDefault<bool>(
            beta?.betaFeatures.statsBingo,
            false,
          ),
        );
        safeSetState(() {});
      }
    } catch (error) {
      debugPrint('Home beta feature loading skipped: $error');
    }
  }

  Widget? _buildStoriesRail(BuildContext context) {
    final enabled =
        context.watch<CommunityVisibility>() == CommunityVisibility.enabled;
    final statusCount = FFAppState().activeBingoStories.fold<int>(0,
        (total, bingo) => total + bingoStatusResults(bingo.dataStack).length);
    final rail = HomeStoriesRail(
      communityEnabled: enabled,
      onPublish: () async {
        final id = await showCommunityStoryComposer(context);
        if (id == null ||
            !context.mounted ||
            context.read<CommunityVisibility>() !=
                CommunityVisibility.enabled) {
          return;
        }
        await context
            .pushNamed(communityStoryRouteName, queryParameters: {'story': id});
      },
      onCommunity: () => context.pushNamed(communityStoryRouteName),
      loading: _youtubeStoriesLoading,
      loadFailed: _youtubeStoriesLoadFailed,
      onRetry: () => unawaited(_loadYoutubeStories()),
      stories: [
        if (isBingoStoryCollectionAvailable(
          activeStoryCount: statusCount,
        ))
          BingoStoryButton(
            viewed: FFAppState().bingo.vue,
            storyCount: statusCount,
            onTap: () async {
              logFirebaseEvent(
                'HOME_PAGE_bingo_story_ON_TAP',
              );
              await showBingoDialog(
                context: context,
                bingos: FFAppState()
                    .activeBingoStories
                    .where(
                      (record) => isBingoActive(
                        bingoDate: record.date,
                        expiration: record.expiration,
                        now: getCurrentTimestamp,
                      ),
                    )
                    .toList(growable: false),
              );
            },
          ),
        if (_model.youtubeStories.isNotEmpty)
          YoutubeStoryButton(
            video: _model.youtubeStories.first,
            viewed: _youtubeStoriesViewed,
            storyCount: _model.youtubeStories.length,
            onTap: () async {
              logFirebaseEvent(
                'HOME_PAGE_youtube_story_ON_TAP',
              );
              await showYoutubeStoryDialog(
                context: context,
                videos: _model.youtubeStories,
              );
              if (mounted) {
                safeSetState(
                  () => _youtubeStoriesViewed = true,
                );
              }
            },
          ),
      ],
    );
    return rail.hasContent ? rail : null;
  }

  @override
  Widget build(BuildContext context) {
    context.watch<FFAppState>();

    final vipNow = VipClock.instance.now;
    return HomePageScaffold(
      scaffoldKey: scaffoldKey,
      inTabShell: widget.inTabShell,
      support: HomeSupportFab(
        messageCount: _supportConversation?.pendingAdminMessages ?? 0,
        shakeTrigger: _supportShakeTrigger,
        onSupport: () async {
          logFirebaseEvent(
            'HOME_PAGE_support_agent_ICN_ON_TAP',
          );
          logFirebaseEvent('IconButton_navigate_to');
          await context.pushNamed(
            CustomerserviceWidget.routeName,
          );
        },
      ),
      sections: [
        if (vipNow != null &&
            isSubscriptionExpired(
              expiration: _latestSubscriptionExpiration,
              now: vipNow,
            ))
          ExpiredSubscriptionCard(
            onRenew: () {
              logFirebaseEvent(
                'HOME_EXPIRED_SUB_RENEW',
              );
              context.pushNamed(UpgradeWidget.routeName);
            },
          ),
        HomeFeatureSection(
          key: const ValueKey('home-features'),
          stories: _buildStoriesRail(context),
          onViewResults: () {
            logFirebaseEvent('HOME_VIEW_RESULTS_ON_TAP');
            context.pushNamed(TiragesWidget.routeName);
          },
          onVip: () {
            logFirebaseEvent('HOME_PAGE_membership_ON_TAP');
            logFirebaseEvent('membership_navigate_to');
            context.pushNamed(VipWidget.routeName);
          },
          onChance: () {
            logFirebaseEvent('HOME_PAGE_croixChance_ON_TAP');
            logFirebaseEvent('croixChance_navigate_to');
            context.pushNamed(CroixWidget.routeName);
          },
          onVideo: () {
            logFirebaseEvent('HOME_PAGE_ytube_ON_TAP');
            logFirebaseEvent('ytube_navigate_to');
            context.pushNamed(YoutubeWidget.routeName);
          },
          onSaints: () => context.pushNamed(TchalaWidget.saintsRouteName),
          onTchala: () => context.pushNamed(TchalaWidget.routeName),
          onHistory: () => context.pushNamed(VipHistoryWidget.routeName),
          draws: wrapWithModel(
            model: _model.tiragesHomeModel,
            updateCallback: () => safeSetState(() {}),
            child: const TiragesHomeWidget(),
          ),
        ),
      ],
    );
  }
}
