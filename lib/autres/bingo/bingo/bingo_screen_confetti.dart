import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

import 'bingo_confetti_sound.dart'
    if (dart.library.js_interop) 'bingo_confetti_sound_web.dart';

/// Plays the Bingo burst in viewport coordinates, outside the portrait card.
class BingoScreenConfetti extends StatefulWidget {
  const BingoScreenConfetti({
    super.key,
    required this.storyId,
    required this.child,
  });

  /// A null ID marks a non-Bingo page in the mixed story reader.
  final Object? storyId;
  final Widget child;

  static void replay(BuildContext context) {
    context.findAncestorStateOfType<_BingoScreenConfettiState>()?.replay();
  }

  @override
  State<BingoScreenConfetti> createState() => _BingoScreenConfettiState();
}

class _BingoScreenConfettiState extends State<BingoScreenConfetti> {
  int _burst = 0;
  BingoConfettiSound? _sound;

  void _stopSound() {
    final sound = _sound;
    _sound = null;
    if (sound != null) unawaited(sound.dispose());
  }

  Future<void> _playFeedback() async {
    _stopSound();
    _sound = BingoConfettiSound()..play();
    try {
      await HapticFeedback.lightImpact();
    } on PlatformException {
      // Haptics are optional on devices without an available vibration motor.
    }
  }

  @override
  void didUpdateWidget(BingoScreenConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.storyId != oldWidget.storyId) _stopSound();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _stopSound();
  }

  @override
  void dispose() {
    _stopSound();
    super.dispose();
  }

  void replay() {
    if (widget.storyId != null && !MediaQuery.disableAnimationsOf(context)) {
      _stopSound();
      setState(() => _burst++);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerUp: (_) => _sound?.retryAfterGesture(),
            child: widget.child,
          ),
          if (widget.storyId != null &&
              !MediaQuery.disableAnimationsOf(context))
            Positioned.fill(
              child: IgnorePointer(
                key: const ValueKey('bingo-screen-confetti'),
                child: ExcludeSemantics(
                  child: ClipRect(
                    child: Lottie.asset(
                      'assets/jsons/Confetti.json',
                      key: ValueKey((widget.storyId, _burst)),
                      fit: BoxFit.cover,
                      repeat: false,
                      onLoaded: (_) => unawaited(_playFeedback()),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}
