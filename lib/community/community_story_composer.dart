import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/internationalization.dart';
import '/flutter_flow/nav/nav.dart';
import '/payments/proof_image.dart';
import '/settings/authentification/authentification_widget.dart';
import '/support/support_audio.dart';
import '/support/support_audio_player.dart';
import '/support/support_text.dart';
import '/support/support_voice_recorder.dart';
import 'community_media_preparation.dart';
import 'community_story_media.dart';
import 'community_visibility.dart';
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
  Future<Uint8List?> Function()? pickImage,
  SupportVoiceRecorder Function()? recorderFactory,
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
    builder: (sheet) => CommunityVisibilityGate(
      onDisabled: () {
        final route = ModalRoute.of(sheet);
        if (route?.isCurrent == true) Navigator.pop(sheet);
      },
      child: CommunityWritingAccess(
        child: _CommunityStoryComposer(
            original: original,
            pickImage: pickImage,
            recorderFactory: recorderFactory,
            service: service ?? CommunityStoryService.instance),
      ),
    ),
  );
}

class _CommunityStoryComposer extends StatefulWidget {
  const _CommunityStoryComposer({
    required this.service,
    this.original,
    this.pickImage,
    this.recorderFactory,
  });
  final CommunityPost? original;
  final CommunityStoryService service;
  final Future<Uint8List?> Function()? pickImage;
  final SupportVoiceRecorder Function()? recorderFactory;

  @override
  State<_CommunityStoryComposer> createState() =>
      _CommunityStoryComposerState();
}

