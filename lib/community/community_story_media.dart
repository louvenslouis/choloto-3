import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '/components/voice_wave.dart';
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
    this.maxImageHeight = double.infinity,
    this.reader = false,
    this.onArtworkReady,
    this.holdVoice = false,
    this.onVoiceProgress,
    this.durationMs,
  });

  final CommunityMedia type;
  final Future<Uint8List> Function() load;
  final double maxImageHeight;
  final int? durationMs;
  final ValueChanged<Widget>? onArtworkReady;
  final bool holdVoice;
  final ValueChanged<double>? onVoiceProgress;

  final bool reader;

  @override
  State<CommunityStoryMedia> createState() => _CommunityStoryMediaState();
}

class _CommunityStoryMediaState extends State<CommunityStoryMedia> {
  MemoryImage? _image;
  bool _failed = false;
  bool _decoded = false;
  // An idle motif until the listener requests the actual WAV.
  List<int> _peaks = const [
    30,
    62,
    112,
    164,
    128,
    75,
    92,
    145,
    216,
    185,
    102,
    76,
    43,
    108,
    181,
    152,
    86,
    44
  ];

  Future<SupportAudio> _loadAudio() async {
    final audio = SupportAudio.fromWav(await widget.load());
    if (mounted && widget.reader) {
      final data = ByteData.sublistView(audio.bytes, 44);
      final samples = data.lengthInBytes ~/ 2;
      _peaks = List.generate(64, (i) {
        var peak = 0;
        for (var j = samples * i ~/ 64; j < samples * (i + 1) ~/ 64; j++) {
          peak = math.max(peak, data.getInt16(j * 2, Endian.little).abs());
        }
        return (255 * math.sqrt(peak / 32768)).round();
      });
      final color = FlutterFlowTheme.of(context).primary;
      widget.onArtworkReady
          ?.call(CustomPaint(painter: VoiceWave(_peaks, 0, color, color)));
    }
    return audio;
  }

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
            _decoded = false;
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
    final reader = widget.reader;
    if (widget.type == CommunityMedia.voice) {
      final player = SupportAudioPlayer(
        highlightPlay: true,
        durationMs: widget.durationMs,
        load: _loadAudio,
        held: widget.holdVoice,
        onProgress: widget.onVoiceProgress,
        progressBuilder: !reader
            ? null
            : (progress) => SizedBox(
                width: double.infinity,
                height: tokens.spacing.xl,
                child: CustomPaint(
                    painter: VoiceWave(_peaks, progress, theme.primary,
                        tokens.home.mutedText))),
      );
      if (reader) return player;
      return Center(
          child: Container(
        decoration: tokens.home.panel,
        padding: EdgeInsets.all(tokens.spacing.sm),
        child: player,
      ));
    }
    if (_failed) return Center(child: _retry());
    if (_image == null) {
      return Center(child: CircularProgressIndicator(color: theme.primary));
    }
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxImageHeight),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(tokens.radius.md),
          child: Image(
              image: _image!,
              fit: BoxFit.contain,
              semanticLabel: supportText(context, 'imageMessage'),
              frameBuilder: (_, child, frame, __) {
                if (reader && frame != null && !_decoded) {
                  _decoded = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || _image == null) return;
                    widget.onArtworkReady?.call(Image(
                      image: _image!,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ));
                  });
                }
                return IgnorePointer(child: child);
              },
              errorBuilder: (_, __, ___) => _retry()),
        ),
      ),
    );
  }
}
