import 'dart:async';

import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/stories/story_viewer_shell.dart';
import '/settings/authentification/authentification_widget.dart';
import 'package:flutter/material.dart';

import 'bingo_ball_backdrop.dart';
import 'bingo_comment_service.dart';
import 'bingo_public_comments_sheet.dart';
import 'bingo_reaction_dialog.dart';
import 'bingo_reaction_service.dart';
import 'bingo_screen_confetti.dart';
import 'bingo_shareable_story.dart';
import 'bingo_reaction_button.dart';
import 'bingo_story_button.dart';
import 'bingo_status_pages.dart';
import 'bingo_widget.dart';

const bingoStatusAspectRatio = cholotoStoryAspectRatio;
const bingoStatusMobileBreakpoint = cholotoStoryMobileBreakpoint;
const bingoStatusDuration = Duration(seconds: 15);

// Original 400x400 card, including its 4px Card margin and 10px side padding.
const bingoCardPresentationSize = Size(428.0, 408.0);

typedef BingoCommentSubmitter = Future<void> Function(
  String comment,
  DocumentReference? bingoReference,
);

typedef BingoReactionUpdater = Future<BingoReactionUpdate> Function({
  required BingoStruct bingo,
  required BingoReaction requestedReaction,
  required bool updateCurrentState,
});

class BingoStatusFrame extends StatelessWidget {
  const BingoStatusFrame({
    super.key,
    required this.child,
    this.onClose,
    this.publishedAt,
    this.selectedReaction,
    this.onReaction,
    this.reactionPending = false,
    this.reactionReference,
    this.onCommentPressed,
    this.commentPending = false,
    this.commentFeedback,
    this.commentFeedbackIsError = false,
    this.commentStatus,
    this.onViewComments,
    this.commentCount,
    this.commentPreview,
    this.storyCount = 0,
    this.currentStoryIndex = 0,
    this.progressAnimation,
    this.onPreviousStory,
    this.onNextStory,
    this.onPause,
    this.onResume,
  });

  final Widget child;
  final VoidCallback? onClose;
  final DateTime? publishedAt;
  final BingoReaction? selectedReaction;
  final ValueChanged<BingoReaction>? onReaction;
  final bool reactionPending;
  final DocumentReference? reactionReference;
  final VoidCallback? onCommentPressed;
  final bool commentPending;
  final String? commentFeedback;
  final bool commentFeedbackIsError;
  final BingoCommentStatus? commentStatus;
  final VoidCallback? onViewComments;
  final int? commentCount;
  final BingoPublicComment? commentPreview;
  final int storyCount;
  final int currentStoryIndex;
  final Animation<double>? progressAnimation;
  final VoidCallback? onPreviousStory;
  final VoidCallback? onNextStory;
  final VoidCallback? onPause;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final localizations =
        Localizations.of<FFLocalizations>(context, FFLocalizations);
    String localized(String key, String fallback) =>
        localizations?.getText(key) ?? fallback;
    final navigationEnabled = onPreviousStory != null || onNextStory != null;
    Widget present(Widget content, {Key? key}) {
      final box = SizedBox(
        key: key,
        width: bingoCardPresentationSize.width,
        height: bingoCardPresentationSize.height,
        child: content,
      );
      // Lay out live ticket text at the actual phone width. Custom story
      // content uses the original fixed canvas and scale-down behavior.
      return Center(
        child: content is BingoWidget
            ? box
            : FittedBox(fit: BoxFit.scaleDown, child: box),
      );
    }