class _CommunityStoryComposerState extends State<_CommunityStoryComposer>
    with WidgetsBindingObserver {
  late final _text = TextEditingController(text: widget.original?.text);
  CommunityStoryException? _suspension;
  (String, Uint8List?)? _lastAttempt;
  String _requestId = CommunityStoryService.newRequestId();
  String? _errorCode;
  bool _sending = false;
  bool _preparing = false;
  SupportVoiceRecorder? _recorder;
  Timer? _recordingTimer;
  int _seconds = 0;
  ({
    CommunityMedia type,
    Uint8List bytes,
    Uint8List? compressedVoice,
    int? durationMs,
  })? _attachment;

  bool get _recording => _recordingTimer != null;
  CommunityMedia? get _media => _attachment?.type ?? widget.original?.media;
  bool get _busy => _sending || _preparing;
  bool get _canAttach =>
      !_busy && !_recording && widget.original == null && _attachment == null;

  Timer? _expiry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final post = widget.original;
    if (post != null) {
      _expiry = Timer(post.remaining, _closeExpired);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_recording &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached)) {
      unawaited(_stopVoice());
    }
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
    _recordingTimer?.cancel();
    unawaited(_recorder?.dispose().catchError((Object _) {}));
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    super.dispose();
  }

  void _removeAttachment() {
    setState(() {
      _attachment = null;
      _errorCode = null;
    });
  }

  Future<void> _pickImage() async {
    if (!_canAttach) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _preparing = true;
      _errorCode = null;
    });
    try {
      final image = await pickPreparedPrivateImage(
          pickImage: widget.pickImage, prepare: prepareCommunityImage);
      if (mounted && image != null) {
        setState(() => _attachment = (
              type: CommunityMedia.image,
              bytes: image,
              compressedVoice: null,
              durationMs: null
            ));
      }
    } catch (_) {
      if (mounted) setState(() => _errorCode = 'imageError');
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _recordVoice() async {
    if (!_canAttach) return;
    FocusScope.of(context).unfocus();
    SupportAudioPlayer.active.value = null;
    setState(() {
      _preparing = true;
      _errorCode = null;
    });
    try {
      _recorder ??=
          widget.recorderFactory?.call() ?? DeviceSupportVoiceRecorder();
      await _recorder!.start(() => unawaited(_stopVoice()));
      if (!mounted) return;
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == AppLifecycleState.hidden ||
          state == AppLifecycleState.paused ||
          state == AppLifecycleState.detached) {
        await _recorder!.cancel();
        return;
      }
      _seconds = 0;
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (timer.tick >= maxSupportAudioSeconds) {
          unawaited(_stopVoice());
        } else {
          setState(() => _seconds = timer.tick);
        }
      });
    } catch (error) {
      await _recorder?.cancel().catchError((Object _) {});
      if (mounted) {
        setState(() => _errorCode = error is MicrophonePermissionDenied
            ? 'audioPermission'
            : 'audioError');
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _stopVoice({bool discard = false}) async {
    if (!_recording || _busy || !mounted) return;
    _recordingTimer?.cancel();
    setState(() => _preparing = true);
    try {
      if (discard) {
        await _recorder!.cancel();
      } else {
        final audio = await _recorder!.stop();
        if (!mounted) return;
        // Keep the recording available even if compression fails.
        final compressed = await compute(compressCommunityVoice, audio.bytes)
            .catchError((Object _) => null);
        if (mounted) {
          setState(() => _attachment = (
                type: CommunityMedia.voice,
                bytes: audio.bytes,
                compressedVoice: compressed,
                durationMs: audio.durationMs
              ));
        }
      }
    } catch (_) {
      await _recorder?.cancel().catchError((Object _) {});
      if (mounted) setState(() => _errorCode = 'audioError');
    } finally {
      if (mounted) {
        setState(() {
          _recordingTimer = null;
          _preparing = false;
        });
      }
    }
  }

  Future<void> _publish() async {
    final text = _text.text.trim();
    if (_busy ||
        _recording ||
        (text.isEmpty && _media == null) ||
        text.runes.length > CommunityStoryService.maxPostLength) {
      return;
    }
    final attempt = (text, _attachment?.bytes);
    if (_lastAttempt != null && _lastAttempt != attempt) {
      _requestId = CommunityStoryService.newRequestId();
    }
    _lastAttempt = attempt;
    SupportAudioPlayer.active.value = null;
    setState(() {
      _errorCode = null;
      _sending = true;
    });
    try {
      final original = widget.original;
      final attachment = _attachment;
      final CommunityPost post;
      if (original != null) {
        post = await widget.service.edit(original, text);
      } else if (attachment != null) {
        post = await widget.service.publishMedia(text,
            media: attachment.type,
            bytes: attachment.bytes,
            compressedVoice: attachment.compressedVoice,
            language: FFLocalizations.of(context).languageCode,
            requestId: _requestId);
      } else {
        post = await widget.service.publish(text, requestId: _requestId);
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, post);
      }
    } catch (error) {
      if (mounted) {
        if (error is CommunityStoryException && error.suspendedUntil != null) {
          FocusScope.of(context).unfocus();
        }
        setState(() {
          _sending = false;
          _suspension =
              error is CommunityStoryException && error.suspendedUntil != null
                  ? error
                  : null;
          _errorCode =
              error is CommunityStoryException ? error.code : 'unknown';
        });
      }
    }
  }

  String _errorMessage(FFLocalizations l) {
    if (_suspension != null && _errorCode == 'permission-denied') {
      return l.suspended(context, _suspension!.suspendedUntil!,
          automatic: _suspension!.automaticSuspension);
    }
    return switch (_errorCode) {
      'audioPermission' ||
      'audioError' ||
      'imageError' =>
        supportText(context, _errorCode!),
      'not-found' => l.unavailableStory,
      'unavailable' => l.communityOffline,
      'aborted' => l.getVariableText(
          frText: 'Ce statut a changé. Rouvrez-le pour le modifier.',
          enText: 'This status changed. Reopen it to edit.',
          crText: 'Estati a chanje. Relouvri l pou modifye l.'),
      _ => l.communityError,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final l = FFLocalizations.of(context);
    final length = _text.text.trim().runes.length;
    final media = _media;
    final attachment = _attachment;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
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
              if (media != null) ...[
                CommunityStoryMedia(
                  key: ObjectKey(attachment?.bytes ?? widget.original),
                  type: media,
                  durationMs:
                      attachment?.durationMs ?? widget.original?.durationMs,
                  load: attachment == null
                      ? () => widget.service.loadMedia(widget.original!)
                      : () async => attachment.bytes,
                  maxImageHeight: MediaQuery.sizeOf(context).height *
                      (keyboard > 0 ? .12 : .32),
                ),
                SizedBox(height: tokens.spacing.sm),
              ],
              TextField(
                key: const ValueKey('community-post-input'),
                controller: _text,
                enabled: !_sending && !_recording,
                autofocus: widget.original?.media == null,
                minLines: media != null || keyboard > 0 ? 1 : 3,
                maxLines: 6,
                maxLength: CommunityStoryService.maxPostLength,
                textCapitalization: TextCapitalization.sentences,
                style: theme.bodyLarge,
                decoration: InputDecoration(
                  counterStyle:
                      theme.labelSmall.copyWith(color: tokens.home.mutedText),
                  counterText: '$length/${CommunityStoryService.maxPostLength}',
                  hintText: media != null
                      ? l.getVariableText(
                          frText: 'Ajouter une légende…',
                          enText: 'Add a caption…',
                          crText: 'Ajoute yon lejann…',
                        )
                      : l.getVariableText(
                          frText: 'Votre statut…',
                          crText: 'Estati ou…',
                          enText: 'Your status…',
                        ),
                ),
                onChanged: (_) => setState(() => _errorCode = null),
              ),
              if (_errorCode != null)
                Text(_errorMessage(l),
                    style: theme.bodyMedium.copyWith(color: theme.error)),
              SizedBox(height: tokens.spacing.md),
              if (_recording)
                Row(children: [
                  IconButton(
                    tooltip: supportText(context, 'removeAudio'),
                    icon:
                        Icon(Icons.delete_outline_rounded, color: theme.error),
                    onPressed: _busy ? null : () => _stopVoice(discard: true),
                  ),
                  Expanded(
                      child: Text(
                          '${supportAudioTime(Duration(seconds: _seconds))} / ${supportAudioTime(const Duration(seconds: maxSupportAudioSeconds))}',
                          textAlign: TextAlign.center,
                          style: theme.titleMedium)),
                  Tooltip(
                    message: supportText(context, 'stopAudio'),
                    child: FlutterFlowIconButton(
                      buttonSize: kMinInteractiveDimension,
                      borderRadius: tokens.radius.full,
                      fillColor: theme.primary,
                      onPressed: _busy ? null : _stopVoice,
                      icon: Icon(Icons.stop_rounded, color: theme.onPrimary),
                    ),
                  ),
                ])
              else
                Row(children: [
                  if (widget.original == null) ...[
                    if (_preparing)
                      const SizedBox.square(
                          dimension: kMinInteractiveDimension,
                          child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2)))
                    else if (attachment != null)
                      IconButton(
                        tooltip: supportText(
                            context,
                            media == CommunityMedia.voice
                                ? 'removeAudio'
                                : 'removeImage'),
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: theme.error,
                        onPressed: _busy ? null : _removeAttachment,
                      )
                    else ...[
                      IconButton(
                        tooltip: supportText(context, 'attachImage'),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        color: theme.primary,
                        onPressed: _canAttach ? _pickImage : null,
                      ),
                      IconButton(
                        tooltip: supportText(context, 'recordAudio'),
                        icon: const Icon(Icons.mic_rounded),
                        color: theme.primary,
                        onPressed: _canAttach ? _recordVoice : null,
                      ),
                    ],
                    SizedBox(width: tokens.spacing.sm),
                  ],
                  Expanded(
                      child: FFButtonWidget(
                    key: const ValueKey('community-publish'),
                    text: widget.original != null
                        ? l.saveStatus
                        : l.getVariableText(
                            frText: 'Publier',
                            enText: 'Post',
                            crText: 'Pibliye'),
                    iconData: widget.original == null
                        ? Icons.send_rounded
                        : Icons.check_rounded,
                    onPressed: _busy ||
                            (length == 0 && media == null) ||
                            length > CommunityStoryService.maxPostLength
                        ? null
                        : _publish,
                    options: FFButtonOptions(
                      color: theme.primary,
                      disabledColor: theme.alternate,
                      disabledTextColor: theme.secondaryText,
                      height: kMinInteractiveDimension,
                      textStyle:
                          theme.labelLarge.copyWith(color: theme.onPrimary),
                      borderRadius: BorderRadius.circular(tokens.radius.md),
                    ),
                  )),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
