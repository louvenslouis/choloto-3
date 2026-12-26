import 'dart:async';

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'community_story_service.dart';
import 'community_writing_access.dart';
import 'community_story_messages.dart';

Future<void> showCommunityComments({
  required BuildContext context,
  required CommunityStoryService service,
  required CommunityPost post,
  required ValueChanged<CommunityPost> onPostUpdated,
  bool autofocus = false,
}) {
  final theme = FlutterFlowTheme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    backgroundColor: theme.secondaryBackground,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
          top: Radius.circular(theme.designToken.radius.lg)),
    ),
    builder: (_) => _Comments(
        service: service,
        post: post,
        onPostUpdated: onPostUpdated,
        autofocus: autofocus),
  );
}

class _Comments extends StatefulWidget {
  const _Comments(
      {required this.service,
      required this.post,
      required this.onPostUpdated,
      required this.autofocus});
  final bool autofocus;
  final CommunityStoryService service;
  final CommunityPost post;
  final ValueChanged<CommunityPost> onPostUpdated;

  @override
  State<_Comments> createState() => _CommentsState();
}

class _CommentsState extends State<_Comments> with WidgetsBindingObserver {
  final _comments = <CommunityComment>[];
  final _input = TextEditingController();
  final _listController = ScrollController();
  String _requestId = CommunityStoryService.newRequestId();
  String? _lastAttempt;
  String? _cursor;
  String? _loadError;
  String? _sendError;
  DateTime? _suspendedUntil;
  bool _loading = false;
  bool _sending = false;
  bool _expired = false;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer(widget.post.remaining, _expire);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.post.isExpired) _expire();
  }

  void _expire() {
    if (mounted && !_expired) setState(() => _expired = true);
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _listController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || _expired) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final page =
          await widget.service.comments(widget.post.id, cursor: _cursor);
      if (!mounted || _expired) return;
      final existing = _comments.map((item) => item.id).toSet();
      setState(() {
        _comments.addAll(page.items.where((item) => existing.add(item.id)));
        _cursor = page.nextCursor;
      });
    } catch (error) {
      if (!mounted) return;
      final code = error is CommunityStoryException ? error.code : 'unknown';
      if (code == 'not-found') {
        _expire();
      } else {
        setState(() => _loadError = code);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (_sending ||
        text.isEmpty ||
        text.runes.length > CommunityStoryService.maxCommentLength ||
        _expired) {
      return;
    }
    if (_lastAttempt != null && _lastAttempt != text) {
      _requestId = CommunityStoryService.newRequestId();
    }
    _lastAttempt = text;
    setState(() {
      _sendError = null;
      _sending = true;
    });
    try {
      final onPostUpdated = widget.onPostUpdated;
      final result = await widget.service
          .comment(widget.post.id, text, requestId: _requestId);
      // The viewer still owns the count if the sheet closed during the request.
      onPostUpdated(result.post);
      if (!mounted || _expired) return;
      _input.clear();
      _requestId = CommunityStoryService.newRequestId();
      _lastAttempt = null;
      setState(() {
        _comments.removeWhere((c) => c.id == result.comment.id);
        _comments.insert(0, result.comment);
      });
      if (_listController.hasClients) _listController.jumpTo(0);
    } catch (error) {
      if (!mounted) return;
      final code = error is CommunityStoryException ? error.code : 'unknown';
      if (code == 'not-found') {
        _expire();
      } else {
        setState(() {
          _sendError = code;
          _suspendedUntil =
              error is CommunityStoryException ? error.suspendedUntil : null;
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final s = theme.designToken.spacing;
    final l = FFLocalizations.of(context);
    final length = _input.text.trim().runes.length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .85,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.xs),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: Text(l.getText('bingo_story_comments'),
                        style: theme.titleLarge)),
                IconButton(
                    tooltip: l.getText('story_close'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context)),
              ]),
              if (_expired)
                Expanded(
                    child: Center(
                        child:
                            Text(l.unavailableStory, style: theme.bodyLarge)))
              else ...[
                Expanded(
                    child: ListView.builder(
                  controller: _listController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: _comments.length + 1,
                  itemBuilder: (context, index) {
                    if (index < _comments.length) {
                      return Container(
                        margin: EdgeInsets.symmetric(vertical: s.xs),
                        padding: EdgeInsets.all(s.md),
                        decoration: theme.designToken.home.panel,
                        child:
                            Text(_comments[index].text, style: theme.bodyLarge),
                      );
                    }
                    if (_loading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (_loadError != null) {
                      return Column(children: [
                        Text(
                            _loadError == 'unavailable'
                                ? l.communityOffline
                                : l.communityError,
                            style: theme.bodyMedium),
                        TextButton(
                            onPressed: _load,
                            child: Text(l.getText('story_retry'))),
                      ]);
                    }
                    if (_cursor != null) {
                      return TextButton(
                          onPressed: _load, child: Text(l.moreComments));
                    }
                    if (_comments.isEmpty) {
                      return Padding(
                        padding: EdgeInsets.all(s.lg),
                        child: Center(
                            child: Text(l.getText('bingo_comments_empty_title'),
                                style: theme.bodyMedium)),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                )),
                if (_sendError != null)
                  Text(
                      _suspendedUntil != null
                          ? l.suspended(context, _suspendedUntil!)
                          : _sendError == 'unavailable'
                              ? l.communityOffline
                              : l.getText('bingo_story_comment_error'),
                      style: theme.bodySmall.copyWith(color: theme.error)),
                CommunityWritingAccess(
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                      Expanded(
                          child: TextField(
                        key: const ValueKey('community-comment-input'),
                        autofocus: widget.autofocus,
                        controller: _input,
                        enabled: !_sending,
                        minLines: 1,
                        maxLines: 2,
                        maxLength: CommunityStoryService.maxCommentLength,
                        decoration: InputDecoration(
                            hintText: l.getText('bingo_comment_short'),
                            counterStyle: theme.labelSmall,
                            counterText: length >
                                    CommunityStoryService.maxCommentLength
                                ? '$length/${CommunityStoryService.maxCommentLength}'
                                : ''),
                        style: theme.bodyLarge,
                        onChanged: (_) => setState(() => _sendError = null),
                      )),
                      IconButton(
                        key: const ValueKey('community-comment-send'),
                        tooltip: l.getText('bingo_story_comment_send'),
                        color: theme.primary,
                        onPressed: _sending ||
                                length == 0 ||
                                length > CommunityStoryService.maxCommentLength
                            ? null
                            : _send,
                        icon: _sending
                            ? const SizedBox.square(
                                dimension: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send_rounded),
                      ),
                    ])),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
