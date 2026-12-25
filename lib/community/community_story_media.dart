import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/support/support_audio.dart';
import '/support/support_audio_player.dart';
import '/support/support_text.dart';
import 'community_story_service.dart';

/// Key by post (or draft) so changing stories releases the current player.
/// Only the visible picture is fetched. Voice files wait for a tap.
class CommunityStoryMedia extends StatefulWidget {
  const CommunityStoryMedia({
    super.key,
    required this.type,
    required this.load,
    required this.maxImageHeight,
    this.durationMs,
  });

  final CommunityMedia type;
  final Future<Uint8List> Function() load;
  final double maxImageHeight;
  final int? durationMs;

  @override
  State<CommunityStoryMedia> createState() => _CommunityStoryMediaState();
}

class _CommunityStoryMediaState extends State<CommunityStoryMedia> {
  MemoryImage? _image;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.type == CommunityMedia.image) _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await widget.load();
      if (mounted) setState(() => _image = MemoryImage(bytes));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_image?.evict());
    super.dispose();
  }

  Widget _retry() => TextButton.icon(
        onPressed: () {
          unawaited(_image?.evict());
          setState(() {
            _image = null;
            _failed = false;
          });
          _loadImage();
        },
        icon: const Icon(Icons.refresh_rounded),
        label: Text(FFLocalizations.of(context).getText('story_retry')),
      );

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    if (widget.type == CommunityMedia.voice) {
      return Center(
        child: DecoratedBox(
          decoration: tokens.home.panel,
          child: Padding(
            padding: EdgeInsets.all(tokens.spacing.sm),
            child: SupportAudioPlayer(
              highlightPlay: true,
              durationMs: widget.durationMs,
              load: () async => SupportAudio.fromWav(await widget.load()),
            ),
          ),
        ),
      );
    }
    if (_failed) return Center(child: _retry());
    if (_image == null) {
      return Center(child: CircularProgressIndicator(color: theme.primary));
    }
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxImageHeight),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(tokens.radius.md),
          child: Image(
            image: _image!,
            fit: BoxFit.contain,
            semanticLabel: supportText(context, 'imageMessage'),
            errorBuilder: (_, __, ___) => _retry(),
          ),
        ),
      ),
    );
  }
}
