import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import 'community_story_service.dart';
import '/stories/story_viewer_shell.dart';
import 'community_story_comments.dart';
import 'community_story_composer.dart';
import 'community_story_messages.dart';
import 'community_story_media.dart';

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
    with WidgetsBindingObserver {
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
  Timer? _expiry;
  String? _memberUid;
  String? get _currentMemberUid {
    final session = AppStateNotifier.instance;
    return session.loggedIn ? session.user?.uid : null;
  }

  CommunityPost? get _post => _posts.isEmpty ? null : _posts[_index];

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
    if (state == AppLifecycleState.resumed) {
      _pruneExpired();
      _refreshCurrent();
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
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
    if (!_loading && _index > 0) setState(() => _index--);
  }

  void _next() {
    if (_loading) return;
    if (_index + 1 < _posts.length) {
      setState(() => _index++);
    } else if (_cursor != null) {
      _load(advance: true);
    } else {
      widget.onClose();
    }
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
      if (mounted) setState(() => _busy = false);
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
    final link = widget.shareUri(post.id);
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
      body: StoryViewerShell(
        frameKey: const ValueKey('community-story-viewer'),
        keyPrefix: 'community',
        title: l.getText('community_title'),
        avatar: CircleAvatar(
            backgroundColor: tokens.home.panelEdge,
            foregroundColor: theme.primary,
            child: const Icon(Icons.groups_rounded)),
        publishedAt: post?.createdAt,
        headerDetailColor: tokens.home.mutedText,
        storyCount: math.min(segmentWindow, _posts.length - segmentStart),
        currentStoryIndex: _index - segmentStart,
        progressAnimation: const AlwaysStoppedAnimation(1),
        previousLabel: prev,
        nextLabel: next,
        closeLabel: l.getText('story_close'),
        onPreviousStory: _previous,
        onNextStory: _next,
        onClose: widget.onClose,
        navigationEnabled: post != null && !_busy && !_loading,
        background: DecoratedBox(
            decoration:
                BoxDecoration(gradient: tokens.background.homeGradient)),
        child: SafeArea(
            child: Padding(
          padding: EdgeInsets.fromLTRB(
              tokens.spacing.md, 88, tokens.spacing.md, tokens.spacing.md),
          child: post == null ? _buildEmpty() : _buildPost(post, prev, next),
        )),
      ),
    );
  }

  Widget _buildEmpty() {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    return Center(
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (_loading)
        CircularProgressIndicator(color: theme.primary)
      else ...[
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
            style: theme.bodyLarge),
        if (_error != null || widget.initialStoryId == null)
          TextButton(onPressed: _load, child: Text(l.getText('story_retry'))),
      ],
    ])));
  }

  Widget _buildPost(CommunityPost post, String previous, String next) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final l = FFLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: LayoutBuilder(builder: (context, constraints) {
        final media = post.media;
        return Center(
          child: SingleChildScrollView(
            key: ValueKey(post.id),
            padding: EdgeInsets.symmetric(vertical: tokens.spacing.sm),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (media != null)
                CommunityStoryMedia(
                  type: media,
                  durationMs: post.durationMs,
                  load: () => _service.loadMedia(post),
                  maxImageHeight: math.max(
                      kMinInteractiveDimension,
                      constraints.maxHeight -
                          tokens.spacing.md -
                          (post.text.isEmpty ? 0 : tokens.spacing.xl * 2)),
                ),
              if (post.text.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      tokens.spacing.sm,
                      media == null ? 0 : tokens.spacing.md,
                      tokens.spacing.sm,
                      0),
                  child: Text(post.text,
                      style: (media != null
                              ? theme.bodyLarge
                              : post.text.length <= 90
                                  ? theme.headlineLarge
                                  : theme.titleLarge)
                          .copyWith(height: 1.35),
                      textAlign: TextAlign.center),
                ),
            ]),
          ),
        );
      })),
      if (_loading)
        const LinearProgressIndicator()
      else if (_error != null)
        TextButton.icon(
            onPressed: () => _load(advance: true),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l.getText('story_retry'))),
      if (_posts.length > 1 || _cursor != null)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
              tooltip: previous,
              onPressed: _index > 0 && !_loading && !_busy ? _previous : null,
              icon: const Icon(Icons.chevron_left_rounded)),
          IconButton(
              tooltip: next,
              onPressed: !_loading && !_busy ? _next : null,
              icon: const Icon(Icons.chevron_right_rounded)),
        ]),
      _buildActions(post),
    ]);
  }

  Widget _buildActions(CommunityPost post) {
    final l = FFLocalizations.of(context);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final report = l.getVariableText(
        frText: 'Signaler', crText: 'Siyale', enText: 'Report');
    final reported = _reported.contains(post.id);
    return DecoratedBox(
      decoration: tokens.home.panel,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: tokens.spacing.xs),
        child: Wrap(
          alignment: WrapAlignment.spaceEvenly,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _CountAction(
                icon: post.liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                count: post.likeCount,
                selected: post.liked,
                label: post.liked
                    ? l.getVariableText(
                        frText: 'Retirer la mention J’aime',
                        crText: 'Retire renmen an',
                        enText: 'Unlike')
                    : l.getVariableText(
                        frText: 'J’aime', crText: 'Renmen', enText: 'Like'),
                onTap: _busy
                    ? null
                    : () => _act(
                        post,
                        () async => _update(
                            await _service.setLiked(post.id, !post.liked)))),
            _CountAction(
                icon: Icons.chat_bubble_outline_rounded,
                count: post.commentCount,
                label: l.getText('bingo_story_comments'),
                onTap: _busy
                    ? null
                    : () => _act(
                        post,
                        () => showCommunityComments(
                            context: context,
                            service: _service,
                            post: post,
                            onPostUpdated: _update))),
            Builder(
                builder: (anchor) => IconButton(
                    tooltip: l.getVariableText(
                        frText: 'Partager', crText: 'Pataje', enText: 'Share'),
                    onPressed: _busy
                        ? null
                        : () => _act(post, () => _share(post, anchor)),
                    icon: const Icon(Icons.share_outlined))),
            if (post.isMine)
              PopupMenuButton<String>(
                color: theme.secondaryBackground,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(tokens.radius.md)),
                tooltip: l.getVariableText(
                    frText: 'Gérer mon statut',
                    enText: 'Manage my status',
                    crText: 'Jere estati mwen'),
                enabled: !_busy,
                onSelected: (action) => action == 'report'
                    ? _report(post, report)
                    : _act(post, () => _manage(post, action)),
                itemBuilder: (_) => [
                  PopupMenuItem(
                      value: 'edit',
                      child: Text(l.editStatus, style: theme.bodyMedium)),
                  PopupMenuItem(
                      value: 'delete',
                      child: Text(l.deleteStatus,
                          style:
                              theme.bodyMedium.copyWith(color: theme.error))),
                  PopupMenuItem(
                      value: 'report',
                      enabled: !reported,
                      child: Text(report,
                          style: theme.bodyMedium.copyWith(
                              color: reported
                                  ? theme.secondaryText
                                  : theme.primaryText))),
                ],
              )
            else
              IconButton(
                  tooltip: reported
                      ? l.getVariableText(
                          frText: 'Signalé',
                          crText: 'Siyale deja',
                          enText: 'Reported')
                      : report,
                  onPressed:
                      _busy || reported ? null : () => _report(post, report),
                  icon: Icon(reported
                      ? Icons.flag_rounded
                      : Icons.outlined_flag_rounded)),
          ],
        ),
      ),
    );
  }
}

class _CountAction extends StatelessWidget {
  const _CountAction(
      {required this.icon,
      required this.count,
      required this.label,
      required this.onTap,
      this.selected = false});
  final IconData icon;
  final int count;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Tooltip(
        message: label,
        child: TextButton.icon(
          onPressed: onTap,
          style: TextButton.styleFrom(
            textStyle: theme.labelLarge,
            minimumSize:
                const Size(kMinInteractiveDimension, kMinInteractiveDimension),
            foregroundColor: selected ? theme.primary : theme.primaryText,
          ),
          icon: Icon(icon, semanticLabel: label),
          label: Text('$count'),
        ));
  }
}
