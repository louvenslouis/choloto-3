import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '/components/community_story_artwork.dart';
import '/components/public_username_builder.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import '/stories/story_action.dart';
import '/stories/story_artwork.dart';
import '/stories/story_backdrop.dart';
import '/services/poster_tracking.dart';
import '/stories/story_body.dart';
import '/stories/story_comment_button.dart';
import '/stories/story_sound_button.dart';
import '/stories/story_viewer_shell.dart';
import 'community_hidden_people.dart';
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
    this.playerFactory,
    required this.shareUri,
    required this.onClose,
  });

  final String? initialStoryId;
  final CommunityStoryService? service;
  final AudioPlayer Function()? playerFactory;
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
  Widget? _artwork;
  bool _ready = false;
  bool _active = true;
  bool _routeVisible = true;
  bool _manual = false;
  final _pointers = <int>{};
  int? _playButtonPointer;
  bool _overlayOpen = false;
  // Stop the player synchronously, before the next frame or native sheet.
  final _voiceHeld = ValueNotifier(false);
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
      !_overlayOpen &&
      !_busy &&
      !_loading &&
      _error == null &&
      _pointers.isEmpty;

  void _syncProgress() {
    final post = _post;
    if (post?.id != _currentId) {
      _currentId = post?.id;
      _artwork = null;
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
    if (_playButtonPointer == event.pointer) _playButtonPointer = null;
    if (_pointers.isEmpty) _voiceHeld.value = _overlayOpen;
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
      if (state == AppLifecycleState.hidden) {
        // A finger lifted on the lock screen may never send us a pointer up.
        for (final pointer in _pointers) {
          WidgetsBinding.instance.cancelPointer(pointer);
        }
      }
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
    _voiceHeld.dispose();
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
        // The remaining stories may have been hidden or removed since the
        // first page. Finish normal playback, but keep Undo after a hide.
        if (advance &&
            fresh.isEmpty &&
            _cursor == null &&
            !_busy &&
            _active &&
            _routeVisible &&
            !_overlayOpen) {
          _close();
        }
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

  void _notice(String message, {SnackBarAction? action}) {
    final messenger = ScaffoldMessenger.of(context);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(message, style: theme.bodyMedium),
      action: action,
      behavior: SnackBarBehavior.floating,
      width:
          math.min(480, MediaQuery.sizeOf(context).width - tokens.spacing.lg),
      backgroundColor: theme.secondaryBackground,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radius.md)),
    ));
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

  Future<bool> _confirm(String title, String label) async {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final generation = _generation;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.secondaryBackground,
        title: Text(title, style: theme.titleLarge),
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
    return mounted && generation == _generation && confirmed == true;
  }

  Future<void> _hideAuthor(CommunityPost post) async {
    final l = FFLocalizations.of(context);
    if (!await _confirm(l.confirmHideAuthor, l.hidePosts)) return;
    final generation = _generation;
    await _act(post, () async {
      final hidden = await _service.hideAuthor(post);
      if (!mounted || generation != _generation) return;
      // Remove earlier stories too, so going back cannot reveal this author.
      final next = _posts
          .skip(_index)
          .where((p) => !p.sameAuthorAs(post) && !p.isExpired)
          .firstOrNull;
      _posts.removeWhere(post.sameAuthorAs);
      _index =
          next == null ? math.max(0, _posts.length - 1) : _posts.indexOf(next);
      _pruneExpired();
      _notice(l.postsHidden,
          action: SnackBarAction(
              label: l.undoHide,
              textColor: FlutterFlowTheme.of(context).primary,
              onPressed: () async {
                if (!mounted || generation != _generation) return;
                try {
                  await _service.restoreAuthors([hidden]);
                  if (mounted && generation == _generation) _reload();
                } catch (error) {
                  if (!mounted || generation != _generation) return;
                  _notice(error is CommunityStoryException &&
                          error.code == 'unavailable'
                      ? l.communityOffline
                      : l.communityError);
                }
              }));
      if (next == null && _posts.isNotEmpty && _cursor != null) {
        await _load(advance: true);
      }
    });
  }

  Future<void> _manageHiddenPeople() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final reader = _memberUid;
    var changed = false;
    var closed = false;
    void refresh() {
      if (mounted && reader == _memberUid && changed && closed) _reload();
    }

    // Reload only once on close, including a save that completes after dismissal.
    await showCommunityHiddenPeople(context, service: _service, onRestored: () {
      changed = true;
      refresh();
    });
    closed = true;
    refresh();
  }

  Future<void> _report(CommunityPost post, String label) async {
    final l = FFLocalizations.of(context);
    final title = l.getVariableText(
        frText: 'Signaler ce statut ?',
        crText: 'Siyale estati sa a?',
        enText: 'Report this status?');
    if (!await _confirm(title, label)) return;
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
    const segmentWindow = CommunityStoryService.storyPageSize;
    final segmentStart = _index ~/ segmentWindow * segmentWindow;

    return Scaffold(
      backgroundColor: theme.primaryBackground,
      // The comments and editing sheets handle the keyboard themselves.
      resizeToAvoidBottomInset: false,
      body: Listener(
        onPointerDown: (event) {
          _pointers.add(event.pointer);
          _progress.stop();
        },
        onPointerUp: _release,
        onPointerCancel: _release,
        child: PublicUsernameBuilder(
          author: post?.publicUsername,
          builder: (name) => StoryViewerShell(
            frameKey: const ValueKey('community-story-viewer'),
            keyPrefix: 'community',
            title: name ?? title,
            avatar: const StoryAvatar(child: CommunityStoryArtwork()),
            headerAction: _loading && post == null ? null : _buildMenu(post),
            soundButton: post?.media == CommunityMedia.voice
                ? const StorySoundButton()
                : null,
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
                _voiceHeld.value = true;
              }
            },
            navigationEnabled: post != null && !_busy && !_loading,
            background:
                _artwork == null ? null : StoryBackdrop(artwork: _artwork!),
            child: StoryBody.belowHeader(
                context, post == null ? _buildEmpty() : _buildPost(post)),
          ),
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
                Text(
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
                    style: theme.titleLarge),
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

  void _setOverlayOpen(bool open) {
    if (!mounted) return;
    _overlayOpen = open;
    _voiceHeld.value = open || _pointers.isNotEmpty;
    _syncProgress();
  }

  void _openOverlay(CommunityPost post, Future<void> Function() show) {
    _act(post, () async {
      _setOverlayOpen(true);
      try {
        await show();
      } finally {
        _setOverlayOpen(false);
      }
    });
  }

  void _comments(CommunityPost post, {bool autofocus = false}) {
    _openOverlay(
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
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          // The play button handles its own taps. Pressing the rest of the
          // story freezes even the first fraction of a short voice message.
          if (type == CommunityMedia.voice &&
              event.pointer != _playButtonPointer) {
            _voiceHeld.value = true;
          }
        },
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
                  playerFactory: widget.playerFactory,
                  onArtworkReady: (artwork) {
                    if (!mounted || _currentId != post.id) return;
                    setState(() => _artwork = artwork);
                    if (type == CommunityMedia.image) {
                      _ready = true;
                      _syncProgress();
                    }
                  },
                  voiceHeld: _voiceHeld,
                  onPlayPointerDown: (event) =>
                      _playButtonPointer = event.pointer,
                  onVoiceProgress: (value) {
                    if (!mounted || _currentId != post.id) return;
                    _progress.value = value;
                    if (value == 1 && _canAdvance) _next();
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildMenu(CommunityPost? post) {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final report = l.getVariableText(
        frText: 'Signaler', crText: 'Siyale', enText: 'Report');
    final reported = _reported.contains(post?.id);
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded),
      color: theme.secondaryBackground,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radius.md)),
      tooltip: post?.isMine == true
          ? l.getVariableText(
              frText: 'Gérer mon statut',
              enText: 'Manage my status',
              crText: 'Jere estati mwen')
          : MaterialLocalizations.of(context).showMenuTooltip,
      enabled: !_busy && !_loading,
      onOpened: () => _setOverlayOpen(true),
      onCanceled: () => _setOverlayOpen(false),
      onSelected: (action) async {
        // Keep playback paused through any sheet or dialog opened by the menu.
        try {
          if (action == 'hidden') {
            await _manageHiddenPeople();
            return;
          }
          if (post == null || _post?.id != post.id) return;
          switch (action) {
            case 'hide':
              await _hideAuthor(post);
            case 'report':
              await _report(post, report);
            case 'edit':
            case 'delete':
              await _act(post, () => _manage(post, action));
          }
        } finally {
          _setOverlayOpen(false);
        }
      },
      itemBuilder: (_) => [
        if (post?.isMine == true)
          PopupMenuItem(
              value: 'edit',
              child: Text(l.editStatus, style: theme.bodyMedium)),
        if (post?.isMine == true)
          PopupMenuItem(
              value: 'delete',
              child: Text(l.deleteStatus,
                  style: theme.bodyMedium.copyWith(color: theme.error))),
        if (post?.canHideAuthor == true)
          PopupMenuItem(
              value: 'hide',
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: tokens.spacing.sm),
                child: Text(l.hideAuthor, style: theme.bodyMedium),
              )),
        if (post != null)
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
        PopupMenuItem(
            value: 'hidden',
            child: Text(l.hiddenPeople, style: theme.bodyMedium)),
      ],
    );
  }

  Widget _buildActions(CommunityPost post) {
    final l = FFLocalizations.of(context);
    final s = FlutterFlowTheme.of(context).designToken.spacing;
    final share = l.getVariableText(
        frText: 'Partager', crText: 'Pataje', enText: 'Share');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Tooltip(
          message: share,
          child: Builder(
              builder: (anchor) => StoryAction(
                    key: const ValueKey('community-story-share'),
                    label: share,
                    onPressed: _busy
                        ? null
                        : () => _openOverlay(post, () => _share(post, anchor)),
                  ))),
      SizedBox(height: s.sm),
      Row(children: [
        Expanded(
          child: StoryCommentButton(
            key: const ValueKey('community-comments'),
            surfaceKey: const ValueKey('community-story-comments-open'),
            actionKey: const ValueKey('community-story-comment-open'),
            label: l.communityCommentAction(post.commentCount),
            onTap: _busy
                ? null
                : () => _comments(post, autofocus: post.commentCount == 0),
          ),
        ),
        SizedBox(width: s.sm),
        _buildLikeButton(post),
      ]),
    ]);
  }

  Widget _buildLikeButton(CommunityPost post) {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final label = post.liked
        ? l.getVariableText(
            frText: 'Retirer la mention J’aime',
            crText: 'Retire renmen an',
            enText: 'Unlike')
        : l.getVariableText(frText: 'J’aime', crText: 'Renmen', enText: 'Like');
    final gold = tokens.home.foil[2];
    final purple = tokens.home.purplePrism[1];
    const iconSize = 24.0;
    return Semantics(
      toggled: post.liked,
      value: '${post.likeCount}',
      child: Tooltip(
        message: label,
        child: Stack(clipBehavior: Clip.none, children: [
          FlutterFlowIconButton(
            key: const ValueKey('community-like'),
            buttonSize: kMinInteractiveDimension,
            borderRadius: tokens.radius.full,
            borderWidth: 1,
            borderColor:
                post.liked ? tokens.vip.goldLight : tokens.home.amethystGlow,
            fillColor: post.liked ? gold : purple,
            disabledColor: post.liked ? gold : purple,
            icon: Icon(
              post.liked
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: iconSize,
              color: post.liked ? theme.onPrimary : gold,
            ),
            onPressed: _busy
                ? null
                : () => _act(
                    post,
                    () async =>
                        _update(await _service.setLiked(post.id, !post.liked))),
          ),
          if (post.likeCount > 0)
            PositionedDirectional(
              // Keep the badge above the heart, even with three characters.
              bottom: (kMinInteractiveDimension + iconSize) / 2,
              end: -tokens.spacing.xs,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Badge(
                    backgroundColor: post.liked ? purple : gold,
                    textColor: post.liked ? theme.primaryText : theme.onPrimary,
                    textStyle:
                        theme.labelSmall.copyWith(fontWeight: FontWeight.w800),
                    largeSize: 18,
                    label: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.15,
                      child: Text(
                          post.likeCount > 99 ? '99+' : '${post.likeCount}'),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
