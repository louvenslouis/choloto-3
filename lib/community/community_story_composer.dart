import 'dart:async';

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import '/settings/authentification/authentification_widget.dart';
import 'community_writing_access.dart';
import 'community_story_service.dart';
import 'community_story_messages.dart';

Future<String?> showCommunityStoryComposer(
  BuildContext context, {
  CommunityStoryService? service,
}) async =>
    (await showCommunityStoryEditor(context, service: service))?.id;

Future<CommunityPost?> showCommunityStoryEditor(
  BuildContext context, {
  CommunityPost? original,
  CommunityStoryService? service,
}) async {
  if (!AppStateNotifier.instance.loggedIn) {
    await context.pushNamed(AuthentificationWidget.routeName);
    return null;
  }
  final theme = FlutterFlowTheme.of(context);
  return showModalBottomSheet<CommunityPost>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: theme.secondaryBackground,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
          top: Radius.circular(theme.designToken.radius.lg)),
    ),
    builder: (_) => CommunityWritingAccess(
      child: _CommunityStoryComposer(
          original: original,
          service: service ?? CommunityStoryService.instance),
    ),
  );
}

class _CommunityStoryComposer extends StatefulWidget {
  const _CommunityStoryComposer({required this.service, this.original});
  final CommunityPost? original;
  final CommunityStoryService service;

  @override
  State<_CommunityStoryComposer> createState() =>
      _CommunityStoryComposerState();
}

class _CommunityStoryComposerState extends State<_CommunityStoryComposer>
    with WidgetsBindingObserver {
  late final _text = TextEditingController(text: widget.original?.text);
  DateTime? _suspendedUntil;
  String? _lastAttempt;
  String _requestId = CommunityStoryService.newRequestId();
  String? _errorCode;
  bool _sending = false;

  Timer? _expiry;

  @override
  void initState() {
    super.initState();
    final post = widget.original;
    if (post != null) {
      WidgetsBinding.instance.addObserver(this);
      _expiry = Timer(post.remaining, _closeExpired);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.original?.isExpired == true) {
      _closeExpired();
    }
  }

  void _closeExpired() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      Navigator.pop(context);
    } else {
      route.navigator?.removeRoute(route);
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final text = _text.text.trim();
    if (_sending ||
        text.isEmpty ||
        text.runes.length > CommunityStoryService.maxPostLength) {
      return;
    }
    if (_lastAttempt != null && _lastAttempt != text) {
      _requestId = CommunityStoryService.newRequestId();
    }
    _lastAttempt = text;
    setState(() {
      _errorCode = null;
      _sending = true;
    });
    try {
      final original = widget.original;
      final post = original == null
          ? await widget.service.publish(text, requestId: _requestId)
          : await widget.service.edit(original, text);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, post);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _suspendedUntil =
              error is CommunityStoryException ? error.suspendedUntil : null;
          _errorCode =
              error is CommunityStoryException ? error.code : 'unknown';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final l = FFLocalizations.of(context);
    final length = _text.text.trim().runes.length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(tokens.spacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                    child: Text(
                        widget.original == null
                            ? l.getText('community_add')
                            : l.editStatus,
                        style: theme.titleLarge)),
                IconButton(
                  tooltip: l.getText('story_close'),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _sending ? null : () => Navigator.pop(context),
                ),
              ]),
              SizedBox(height: tokens.spacing.sm),
              TextField(
                key: const ValueKey('community-post-input'),
                controller: _text,
                enabled: !_sending,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: CommunityStoryService.maxPostLength,
                textCapitalization: TextCapitalization.sentences,
                style: theme.bodyLarge,
                decoration: InputDecoration(
                  counterStyle: theme.labelSmall,
                  counterText: '$length/${CommunityStoryService.maxPostLength}',
                  hintText: l.getVariableText(
                    frText: 'Votre statut anonyme…',
                    crText: 'Estati anonim ou…',
                    enText: 'Your anonymous status…',
                  ),
                ),
                onChanged: (_) => setState(() => _errorCode = null),
              ),
              if (_errorCode != null)
                Text(
                    _suspendedUntil != null
                        ? l.suspended(context, _suspendedUntil!)
                        : _errorCode == 'not-found'
                            ? l.unavailableStory
                            : _errorCode == 'aborted'
                                ? l.getVariableText(
                                    frText:
                                        'Ce statut a changé. Rouvrez-le pour le modifier.',
                                    enText:
                                        'This status changed. Reopen it to edit.',
                                    crText:
                                        'Estati a chanje. Relouvri l pou modifye l.')
                                : _errorCode == 'unavailable'
                                    ? l.communityOffline
                                    : l.communityError,
                    style: theme.bodyMedium.copyWith(color: theme.error)),
              SizedBox(height: tokens.spacing.md),
              FFButtonWidget(
                key: const ValueKey('community-publish'),
                text: widget.original != null
                    ? l.saveStatus
                    : l.getVariableText(
                        frText: 'Publier', enText: 'Post', crText: 'Pibliye'),
                iconData: widget.original == null
                    ? Icons.send_rounded
                    : Icons.check_rounded,
                onPressed: _sending ||
                        length == 0 ||
                        length > CommunityStoryService.maxPostLength
                    ? null
                    : _publish,
                options: FFButtonOptions(
                  color: theme.primary,
                  disabledColor: theme.alternate,
                  disabledTextColor: theme.secondaryText,
                  height: kMinInteractiveDimension,
                  textStyle: theme.labelLarge.copyWith(color: theme.onPrimary),
                  borderRadius: BorderRadius.circular(tokens.radius.md),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