    final content = child;
    final shareable = content is BingoShareableStory;
    Widget? engagement({Widget? shareButton}) => shareButton != null ||
            onReaction != null ||
            onCommentPressed != null ||
            onViewComments != null
        ? _BingoStoryEngagementBar(
            shareButton: shareButton,
            reactionReference: reactionReference,
            selectedReaction: selectedReaction,
            reactionEnabled: !reactionPending,
            onReaction: onReaction,
            commentEnabled: !commentPending,
            onCommentPressed: onCommentPressed,
            commentFeedback: commentFeedback,
            commentFeedbackIsError: commentFeedbackIsError,
            commentStatus: commentStatus,
            onViewComments: onViewComments,
            commentCount: commentCount,
            commentPreview: commentPreview,
          )
        : null;
    final viewer = StoryViewerShell(
      frameKey: const ValueKey('bingo-status-frame'),
      keyPrefix: 'bingo',
      background: const BingoStoryBackdrop(),
      title: localized('bingo_story_label', 'Bingo'),
      avatar: Container(
        padding: EdgeInsets.all(theme.designToken.spacing.xs),
        decoration: BoxDecoration(
          color: theme.primary,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: Image.asset(
            'assets/images/bg_bingo_-_Moyenne.jpeg',
            fit: BoxFit.cover,
            color: FFVipJewel.amethyst.light,
            colorBlendMode: BlendMode.color,
            excludeFromSemantics: true,
          ),
        ),
      ),
      publishedAt: publishedAt,
      storyCount: storyCount,
      currentStoryIndex: currentStoryIndex,
      progressAnimation:
          progressAnimation ?? const AlwaysStoppedAnimation<double>(0.0),
      navigationEnabled: navigationEnabled,
      navigationAboveChild: true,
      foregroundChild: shareable
          ? content.withLayout((poster, shareButton) => _BingoStoryBody(
                headerHeight: publishedAt != null
                    ? max(
                        kMinInteractiveDimension,
                        MediaQuery.textScalerOf(context)
                            .scale(kMinInteractiveDimension))
                    : onClose != null
                        ? kMinInteractiveDimension
                        : 0,
                footer: engagement(shareButton: shareButton)!,
                poster: poster,
              ))
          : null,
      showHeader: publishedAt != null,
      showClose: onClose != null,
      onPreviousStory: onPreviousStory ?? () {},
      onNextStory: onNextStory ?? () {},
      onClose: onClose ?? () {},
      onPause: onPause,
      onResume: onResume,
      previousLabel: localized('bingo_story_previous', 'Previous Bingo'),
      nextLabel: localized('bingo_story_next', 'Next Bingo'),
      closeLabel: localized('story_close', 'Close'),
      bottomOverlay: shareable ? null : engagement(),
      child: shareable
          ? const SizedBox.shrink()
          : present(child, key: const ValueKey('bingo-status-content-area')),
    );
    return BingoScreenConfetti(storyId: currentStoryIndex, child: viewer);
  }
}

/// The artwork uses the free space above the bottom action group.
class _BingoStoryBody extends StatelessWidget {
  const _BingoStoryBody({
    required this.headerHeight,
    required this.footer,
    required this.poster,
  });

  final double headerHeight;
  final Widget footer;
  final Widget poster;

  @override
  Widget build(BuildContext context) {
    final spacing = FlutterFlowTheme.of(context).designToken.spacing;
    return SafeArea(
      child: Column(children: [
        if (headerHeight > 0) SizedBox(height: spacing.md * 2 + headerHeight),
        Expanded(child: LayoutBuilder(builder: (context, viewport) {
          return Column(children: [
            Expanded(
                child: Padding(
              padding: EdgeInsets.symmetric(horizontal: spacing.md),
              child: Center(child: poster),
            )),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: viewport.maxHeight * .60),
              child: SingleChildScrollView(reverse: true, child: footer),
            ),
          ]);
        })),
      ]),
    );
  }
}

class _BingoStoryEngagementBar extends StatelessWidget {
  const _BingoStoryEngagementBar({
    this.shareButton,
    required this.reactionReference,
    required this.selectedReaction,
    required this.reactionEnabled,
    required this.onReaction,
    required this.commentEnabled,
    required this.onCommentPressed,
    required this.commentFeedback,
    required this.commentFeedbackIsError,
    required this.commentStatus,
    required this.onViewComments,
    required this.commentCount,
    required this.commentPreview,
  });

