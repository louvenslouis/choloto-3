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
}) async {
  if (!AppStateNotifier.instance.loggedIn) {
    await context.pushNamed(AuthentificationWidget.routeName);
    return null;
  }
  final theme = FlutterFlowTheme.of(context);
  return showModalBottomSheet<String>(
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
          service: service ?? CommunityStoryService.instance),
    ),
  );
}

class _CommunityStoryComposer extends StatefulWidget {
  const _CommunityStoryComposer({required this.service});
  final CommunityStoryService service;

  @override
  State<_CommunityStoryComposer> createState() =>
      _CommunityStoryComposerState();
}

class _CommunityStoryComposerState extends State<_CommunityStoryComposer> {
  final _text = TextEditingController();
  String? _lastAttempt;
  String _requestId = CommunityStoryService.newRequestId();
  String? _errorCode;
  bool _sending = false;

  @override
  void dispose() {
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
      final post = await widget.service.publish(text, requestId: _requestId);
      if (mounted) Navigator.pop(context, post.id);
    } catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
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
                    child: Text(l.getText('community_add'),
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
                    _errorCode == 'unavailable'
                        ? l.communityOffline
                        : l.communityError,
                    style: theme.bodyMedium.copyWith(color: theme.error)),
              SizedBox(height: tokens.spacing.md),
              FFButtonWidget(
                key: const ValueKey('community-publish'),
                text: l.getVariableText(
                    frText: 'Publier', enText: 'Post', crText: 'Pibliye'),
                iconData: Icons.send_rounded,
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
