import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/material.dart';

import '/components/choloto_loader.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/services/voice_screen_lock.dart';
import 'support_audio.dart';
import 'support_text.dart';

/// One active player across stories, chat and unsent previews.
class SupportAudioPlayer extends StatefulWidget {
  const SupportAudioPlayer(
      {super.key,
      required this.load,
      this.onPrimary = false,
      this.durationMs,
      this.highlightPlay = false,
      this.autoplay = false,
      this.keepScreenOn = false,
      this.muted = false,
      this.held = false,
      this.playbackHeld,
      this.onPlayPointerDown,
      this.onProgress,
      this.progressBuilder,
      this.playerFactory});

  final Future<SupportAudio> Function() load;
  final bool onPrimary;
  final int? durationMs;
  final bool highlightPlay;

  /// Start once when the story becomes visible, including in silent mode.
  final bool autoplay;
  final bool keepScreenOn;
  final bool muted;
  final bool held;
  final ValueListenable<bool>? playbackHeld;
  final ValueChanged<PointerDownEvent>? onPlayPointerDown;

  /// Values below 1 describe the position. Only completion emits 1.
  final ValueChanged<double>? onProgress;
  final Widget Function(double progress)? progressBuilder;
  final AudioPlayer Function()? playerFactory;

  static final active = ValueNotifier<Object?>(null);

  @override
  State<SupportAudioPlayer> createState() => _SupportAudioPlayerState();
}

