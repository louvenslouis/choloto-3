import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

import 'bingo_ball_backdrop.dart';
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
  // The three ribbons use keyed outlines. Runtime Lottie trim paths caused
  // recursive path measurement while painting these ribbons on the Web.
  static const _asset = 'assets/jsons/Confetti.json';
  static BingoConfettiSound? _spare;

  static Future<void> _preloadCard(BuildContext context) => Future.wait([
        BingoBallBackdrop.preload(context),
        precacheImage(
            const AssetImage('assets/images/bingo/story_ticket.webp'), context),
      ]);

  static void warmUp(BuildContext context) {
    unawaited(_preloadCard(context));
    unawaited(precacheImage(
        const AssetImage('assets/images/bg_bingo_-_Moyenne.jpeg'), context));
    if (MediaQuery.disableAnimationsOf(context)) return;
    AssetLottie(_asset, backgroundLoading: true)
        .load(context: context)
        .ignore();
    unawaited((_spare ??= BingoConfettiSound()).prepare());
  }

  static void releaseWarmup() {
    final spare = _spare;
    _spare = null;
    if (spare != null) unawaited(spare.dispose());
  }

  static BingoConfettiSound _takeSound() {
    final sound = _spare ?? BingoConfettiSound();
    _spare = null;
    return sound;
  }

  static void replay(BuildContext context) {
    context.findAncestorStateOfType<_BingoScreenConfettiState>()?.replay();
  }

  @override
  State<BingoScreenConfetti> createState() => _BingoScreenConfettiState();
}

class _BingoScreenConfettiState extends State<BingoScreenConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  Timer? _audioDeadline;
  BingoConfettiSound? _sound;
  int _burst = 0;
  bool _enabled = false;
  bool _showBurst = false;
  Future<void>? _cardReady;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this);
  }

  void _resetBurst() {
    _audioDeadline?.cancel();
    final previous = _sound;
    if (previous != null) unawaited(previous.dispose());
    _burst++;
    _showBurst = false;
    _animation.reset();
    _sound = _enabled ? BingoScreenConfetti._takeSound() : null;
    final sound = _sound;
    if (sound != null) {
      _cardReady = BingoScreenConfetti._preloadCard(context);
      unawaited(sound.prepare());
    }
  }

  @override
  void didUpdateWidget(BingoScreenConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.storyId != oldWidget.storyId) _sync(force: true);
  }

  void _sync({bool force = false}) {
    final enabled =
        widget.storyId != null && !MediaQuery.disableAnimationsOf(context);
    if (enabled == _enabled && !force) return;
    _enabled = enabled;
    _resetBurst();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void dispose() {
    _audioDeadline?.cancel();
    final sound = _sound;
    _sound = null;
    if (sound != null) unawaited(sound.dispose());
    _animation.dispose();
    super.dispose();
  }

  void replay() {
    if (_enabled) setState(_resetBurst);
  }

  bool get _visible =>
      mounted &&
      _enabled &&
      ModalRoute.of(context)?.isCurrent != false &&
      TickerMode.valuesOf(context).enabled &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);

  Future<void> _start(int burst, LottieComposition composition) async {
    final sound = _sound;
    if (sound == null || burst != _burst) return;
    // A missing or slow audio device must never hold up the reader or play
    // a delayed chime after the visual has already started.
    await _cardReady;
    if (!mounted || burst != _burst) return;
    var scheduled = false;
    void scheduleBurst() {
      if (scheduled || !mounted || burst != _burst) return;
      scheduled = true;
      _audioDeadline?.cancel();
      if (!_visible) return;
      // Reveal frame zero first, then dispatch both device commands as that
      // frame finishes painting. Until now Lottie could load but not paint.
      setState(() => _showBurst = true);
      final binding = WidgetsBinding.instance;
      binding.addPostFrameCallback((_) {
        if (!mounted || burst != _burst || !_visible) return;
        _animation.duration = composition.duration;
        _animation.forward(from: 0);
        sound.playPrepared();
        unawaited(_impact());
      });
      binding.ensureVisualUpdate();
    }

    _audioDeadline = Timer(const Duration(milliseconds: 160), scheduleBurst);
    await sound.prepare();
    scheduleBurst();
  }

  Future<void> _impact() async {
    try {
      await HapticFeedback.lightImpact();
    } on PlatformException {
      // Haptics are optional.
    } on MissingPluginException {
      // Some platforms have no vibration motor.
    }
  }

  @override
  Widget build(BuildContext context) {
    final burst = _burst;
    return Stack(fit: StackFit.expand, children: [
      Listener(
        onPointerUp: (_) {
          if (_visible && (_sound?.retryAfterGesture() ?? false)) {
            _animation.forward(from: 0);
            unawaited(_impact());
          }
        },
        child: widget.child,
      ),
      if (_enabled)
        Positioned.fill(
          child: IgnorePointer(
            key: const ValueKey('bingo-screen-confetti'),
            child: ExcludeSemantics(
              child: ClipRect(
                child: Opacity(
                  opacity: _showBurst ? 1 : 0,
                  child: Lottie.asset(
                    BingoScreenConfetti._asset,
                    key: ValueKey(burst),
                    controller: _animation,
                    fit: BoxFit.cover,
                    repeat: false,
                    onLoaded: (composition) =>
                        unawaited(_start(burst, composition)),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
