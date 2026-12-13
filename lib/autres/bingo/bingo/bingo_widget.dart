import 'dart:async';

import '/autres/bingo/stackbingo/bingo_story_result_ticket.dart';
import '/backend/schema/structs/index.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';
import 'bingo_ball_backdrop.dart';
import 'bingo_screen_confetti.dart';

class BingoWidget extends StatefulWidget {
  const BingoWidget({
    super.key,
    required this.result,
    this.active = true,
    this.navigationBehind = false,
    this.embedded = false,
    this.fullBleed = false,
  });

  final DataStackStruct? result;
  final bool active;
  final bool navigationBehind;
  final bool embedded;
  final bool fullBleed;

  @override
  State<BingoWidget> createState() => _BingoWidgetState();
}

class _BingoWidgetState extends State<BingoWidget>
    with SingleTickerProviderStateMixin {
  late final _balls = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..addStatusListener(_onBallStatus);
  Timer? _nextWave;
  Future<void>? _loadingArtwork;
  bool _artworkReady = false;
  bool _loopEnabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadingArtwork ??= _prepareArtwork();
    _syncBallLoop();
  }

  Future<void> _prepareArtwork() async {
    await BingoBallBackdrop.preload(context);
    if (!mounted) return;
    _artworkReady = true;
    _syncBallLoop();
  }

  void _syncBallLoop() {
    final enabled = _artworkReady &&
        widget.active &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (enabled == _loopEnabled) return;
    _loopEnabled = enabled;
    if (enabled) {
      _playBalls();
    } else {
      _nextWave?.cancel();
      _balls.reset();
    }
  }

  void _onBallStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _nextWave = Timer(const Duration(milliseconds: 800), _playBalls);
    }
  }

  void _playBalls() {
    if (!_loopEnabled) return;
    _nextWave?.cancel();
    _balls.forward(from: 0);
  }

  @override
  void didUpdateWidget(BingoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _syncBallLoop();
  }

  @override
  void dispose() {
    _nextWave?.cancel();
    _balls.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final theme = FlutterFlowTheme.of(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final card = IgnorePointer(
      ignoring: widget.navigationBehind,
      child: ClipRRect(
        borderRadius: widget.fullBleed
            ? BorderRadius.zero
            : BorderRadius.circular(theme.designToken.radius.lg),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            logFirebaseEvent('BINGO_COMP_Card_99wwwxl3_ON_TAP');
            _playBalls();
            BingoScreenConfetti.replay(context);
          },
          child: Stack(fit: StackFit.expand, children: [
            if (!widget.fullBleed) const BingoStoryBackdrop(poster: true),
            BingoBallBackdrop(animation: _balls),
            if (result != null)
              LayoutBuilder(builder: (context, bounds) {
                // Use the extra vertical room in the reader. In a square the
                // lower corner of the illustrated ticket already meets the edge.
                final ticketOffset = (bounds.maxHeight - bounds.maxWidth)
                        .clamp(0.0, bounds.maxWidth * .08) /
                    2;
                return TweenAnimationBuilder<double>(
                  tween: Tween(begin: reducedMotion ? 1.0 : 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 460),
                  curve: Curves.easeOutBack,
                  child: BingoStoryResultTicket(entry: result),
                  builder: (context, progress, ticket) {
                    final remaining = reducedMotion ? 0.0 : 1 - progress;
                    final scale = 1 - .045 * remaining;
                    return Transform(
                      alignment: const Alignment(0, .55),
                      transformHitTests: false,
                      transform: Matrix4.diagonal3Values(scale, scale, 1)
                        ..setTranslationRaw(
                            0, ticketOffset + 10 * remaining, 0),
                      child: ticket,
                    );
                  },
                );
              }),
          ]),
        ),
      ),
    );
    return widget.embedded ? card : _BingoCardBounds(child: card);
  }
}

class _BingoCardBounds extends StatelessWidget {
  const _BingoCardBounds({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400, maxHeight: 400),
            child: AspectRatio(aspectRatio: 1, child: child),
          ),
        ),
      );
}