  final Widget? shareButton;
  final DocumentReference? reactionReference;
  final BingoReaction? selectedReaction;
  final bool reactionEnabled;
  final ValueChanged<BingoReaction>? onReaction;
  final bool commentEnabled;
  final VoidCallback? onCommentPressed;
  final String? commentFeedback;
  final bool commentFeedbackIsError;
  final BingoCommentStatus? commentStatus;
  final VoidCallback? onViewComments;
  final int? commentCount;
  final BingoPublicComment? commentPreview;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final localizations = FFLocalizations.of(context);
    final feedbackColor = commentFeedbackIsError ? theme.error : theme.success;
    final commentAction = onCommentPressed ?? onViewComments;
    final adminInteractionAction = onViewComments ?? commentAction;
    final commentHint = localizations.getText('bingo_comment_short');

    return SafeArea(
      child: Align(
        alignment: AlignmentDirectional.bottomEnd,
        child: Container(
          padding: EdgeInsetsDirectional.fromSTEB(
            tokens.spacing.md,
            tokens.spacing.lg,
            tokens.spacing.md,
            tokens.spacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (commentStatus?.hasAdminInteraction ?? false) ...[
                _BingoAdminInteractionCard(
                  status: commentStatus!,
                  onTap: adminInteractionAction,
                ),
                SizedBox(height: tokens.spacing.sm),
              ],
              if (commentFeedback != null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Container(
                    key: ValueKey(
                      commentFeedbackIsError
                          ? 'bingo-story-comment-error'
                          : 'bingo-story-comment-success',
                    ),
                    constraints: const BoxConstraints(maxWidth: 320.0),
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: tokens.spacing.md,
                      vertical: tokens.spacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: feedbackColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(tokens.radius.full),
                      border: Border.all(
                        color: feedbackColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          commentFeedbackIsError
                              ? Icons.error_outline
                              : Icons.check_circle_outline,
                          color: feedbackColor,
                          size: 18.0,
                        ),
                        SizedBox(width: tokens.spacing.sm),
                        Flexible(
                          child: Text(
                            commentFeedback!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.labelMedium.copyWith(
                              color: theme.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: tokens.spacing.sm),
              ],
              if (commentPreview != null) ...[
                _BingoCommentPreview(
                  comment: commentPreview!,
                  onTap: onViewComments,
                ),
                SizedBox(height: tokens.spacing.xs),
              ],
              if ((commentCount ?? 0) > 0 && onViewComments != null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const ValueKey('bingo-story-comments-preview-open'),
                    onPressed: onViewComments,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.secondaryText,
                      minimumSize: const Size(48.0, 40.0),
                      padding: EdgeInsetsDirectional.symmetric(
                        horizontal: tokens.spacing.sm,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      '${localizations.getText('bingo_comments_view_all')} · $commentCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.labelMedium.copyWith(
                        color: theme.secondaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: tokens.spacing.xs),
              ],
              if (shareButton != null) ...[
                shareButton!,
                if (onReaction != null || commentAction != null)
                  SizedBox(height: tokens.spacing.sm),
              ],
              if (onReaction != null)
                BingoReactionButton(
                  key: const ValueKey('bingo-story-reactions'),
                  inline: true,
                  reference: reactionReference,
                  selectedReaction: selectedReaction,
                  enabled: reactionEnabled,
                  onReaction: onReaction!,
                ),
              if (commentAction != null) ...[
                if (onReaction != null) SizedBox(height: tokens.spacing.sm),
                Material(
                  key: const ValueKey('bingo-story-comments-open'),
                  color: theme.primaryBackground,
                  borderRadius: BorderRadius.circular(tokens.radius.full),
                  clipBehavior: Clip.antiAlias,
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: tokens.vip.felt,
                      borderRadius: BorderRadius.circular(tokens.radius.full),
                      border: Border.all(color: tokens.vip.illustrationBorder),
                    ),
                    child: InkWell(
                      key: const ValueKey('bingo-story-comment-open'),
                      onTap: commentEnabled ? commentAction : null,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                            minHeight: kMinInteractiveDimension),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: tokens.spacing.md,
                              vertical: tokens.spacing.sm),
                          child: Row(children: [
                            Icon(Icons.chat_bubble_outline_rounded,
                                size: 20, color: tokens.home.amethystGlow),
                            SizedBox(width: tokens.spacing.sm),
                            Expanded(
                                child: Text(commentHint,
                                    style: theme.labelLarge.copyWith(
                                        color: commentEnabled
                                            ? theme.primaryText
                                            : theme.secondaryText))),
                            Icon(Icons.chevron_right_rounded,
                                size: 20, color: tokens.home.amethystGlow),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BingoCommentPreview extends StatelessWidget {
  const _BingoCommentPreview({
    required this.comment,
    required this.onTap,
  });

  final BingoPublicComment comment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final localizations = FFLocalizations.of(context);
    final isOwned = comment.isOwnedBy(currentUserUid);

    return Semantics(
      button: onTap != null,
      child: Material(
        key: const ValueKey('bingo-story-comment-preview'),
        color: theme.primaryBackground.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(tokens.radius.sm),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: theme.secondaryBackground.withValues(alpha: 0.48),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: tokens.spacing.sm,
              vertical: tokens.spacing.xs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsetsDirectional.only(top: tokens.spacing.xs),
                  child: BingoCommentAvatar(
                    key: const ValueKey('bingo-story-comment-preview-avatar'),
                    comment: comment,
                    radius: 11.0,
                  ),
                ),
                SizedBox(width: tokens.spacing.sm),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        if (isOwned)
                          TextSpan(
                            text:
                                '${localizations.getText('bingo_comment_you')}  ',
                            style: theme.bodySmall.copyWith(
                              color: theme.primaryText,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        TextSpan(
                          text: comment.text,
                          style: theme.bodySmall.copyWith(
                            color: theme.primaryText,
                          ),
                        ),
                      ],
                    ),
                    key: const ValueKey('bingo-story-comment-preview-text'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BingoAdminInteractionCard extends StatelessWidget {
  const _BingoAdminInteractionCard({
    required this.status,
    required this.onTap,
  });

  final BingoCommentStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final localizations = FFLocalizations.of(context);

    final labelKey = status.hasAdminReply
        ? 'bingo_story_admin_replied'
        : 'bingo_story_comment_liked';
    final icon =
        status.hasAdminReply ? Icons.verified_rounded : Icons.favorite_rounded;

    return Material(
      key: const ValueKey('bingo-story-admin-interaction'),
      color: theme.secondaryBackground.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(tokens.radius.full),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: theme.primary.withValues(alpha: 0.10),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360.0),
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: tokens.spacing.md,
            vertical: tokens.spacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(tokens.radius.full),
            border: Border.all(
              color: theme.primary.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: theme.primary, size: 18.0),
              SizedBox(width: tokens.spacing.sm),
              Expanded(
                child: Text(
                  localizations.getText(labelKey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.labelLarge.copyWith(
                    color: theme.primaryText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onTap != null) ...[
                SizedBox(width: tokens.spacing.sm),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: theme.primary,
                  size: 18.0,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class BingoStatusItem {
  const BingoStatusItem({
    this.reference,
    this.publishedAt,
    this.expiration,
    this.dataStack = const [],
    this.selectedReaction,
    this.reactionReference,
    this.content,
  });

  factory BingoStatusItem.fromRecord(
    BingoRecord record, {
    BingoStruct? currentBingo,
  }) {
    final isCurrentBingo = currentBingo?.doc == record.reference;
    return BingoStatusItem(
      reference: record.reference,
      publishedAt: record.date,
      expiration: record.expiration,
      dataStack: record.dataStack.toList(),
      selectedReaction:
          isCurrentBingo ? bingoReactionFromState(currentBingo!) : null,
      reactionReference: isCurrentBingo ? currentBingo!.refGain : null,
    );
  }

  factory BingoStatusItem.fromCurrentState(
    BingoStruct bingo, {
    Widget? content,
  }) =>
      BingoStatusItem(
        reference: bingo.doc,
        publishedAt: bingo.date,
        expiration: bingo.expiration,
        dataStack: bingo.dataStack.toList(),
        selectedReaction: bingoReactionFromState(bingo),
        reactionReference: bingo.refGain,
        content: content,
      );

  final DocumentReference? reference;
  final DateTime? publishedAt;
  final DateTime? expiration;
  final List<DataStackStruct> dataStack;
  final BingoReaction? selectedReaction;
  final DocumentReference? reactionReference;
  final Widget? content;

  BingoStruct toBingoStruct({
    required BingoReaction? reaction,
    required DocumentReference? reactionReference,
  }) =>
      BingoStruct(
        date: publishedAt,
        doc: reference,
        gagner: switch (reaction) {
          BingoReaction.positive => true,
          BingoReaction.negative => false,
          null => null,
        },
        refGain: reactionReference,
        dataStack: dataStack.toList(),
        expiration: expiration,
      );
}

class _BingoStatusDialogBody extends StatefulWidget {
  const _BingoStatusDialogBody({
    required this.stories,
    required this.storyDuration,
    required this.reactionUpdater,
    this.commentSubmitter,
  });

  final List<BingoStatusItem> stories;
  final Duration storyDuration;
  final BingoReactionUpdater reactionUpdater;
  final BingoCommentSubmitter? commentSubmitter;

  @override
  State<_BingoStatusDialogBody> createState() => _BingoStatusDialogBodyState();
}

class _BingoStatusDialogBodyState extends State<_BingoStatusDialogBody>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _progressController;
  late final List<BingoReaction?> _selectedReactions;
  late final List<DocumentReference?> _reactionReferences;
  late final List<BingoCommentStatus?> _commentStatuses;
  late final List<int?> _commentCounts;
  late final List<BingoPublicComment?> _commentPreviews;
  final _commentController = TextEditingController();
  late final _pages = bingoStatusPages(widget.stories.map((story) =>
      story.content == null ? story.dataStack : const <DataStackStruct>[]));
  int _pageIndex = 0;
  int get _publicationIndex => _pages[_pageIndex].publication;
  var _reactionPending = false;
  int _reactionRevision = 0;
  var _commentPending = false;
  var _commentSheetOpen = false;
  var _sharing = false;
  var _lifecyclePaused = false;
  var _accessibilityPaused = false;
  String? _commentFeedback;
  var _commentFeedbackIsError = false;
  Timer? _commentFeedbackTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedReactions = widget.stories
        .map((story) => story.selectedReaction)
        .toList(growable: false);
    _reactionReferences = widget.stories
        .map((story) => story.reactionReference)
        .toList(growable: false);
    _commentStatuses = List<BingoCommentStatus?>.filled(
      widget.stories.length,
      null,
      growable: false,
    );
    _commentCounts = List<int?>.filled(
      widget.stories.length,
      null,
      growable: false,
    );
    _commentPreviews = List<BingoPublicComment?>.filled(
      widget.stories.length,
      null,
      growable: false,
    );
    _progressController = AnimationController(
      vsync: this,
      duration: widget.storyDuration,
    )..addStatusListener(_onProgressStatusChanged);
    _progressController.forward();
    unawaited(_restoreReaction(0));
    unawaited(_loadCommentStatus(0));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _commentFeedbackTimer?.cancel();
    _progressController
      ..removeStatusListener(_onProgressStatusChanged)
      ..dispose();
    _commentController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mediaQuery = MediaQuery.maybeOf(context);
    final shouldPause = mediaQuery?.accessibleNavigation == true ||
        mediaQuery?.disableAnimations == true;
    if (_accessibilityPaused == shouldPause) return;
    _accessibilityPaused = shouldPause;
    if (shouldPause) {
      _pauseProgress();
    } else {
      _resumeProgress();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecyclePaused = state != AppLifecycleState.resumed;
    if (_lifecyclePaused) {
      _pauseProgress();
    } else {
      _resumeProgress();
    }
  }

  void _onProgressStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _showNextStory();
    }
  }

  void _restartProgress() {
    if (_lifecyclePaused ||
        _accessibilityPaused ||
        _commentSheetOpen ||
        _reactionPending ||
        _sharing) {
      _progressController.value = 0.0;
      return;
    }
    _progressController.forward(from: 0.0);
  }

  void _pauseProgress() => _progressController.stop();

  void _resumeProgress() {
    if (mounted &&
        !_sharing &&
        !_lifecyclePaused &&
        !_accessibilityPaused &&
        !_commentSheetOpen &&
        !_reactionPending &&
        !_commentPending) {
      _progressController.forward();
    }
  }

  void _selectStory(int index) {
    final previousPublication = _publicationIndex;
    FocusScope.of(context).unfocus();
    _commentFeedbackTimer?.cancel();
    _commentController.clear();
    setState(() {
      _pageIndex = index;
      _sharing = false;
      _commentFeedback = null;
    });
    _restartProgress();
    if (_publicationIndex != previousPublication) {
      unawaited(_restoreReaction(_publicationIndex));
      unawaited(_loadCommentStatus(_publicationIndex));
    }
  }

  void _setSharing(int storyIndex, bool sharing) {
    if (!mounted || _pageIndex != storyIndex || _sharing == sharing) return;
    _sharing = sharing;
    if (sharing) {
      _pauseProgress();
    } else {
      _resumeProgress();
    }
  }

  Future<void> _loadCommentStatus(int index) async {
    BingoCommentStatus? status;
    int? count;
    BingoPublicComment? preview;
    var statusLoaded = false;
    var countLoaded = false;
    var previewLoaded = false;
    try {
      status = await loadBingoCommentStatus(
        bingoReference: widget.stories[index].reference,
      );
      statusLoaded = true;
    } catch (_) {
      // A missing acknowledgement must never prevent the Bingo story opening.
    }
    try {
      count = await loadBingoCommentCount(
        bingoReference: widget.stories[index].reference,
      );
      countLoaded = true;
    } catch (_) {
      // The comment total is supporting UI and must not block the story either.
    }
    try {
      preview = await loadBingoCommentPreview(
        bingoReference: widget.stories[index].reference,
      );
      previewLoaded = true;
    } catch (_) {
      // The compact preview is optional and must not block the story either.
    }
    if (!mounted || (!statusLoaded && !countLoaded && !previewLoaded)) return;
    setState(() {
      if (statusLoaded) _commentStatuses[index] = status;
      if (countLoaded) _commentCounts[index] = count;
      if (previewLoaded) _commentPreviews[index] = preview;
    });
  }

  void _showCommentFeedback(String message, {required bool isError}) {
    _commentFeedbackTimer?.cancel();
    setState(() {
      _commentFeedback = message;
      _commentFeedbackIsError = isError;
    });
    _commentFeedbackTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _commentFeedback = null);
      }
    });
  }

  void _showPreviousStory() {
    if (_pageIndex == 0) {
      _restartProgress();
      return;
    }
    _selectStory(_pageIndex - 1);
  }

  void _showNextStory() {
    if (!mounted) {
      return;
    }
    if (_pageIndex >= _pages.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    _selectStory(_pageIndex + 1);
  }

  void _close() {
    _progressController.stop();
    Navigator.of(context).pop();
  }

  Future<void> _showComments({bool autofocus = false}) async {
    if (_commentSheetOpen || _commentPending) return;

    _pauseProgress();
    setState(() => _commentSheetOpen = true);
    try {
      final storyIndex = _publicationIndex;
      await showBingoPublicCommentsSheet(
        context: context,
        bingoReference: widget.stories[storyIndex].reference,
        controller: _commentController,
        onSubmitted: _submitComment,
        initialCommentId: _commentStatuses[storyIndex]?.commentId,
        autofocus: autofocus,
        canComment:
            currentUserUid.isNotEmpty || widget.commentSubmitter != null,
      );
    } finally {
      if (mounted) {
        setState(() => _commentSheetOpen = false);
        _resumeProgress();
      }
    }
  }

  Future<void> _restoreReaction(int index) async {
    final ref = widget.stories[index].reference;
    final uid = currentUserUid;
    if (ref == null || uid.isEmpty) return;
    final revision = _reactionRevision;
    try {
      final vote = await loadBingoReaction(ref, uid);
      if (!mounted || _reactionRevision != revision || currentUserUid != uid) {
        return;
      }
      setState(() {
        _selectedReactions[index] = vote.reaction;
        _reactionReferences[index] = vote.reference;
      });
    } on FirebaseException {
      // Keep the current selection until the server is reachable again.
    }
  }

  Future<void> _react(BingoReaction reaction) async {
    if (_reactionPending) {
      return;
    }

    final pageIndex = _pageIndex;
    final storyIndex = _publicationIndex;
    final story = widget.stories[storyIndex];
    _pauseProgress();
    _reactionRevision++;
    setState(() => _reactionPending = true);
    try {
      final update = await widget.reactionUpdater(
        bingo: story.toBingoStruct(
          reaction: _selectedReactions[storyIndex],
          reactionReference: _reactionReferences[storyIndex],
        ),
        requestedReaction: reaction,
        updateCurrentState: story.reference == FFAppState().bingo.doc,
      );
      if (mounted) {
        setState(() {
          _selectedReactions[storyIndex] = update.reaction;
          _reactionReferences[storyIndex] = update.reference;
        });
        final selected = update.reaction;
        if (selected != null &&
            _pageIndex == pageIndex &&
            !_sharing &&
            ModalRoute.of(context)?.isCurrent == true) {
          await showDialog<void>(
            context: context,
            builder: (_) => BingoReactionDialog(
              reaction: selected,
              result: _pages[pageIndex].result,
            ),
          );
        }
      }
    } catch (error) {
      if (mounted && pageIndex == _pageIndex) {
        final strings = FFLocalizations.of(context);
        final needsLogin = error is FirebaseException &&
            (error.code == 'operation-not-allowed' ||
                error.code == 'admin-restricted-operation');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(strings.getText(needsLogin
                ? 'bingo_reaction_login'
                : 'bingo_story_reaction_error')),
            backgroundColor: FlutterFlowTheme.of(context).error,
            action: needsLogin
                ? SnackBarAction(
                    label: strings.getText('ach_sign_in'),
                    onPressed: () {
                      final router = GoRouter.of(context);
                      _close();
                      router.pushNamed(AuthentificationWidget.routeName);
                    })
                : null,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _reactionPending = false);
        _resumeProgress();
      }
    }
  }

  Future<bool> _submitComment(String comment) async {
    if (_commentPending) {
      return false;
    }

    final storyIndex = _publicationIndex;
    final bingoReference = widget.stories[storyIndex].reference;
    _commentFeedbackTimer?.cancel();
    _progressController.stop();
    setState(() {
      _commentPending = true;
      _commentFeedback = null;
    });
    var succeeded = false;
    try {
      if (widget.commentSubmitter != null) {
        await widget.commentSubmitter!(comment, bingoReference);
      } else {
        await saveBingoComment(
          comment,
          bingoReference: bingoReference,
        );
      }
      if (mounted && storyIndex == _publicationIndex) {
        succeeded = true;
        _commentController.clear();
        FocusScope.of(context).unfocus();
        unawaited(_loadCommentStatus(storyIndex));
        _showCommentFeedback(
          FFLocalizations.of(context).getText('bingo_story_comment_success'),
          isError: false,
        );
      }
    } catch (_) {
      if (mounted && storyIndex == _publicationIndex) {
        _showCommentFeedback(
          FFLocalizations.of(context).getText('bingo_story_comment_error'),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _commentPending = false);
      }
    }
    return succeeded;
  }

  @override
  Widget build(BuildContext context) {
    final index = _pageIndex;
    final page = _pages[index];
    final story = widget.stories[page.publication];
    return BingoStatusFrame(
      onClose: _close,
      publishedAt: story.publishedAt,
      selectedReaction: _selectedReactions[page.publication],
      reactionPending: _reactionPending,
      reactionReference: story.reference,
      onReaction: _react,
      commentPending: _commentPending,
      onCommentPressed: () => _showComments(autofocus: true),
      commentFeedback: _commentFeedback,
      commentFeedbackIsError: _commentFeedbackIsError,
      commentStatus: _commentStatuses[page.publication],
      commentCount: _commentCounts[page.publication],
      commentPreview: _commentPreviews[page.publication],
      onViewComments: _showComments,
      storyCount: _pages.length,
      currentStoryIndex: index,
      progressAnimation: _progressController,
      onPreviousStory: _showPreviousStory,
      onNextStory: _showNextStory,
      onPause: _pauseProgress,
      onResume: _resumeProgress,
      child: story.content ??
          BingoShareableStory(
            key: ValueKey('bingo-story-content-$index'),
            result: page.result,
            navigationBehind: true,
            onSharingChanged: (sharing) => _setSharing(index, sharing),
          ),
    );
  }
}

Future<BingoRecord?> readActiveBingoForNotification(
    DocumentReference ref) async {
  final snapshot = await ref.get(const GetOptions(source: Source.server));
  if (!snapshot.exists) return null;
  final bingo = BingoRecord.fromSnapshot(snapshot);
  final active = isBingoActive(
    bingoDate: bingo.date,
    expiration: bingo.expiration,
    now: getCurrentTimestamp,
  );
  return active ? bingo : null;
}

Future<T?> showBingoDialog<T>({
  required BuildContext context,
  Widget? content,
  List<BingoRecord>? bingos,
  List<BingoStatusItem>? stories,
  Duration storyDuration = bingoStatusDuration,
  BingoCommentSubmitter? commentSubmitter,
  BingoReactionUpdater reactionUpdater = toggleBingoReaction,
}) {
  final currentBingo = FFAppState().bingo;
  final statusItems = content != null
      ? [BingoStatusItem.fromCurrentState(currentBingo, content: content)]
      : stories ??
          bingos
              ?.map(
                (record) => BingoStatusItem.fromRecord(
                  record,
                  currentBingo: currentBingo,
                ),
              )
              .toList(growable: false) ??
          [BingoStatusItem.fromCurrentState(currentBingo)];

  if (statusItems.isEmpty) {
    return Future<T?>.value();
  }

  return showDialog<T>(
    context: context,
    useSafeArea: false,
    builder: (dialogContext) {
      final theme = FlutterFlowTheme.of(dialogContext);

      return Dialog.fullscreen(
        key: const ValueKey('bingo-status-dialog'),
        backgroundColor: theme.primaryBackground,
        child: ScaffoldMessenger(
          child: Scaffold(
            backgroundColor: theme.primaryBackground,
            body: _BingoStatusDialogBody(
              stories: statusItems,
              storyDuration: storyDuration,
              commentSubmitter: commentSubmitter,
              reactionUpdater: reactionUpdater,
            ),
          ),
        ),
      );
    },
  );
}
