import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '/autres/bingo/bingo/bingo_ball_backdrop.dart';
import '/components/community_story_artwork.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import '/stories/story_action.dart';
import '/stories/story_artwork.dart';
import '/services/poster_tracking.dart';
import '/stories/story_body.dart';
import '/stories/story_comment_button.dart';
import '/stories/story_viewer_shell.dart';
import 'community_story_comments.dart';
import 'community_story_composer.dart';
import 'community_story_content.dart';
import 'community_story_media.dart';
import 'community_story_messages.dart';
import 'community_story_service.dart';

class CommunityStoryViewer extends StatefulWidget {
  const CommunityStoryViewer({
    super.key,
    this.initialStoryId,
    this.service,
    required this.shareUri,
    required this.onClose,
  });

  final String? initialStoryId;
  final CommunityStoryService? service;
  final Uri Function(String storyId) shareUri;
  final VoidCallback onClose;

  @override
  State<CommunityStoryViewer> createState() => _CommunityStoryViewerState();
}

class _CommunityStoryViewerState extends State<CommunityStoryViewer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  CommunityStoryService get _service =>
      widget.service ?? CommunityStoryService.instance;
  final _posts = <CommunityPost>[];
  final _reported = <String>{};
  int _index = 0;
  int _generation = 0;
  String? _cursor;
  String? _error;
  bool _loading = false;
  bool _busy = false;
  late final _progress = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          _post?.media != CommunityMedia.voice) {
        _next();
      }
    });
  String? _currentId;
  bool _ready = false;
  bool _active = true;
  bool _routeVisible = true;
  bool _manual = false;
  final _pointers = <int>{};
  bool _holdVoice = false;
  Timer? _expiry;
  String? _memberUid;
  String? get _currentMemberUid {
    final session = AppStateNotifier.instance;
    return session.loggedIn ? session.user?.uid : null;
  }

  CommunityPost? get _post => _posts.isEmpty ? null : _posts[_index];

  bool get _canAdvance =>
      _active &&
      _routeVisible &&
      !_manual &&
      !_busy &&
      !_loading &&
      _error == null &&
      _pointers.isEmpty;

  void _syncProgress() {
    final post = _post;
    if (post?.id != _currentId) {
      _currentId = post?.id;
      _ready = post?.media == null;
      _progress.reset();
    }
    if (post == null || !_ready || !_canAdvance || post.isExpired) {
      _progress.stop();
      return;
    }
    if (!_progress.isAnimating && !_progress.isCompleted) {
      _progress.duration = Duration(
          milliseconds: math.max(7000, post.text.characters.length * 70));
      _progress.forward();
    }
  }

  void _release(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty && _holdVoice) setState(() => _holdVoice = false);
    _syncProgress();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = ModalRoute.isCurrentOf(context) ?? true;
    _manual = MediaQuery.accessibleNavigationOf(context) ||
        MediaQuery.disableAnimationsOf(context);
    _syncProgress();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _memberUid = _currentMemberUid;
    AppStateNotifier.instance.addListener(_sessionChanged);
    _load();
  }

  @override
  void didUpdateWidget(CommunityStoryViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialStoryId != widget.initialStoryId ||
        oldWidget.service != widget.service) {
      _reload();
    }
  }

  void _sessionChanged() {
    if (_memberUid == _currentMemberUid) return;
    _memberUid = _currentMemberUid;
    _reload();
  }

  void _reload() {
    _generation++;
    _index = 0;
    _expiry?.cancel();
    _loading = false;
    _cursor = null;
    _posts.clear();
    _reported.clear();
    _load();
  }

  Future<void> _refreshCurrent() async {
    final post = _post;
    if (post == null) return;
    try {
      final latest = await _service.get(post.id);
      if (!mounted || !identical(post, _post)) return;
      if (latest == null) {
        _pruneExpired(unavailable: post.id);
      } else {
        _update(latest);
      }
    } on CommunityStoryException {
      // Keep the already loaded status available until its local expiry.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) {
      _pruneExpired();
      _refreshCurrent();
    } else {
      _progress.stop();
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
    _progress.dispose();
    AppStateNotifier.instance.removeListener(_sessionChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _pruneExpired({String? unavailable}) {
    if (!mounted) return;
    final currentId = _post?.id;
    _posts.removeWhere((p) => p.isExpired || p.id == unavailable);
    final currentIndex = _posts.indexWhere((p) => p.id == currentId);
    setState(() {
      _index = currentIndex >= 0
          ? currentIndex
          : math.max(0, math.min(_index, _posts.length - 1));
    });
    _scheduleExpiry();
    _syncProgress();
    if (_posts.isEmpty && _cursor != null && !_loading && _error == null) {
      _load();
    }
  }

  void _scheduleExpiry() {
    _expiry?.cancel();
    if (_posts.isEmpty) return;
    final firstExpiry =
        _posts.map((p) => p.remaining).reduce((a, b) => a < b ? a : b);
    _expiry = Timer(firstExpiry, _pruneExpired);
  }

  Future<void> _load({bool advance = false}) async {
    if (_loading) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    _syncProgress();
    try {
      final id = widget.initialStoryId;
      if (id != null) {
        final post = await _service.get(id);
        if (!mounted || generation != _generation) return;
        _posts.clear();
        if (post != null && !post.isExpired) _posts.add(post);
        _index = 0;
      } else {
        final page = await _service.list(cursor: _cursor);
        if (!mounted || generation != _generation) return;
        _cursor = page.nextCursor;
        final existing = _posts.map((p) => p.id).toSet();
        final fresh = page.items
            .where((p) => !p.isExpired && existing.add(p.id))
            .toList();
        if (advance && fresh.isNotEmpty) _index = _posts.length;
        _posts.addAll(fresh);
      }
    } catch (error) {
      if (!mounted || generation != _generation) return;
      final code = error is CommunityStoryException ? error.code : 'unknown';
      if (code != 'not-found' || widget.initialStoryId == null) _error = code;
    } finally {
      if (mounted && generation == _generation) {
        _loading = false;
        _pruneExpired();
      }
    }
  }

  void _previous() {
    if (_loading || _busy) return;
    if (_index > 0) {
      setState(() {
        _index--;
        _error = null;
      });
    } else if (_post?.media != CommunityMedia.voice) {
      _progress.reset();
    }
    _syncProgress();
  }

  void _next() {
    if (_loading || _busy) return;
    if (_index + 1 < _posts.length) {
      setState(() => _index++);
      _syncProgress();
    } else if (_cursor != null) {
      _load(advance: true);
    } else {
      _close();
    }
  }

  void _close() {
    _progress.stop();
    widget.onClose();
  }

  void _update(CommunityPost post) {
    if (!mounted) return;
    final i = _posts.indexWhere((p) => p.id == post.id);
    if (i == -1) return;
    _posts[i] = post;
    _pruneExpired();
  }

  void _notice(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _act(CommunityPost post, Future<void> Function() action) async {
    if (_busy) return;
    if (post.isExpired) {
      _pruneExpired();
      return;
    }
    setState(() => _busy = true);
    _syncProgress();
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      final code = error is CommunityStoryException ? error.code : 'unknown';
      if (code == 'not-found') {
        _pruneExpired(unavailable: post.id);
      } else {
        final l = FFLocalizations.of(context);
        _notice(code == 'unavailable' ? l.communityOffline : l.communityError);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _syncProgress();
      }
    }
  }

  Future<void> _manage(CommunityPost post, String action) async {
    if (action == 'edit') {
      final updated = await showCommunityStoryEditor(context,
          service: _service, original: post);
      if (updated != null) {
        _update(updated);
      } else if (mounted) {
        await _refreshCurrent();
      }
      return;
    }
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final remove = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              backgroundColor: theme.secondaryBackground,
              titleTextStyle: theme.titleLarge,
              title: Text(l.getVariableText(
                  frText: 'Supprimer ce statut ?',
                  enText: 'Delete this status?',
                  crText: 'Efase estati sa a?')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: Text(
                        l.getVariableText(
                            frText: 'Annuler',
                            enText: 'Cancel',
                            crText: 'Anile'),
                        style: theme.labelLarge)),
                TextButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text(l.deleteStatus,
                        style: theme.labelLarge.copyWith(color: theme.error))),
              ],
            ));
    if (!mounted || remove != true) return;
    await _service.deletePost(post.id);
    _pruneExpired(unavailable: post.id);
  }

  Future<void> _report(CommunityPost post, String label) async {
    final l = FFLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.getVariableText(
            frText: 'Signaler ce statut ?',
            crText: 'Siyale estati sa a?',
            enText: 'Report this status?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.getVariableText(
                  frText: 'Annuler', crText: 'Anile', enText: 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(label)),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _act(post, () async {
      await _service.report(post.id);
      if (mounted) {
        setState(() => _reported.add(post.id));
        _notice(l.getVariableText(
            frText: 'Statut signalé.',
            crText: 'Estati a siyale.',
            enText: 'Status reported.'));
      }
    });
  }

  Future<void> _share(CommunityPost post, BuildContext anchor) async {
    final link = PosterTracking.instance.createLink(PosterSource.community,
        publicationId: post.id, destination: widget.shareUri(post.id));
    final box = anchor.findRenderObject() as RenderBox;
    try {
      await Share.shareUri(link,
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size);
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: link.toString()));
      if (mounted) {
        _notice(FFLocalizations.of(context).getVariableText(
          frText: 'Lien copié.',
          crText: 'Lyen an kopye.',
          enText: 'Link copied.',
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final l = FFLocalizations.of(context);
    final post = _post;
    final title = l.getText('community_title');
    final close = l.getText('story_close');
    final prev = l.getVariableText(
        frText: 'Statut précédent',
        crText: 'Estati anvan an',
        enText: 'Previous status');
    final next = l.getVariableText(
        frText: 'Statut suivant',
        crText: 'Estati apre a',
        enText: 'Next status');
    // Keep the segments legible even when several pages of posts are open.
    const segmentWindow = 12;
    final segmentStart = _index ~/ segmentWindow * segmentWindow;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: Listener(
        onPointerDown: (event) {
          _pointers.add(event.pointer);
          _progress.stop();
        },
        onPointerUp: _release,
        onPointerCancel: _release,
        child: StoryViewerShell(
          frameKey: const ValueKey('community-story-viewer'),
          keyPrefix: 'community',
          title: title,
          avatar: const StoryAvatar(child: CommunityStoryArtwork()),
          headerAction: post == null ? null : _buildMenu(post),
          publishedAge: post == null ? null : l.storyAge(post.createdAt),
          // Keep the portrait controls usable on short landscape displays.
          aspectRatio: math.max(cholotoStoryAspectRatio,
              320 / math.max(1, MediaQuery.sizeOf(context).height)),
          publishedAt: post?.createdAt,
          headerDetailColor: tokens.home.mutedText,
          storyCount: math.min(segmentWindow, _posts.length - segmentStart),
          currentStoryIndex: _index - segmentStart,
          progressAnimation: _manual && post?.media != CommunityMedia.voice
              ? const AlwaysStoppedAnimation(1)
              : _progress,
          previousLabel: prev,
          nextLabel: next,
          closeLabel: close,
          onPreviousStory: _previous,
          onNextStory: _next,
          onClose: _close,
          onPause: () {
            if (_post?.media == CommunityMedia.voice) {
              setState(() => _holdVoice = true);
            }
          },
          navigationEnabled: post != null && !_busy && !_loading,
          background: BingoStoryBackdrop(progress: _progress),
          child: StoryBody.belowHeader(
              context, post == null ? _buildEmpty() : _buildPost(post)),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    return Center(
        child: SingleChildScrollView(
            padding: EdgeInsets.all(theme.designToken.spacing.md),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_loading)
                CircularProgressIndicator(color: theme.primary)
              else ...[
                SizedBox(
                    width: theme.designToken.spacing.xl * 3,
                    child: const CommunityStoryArtwork()),
                SizedBox(height: theme.designToken.spacing.lg),
                CommunityStoryFrame(
                    child: Padding(
                        padding: EdgeInsets.all(theme.designToken.spacing.md),
                        child: Text(
                            _error == null
                                ? (widget.initialStoryId != null
                                    ? l.unavailableStory
                                    : l.getVariableText(
                                        frText: 'Aucun statut pour le moment.',
                                        crText: 'Pa gen estati pou kounye a.',
                                        enText: 'No statuses yet.'))
                                : (_error == 'unavailable'
                                    ? l.communityOffline
                                    : l.communityError),
                            textAlign: TextAlign.center,
                            style: theme.titleLarge))),
                if (_error != null || widget.initialStoryId == null) ...[
                  SizedBox(height: theme.designToken.spacing.md),
                  StoryAction(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: l.getText('story_retry')),
                ],
              ],
            ])));
  }

  void _comments(CommunityPost post, {bool autofocus = false}) {
    _act(
        post,
        () => showCommunityComments(
            context: context,
            autofocus: autofocus,
            service: _service,
            post: post,
            onPostUpdated: _update));
  }

  Widget _buildPost(CommunityPost post) {
    final l = FFLocalizations.of(context);
    final type = post.media;
    return StoryBody(
      onPrevious: _previous,
      onNext: _next,
      onClose: _close,
      onSwipeUp: () => _comments(post),
      footer: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_loading)
          const LinearProgressIndicator()
        else if (_error != null)
          TextButton.icon(
              onPressed: () => _load(advance: true),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l.getText('story_retry'))),
        _buildActions(post),
      ]),
      child: CommunityStoryContent(
        key: ValueKey(post.id),
        post: post,
        media: type == null
            ? null
            : CommunityStoryMedia(
                type: type,
                durationMs: post.durationMs,
                load: () => _service.loadMedia(post),
                reader: true,
                onImageReady: () {
                  if (!mounted || _currentId != post.id) return;
                  _ready = true;
                  _syncProgress();
                },
                holdVoice: _holdVoice,
                onVoiceProgress: (value) {
                  if (!mounted || _currentId != post.id) return;
                  _progress.value = value;
                  if (value == 1 && _canAdvance) _next();
                },
              ),
      ),
    );
  }

  Widget _buildMenu(CommunityPost post) {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final report = l.getVariableText(
        frText: 'Signaler', crText: 'Siyale', enText: 'Report');
    final reported = _reported.contains(post.id);
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded),
      color: theme.secondaryBackground,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radius.md)),
      tooltip: post.isMine
          ? l.getVariableText(
              frText: 'Gérer mon statut',
              enText: 'Manage my status',
              crText: 'Jere estati mwen')
          : MaterialLocalizations.of(context).showMenuTooltip,
      enabled: !_busy,
      onSelected: (action) => action == 'report'
          ? _report(post, report)
          : _act(post, () => _manage(post, action)),
      itemBuilder: (_) => [
        if (post.isMine)
          PopupMenuItem(
              value: 'edit',
              child: Text(l.editStatus, style: theme.bodyMedium)),
        if (post.isMine)
          PopupMenuItem(
              value: 'delete',
              child: Text(l.deleteStatus,
                  style: theme.bodyMedium.copyWith(color: theme.error))),
        PopupMenuItem(
            value: 'report',
            enabled: !reported,
            child: Text(
                reported
                    ? l.getVariableText(
                        frText: 'Signalé',
                        crText: 'Siyale deja',
                        enText: 'Reported')
                    : report,
                style: theme.bodyMedium.copyWith(
                    color:
                        reported ? theme.secondaryText : theme.primaryText))),
      ],
    );
  }

  Widget _buildActions(CommunityPost post) {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final s = tokens.spacing;
    final share = l.getVariableText(
        frText: 'Partager', crText: 'Pataje', enText: 'Share');
    final like =
        l.getVariableText(frText: 'J’aime', crText: 'Renmen', enText: 'Like');
    final reactions = [
      Tooltip(
        message: post.liked
            ? l.getVariableText(
                frText: 'Retirer la mention J’aime',
                crText: 'Retire renmen an',
                enText: 'Unlike')
            : like,
        child: StoryAction(
          key: const ValueKey('community-like'),
          label: like,
          icon: Icon(Icons.favorite_rounded,
              size: 20, color: tokens.home.foil[2]),
          amethyst: true,
          selected: post.liked,
          count: post.likeCount,
          onPressed: _busy
              ? null
              : () => _act(
                  post,
                  () async =>
                      _update(await _service.setLiked(post.id, !post.liked))),
        ),
      ),
      Tooltip(
        message: l.getText('bingo_story_comments'),
        child: StoryAction(
          key: const ValueKey('community-comments'),
          label:
              l.getVariableText(frText: 'Lire', crText: 'Li', enText: 'Read'),
          icon: Icon(Icons.forum_rounded,
              size: 20, color: tokens.home.bluePrism.last),
          selected: false,
          count: post.commentCount,
          onPressed: _busy ? null : () => _comments(post),
        ),
      ),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Tooltip(
          message: share,
          child: Builder(
              builder: (anchor) => StoryAction(
                    key: const ValueKey('community-story-share'),
                    label: share,
                    onPressed: _busy
                        ? null
                        : () => _act(post, () => _share(post, anchor)),
                  ))),
      SizedBox(height: s.sm),
      if (MediaQuery.textScalerOf(context).scale(15) > 22) ...[
        reactions.first,
        SizedBox(height: s.sm),
        reactions.last,
      ] else
        IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: reactions.first),
          SizedBox(width: s.sm),
          Expanded(child: reactions.last),
        ])),
      SizedBox(height: s.sm),
      StoryCommentButton(
        surfaceKey: const ValueKey('community-story-comments-open'),
        actionKey: const ValueKey('community-story-comment-open'),
        onTap: _busy ? null : () => _comments(post, autofocus: true),
      ),
    ]);
  }
}