class _SupportAudioPlayerState extends State<SupportAudioPlayer>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  AudioPlayer? _player;
  AnimationController? _silent;
  SupportAudio? _audio;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool _prepared = false;
  bool _completed = false;
  bool _loading = false;
  bool _playing = false;
  bool _error = false;
  bool _playRequested = false;
  bool _held = false;
  bool _resumeAfterHold = false;
  Duration _position = Duration.zero;
  Duration get _duration =>
      Duration(milliseconds: _audio?.durationMs ?? widget.durationMs ?? 0);

  void _setPlaying(bool playing) {
    _playing = playing;
    VoiceScreenLock.instance
        .setPlaying(this, playing && widget.keepScreenOn && !widget.muted);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SupportAudioPlayer.active.addListener(_activeChanged);
    widget.playbackHeld?.addListener(_syncHold);
    _held = _shouldHold;
  }

  void _activeChanged() {
    if (SupportAudioPlayer.active.value != this) {
      if (_silent?.isAnimating == true &&
          SupportAudioPlayer.active.value == null) {
        // Continue the muted story when its route becomes visible again.
        _playRequested = false;
      }
      _resumeAfterHold = false;
      _pause();
    }
  }

  bool get _visible =>
      ModalRoute.isCurrentOf(context) != false &&
      (!widget.autoplay || TickerMode.valuesOf(context).enabled);

  bool get _shouldHold {
    final state = WidgetsBinding.instance.lifecycleState;
    return widget.held ||
        widget.playbackHeld?.value == true ||
        (widget.autoplay &&
            state != null &&
            state != AppLifecycleState.resumed);
  }

  bool get _canAutoplay => widget.autoplay && !_held && _visible;

  void _scheduleAutoplay() {
    if (!widget.autoplay || _playRequested || _held) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A manual pause, completion or failed attempt must survive rebuilds.
      if (mounted && !_playRequested && _canAutoplay) {
        unawaited(_toggle(automatic: true));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(SupportAudioPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playbackHeld != oldWidget.playbackHeld) {
      oldWidget.playbackHeld?.removeListener(_syncHold);
      widget.playbackHeld?.addListener(_syncHold);
    }
    if (!widget.muted && _silent?.isAnimating == true) {
      _silent!.stop();
      _setPlaying(false);
      _playRequested = false;
    } else if (widget.muted &&
        !oldWidget.muted &&
        _player == null &&
        _silent == null &&
        !_loading &&
        !_completed) {
      // A browser may have blocked the initial attempt to play with sound.
      _playRequested = false;
    }
    _syncHold();
    if (_playing &&
        (widget.muted != oldWidget.muted ||
            widget.keepScreenOn != oldWidget.keepScreenOn)) {
      _setPlaying(true);
    }
    if (widget.muted != oldWidget.muted && _prepared) {
      unawaited(_player!.setVolume(widget.muted ? 0 : 1).catchError((Object _) {
        if (!mounted) return;
        _pause();
        setState(() {
          _error = true;
          _prepared = false;
        });
      }));
    }
  }

  void _syncHold() {
    if (_shouldHold) {
      if (!_held) {
        _held = true;
        _resumeAfterHold = _playing;
        _pause();
      }
      return;
    }
    _held = false;
    if (_resumeAfterHold && SupportAudioPlayer.active.value == this) {
      _resumeAfterHold = false;
      if (widget.autoplay) {
        _playRequested = false;
      } else {
        unawaited(_toggle());
      }
    }
    _scheduleAutoplay();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_visible) {
      _scheduleAutoplay();
    } else if (SupportAudioPlayer.active.value == this) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            !_held &&
            !_visible &&
            SupportAudioPlayer.active.value == this) {
          SupportAudioPlayer.active.value = null;
        }
      });
    }
  }

  void _pause() {
    if (_playing) {
      _silent?.stop();
      unawaited(_player?.pause().catchError((Object _) {}));
      if (mounted) setState(() => _setPlaying(false));
    }
  }

  void _complete() {
    if (!mounted) return;
    setState(() {
      _setPlaying(false);
      _completed = true;
      _position = Duration.zero;
    });
    _resumeAfterHold = false;
    if (SupportAudioPlayer.active.value == this) widget.onProgress?.call(1);
  }

  // Advance the waveform, elapsed time and story bar from the published
  // duration. No audio session or download is needed until the user unmutes.
  void _playSilent() {
    final clock = _silent ??= AnimationController(
      vsync: this,
      duration: _duration,
      animationBehavior: AnimationBehavior.preserve,
    )..addListener(() {
        final progress = _silent!.value;
        if (progress == 1) {
          _complete();
          return;
        }
        setState(() => _position = _duration * progress);
        widget.onProgress?.call(progress);
      });
    setState(() {
      _setPlaying(true);
      _completed = false;
      _error = false;
    });
    clock.forward(from: clock.isCompleted ? 0 : null);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.autoplay) {
      // A story can resume only after both the app and the story are visible.
      _syncHold();
    } else if (state != AppLifecycleState.resumed) {
      if (SupportAudioPlayer.active.value == this && !_held) {
        SupportAudioPlayer.active.value = null;
      }
      _pause();
    }
  }

  Future<void> _toggle({bool automatic = false}) async {
    if (_loading || _held) return;
    if (_playing) {
      _pause();
      return;
    }
    _playRequested = true;
    SupportAudioPlayer.active.value = this;
    bool canStart() {
      if (!mounted || SupportAudioPlayer.active.value != this) return false;
      if (automatic && !_canAutoplay) {
        _playRequested = false;
        SupportAudioPlayer.active.value = null;
        return false;
      }
      return true;
    }

    bool useClock() => widget.autoplay && widget.muted && _player == null;
    try {
      // Older posts may only have a duration in the WAV itself.
      if (!useClock() ||
          _duration <= Duration.zero ||
          _duration > const Duration(seconds: maxSupportAudioSeconds)) {
        setState(() {
          _loading = true;
          _error = false;
        });
        _audio ??= await widget.load();
        if (!canStart()) return;
      }
      if (useClock()) {
        _playSilent();
        return;
      }
      if (_player == null) {
        final player = _player = widget.playerFactory?.call() ?? AudioPlayer();
        _subscriptions.add(player.onPositionChanged.listen((position) {
          if (!mounted || _completed) return;
          setState(() => _position = position);
          widget.onProgress?.call(
              (position.inMilliseconds / _audio!.durationMs).clamp(0.0, .999));
        }));
        _subscriptions.add(player.onPlayerComplete.listen((_) => _complete()));
        _subscriptions
            .add(player.eventStream.listen((_) {}, onError: (Object _) {
          if (mounted) {
            setState(() {
              _setPlaying(false);
              _prepared = false;
              _error = true;
              _loading = false;
            });
          }
        }));
      }
      if (!_prepared) {
        // Keep the decoded source for pause/resume and repeated listening.
        await _player!.setReleaseMode(ReleaseMode.stop);
        if (!canStart()) return;
        await _player!
            .setSource(BytesSource(_audio!.bytes, mimeType: 'audio/wav'));
        if (!mounted || SupportAudioPlayer.active.value != this) return;
        _prepared = true;
        if (widget.muted) await _player!.setVolume(0);
      }
      if (!canStart()) return;
      if (_silent != null) {
        final offset = _completed ? Duration.zero : _duration * _silent!.value;
        if (offset > Duration.zero) await _player!.seek(offset);
        if (!mounted) return;
        _silent!.dispose();
        _silent = null;
      } else if (_completed) {
        await _player!.seek(Duration.zero);
      }
      if (!mounted || SupportAudioPlayer.active.value != this) return;
      _completed = false;
      if (_held) {
        _resumeAfterHold = true;
        return;
      }
      if (automatic && kIsWeb) {
        // A direct link can leave AudioContext.resume pending until a gesture.
        // Release that attempt so it cannot play later alongside a manual tap.
        try {
          await _player!.resume().timeout(const Duration(seconds: 2));
        } catch (_) {
          if (mounted) _releasePlayer();
          return;
        }
      } else {
        await _player!.resume();
      }
      if (!mounted || SupportAudioPlayer.active.value != this || _held) {
        _resumeAfterHold = _held && SupportAudioPlayer.active.value == this;
        await _player?.pause();
        return;
      }
      if (!_completed && !_error) setState(() => _setPlaying(true));
    } catch (_) {
      _prepared = false;
      if (mounted) {
        setState(() {
          _error = true;
          _setPlaying(false);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _releasePlayer() {
    _setPlaying(false);
    if (SupportAudioPlayer.active.value == this) {
      SupportAudioPlayer.active.value = null;
    }
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    unawaited(_player?.dispose().catchError((Object _) {}));
    _player = null;
    _prepared = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.playbackHeld?.removeListener(_syncHold);
    SupportAudioPlayer.active.removeListener(_activeChanged);
    _silent?.dispose();
    _releasePlayer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final color = widget.onPrimary ? theme.onPrimary : theme.primaryText;
    final duration = _duration;
    final progress = duration.inMilliseconds == 0
        ? 0.0
        : (_position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    final label = supportText(
        context,
        _error
            ? 'retry'
            : _playing
                ? 'pauseAudio'
                : 'playAudio');
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (_loading)
            SizedBox.square(
              dimension: kMinInteractiveDimension,
              child: Center(
                  child: CholotoLoader(width: 44, onPrimary: widget.onPrimary)),
            )
          else
            Listener(
                onPointerDown: widget.onPlayPointerDown,
                child: Tooltip(
                    excludeFromSemantics: true,
                    message: label,
                    child: Semantics(
                      button: true,
                      label: label,
                      child: FlutterFlowIconButton(
                        key: const ValueKey('support-audio-play'),
                        fillColor: widget.highlightPlay ? theme.primary : null,
                        buttonSize: 48,
                        borderRadius: tokens.radius.full,
                        icon: Icon(
                            _playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color:
                                widget.highlightPlay ? theme.onPrimary : color),
                        onPressed: _toggle,
                      ),
                    ))),
          SizedBox(width: tokens.spacing.sm),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(supportText(context, 'audioMessage'),
                    style: theme.bodyMedium.override(color: color)),
                SizedBox(height: tokens.spacing.xs),
                widget.progressBuilder?.call(progress) ??
                    LinearProgressIndicator(
                      value: progress,
                      color: widget.highlightPlay ? theme.primary : color,
                      backgroundColor: color.withValues(alpha: .16),
                    ),
                if (duration > Duration.zero)
                  Text(
                      '${supportAudioTime(_position)} / ${supportAudioTime(duration)}',
                      style: theme.labelSmall.override(color: color)),
              ])),
        ]),
        if (_error)
          Text(supportText(context, 'audioLoadError'),
              style: theme.bodySmall.override(color: color)),
      ]),
    );
  }
}
