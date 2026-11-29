import 'dart:async';

import '/autres/bingo/stackbingo/stackbingo_widget.dart';
import '/backend/schema/structs/index.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'bingo_ball_backdrop.dart';
import 'bingo_model.dart';
import 'bingo_screen_confetti.dart';
export 'bingo_model.dart';

class BingoWidget extends StatefulWidget {
  const BingoWidget({
    super.key,
    this.dataStack,
    this.showStackLayer = true,
    this.active = true,
    this.navigationBehind = false,
    this.embedded = false,
    this.onResultChanged,
  });

  final List<DataStackStruct>? dataStack;
  final bool showStackLayer;
  final bool active;
  final bool navigationBehind;
  final bool embedded;
  final ValueChanged<int>? onResultChanged;

  @override
  State<BingoWidget> createState() => _BingoWidgetState();
}

class _BingoWidgetState extends State<BingoWidget>
    with SingleTickerProviderStateMixin {
  late final BingoModel _model;
  late final _balls = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..addStatusListener(_onBallStatus);
  Timer? _nextWave;
  Future<void>? _loadingArtwork;
  bool _artworkReady = false;
  bool _loopEnabled = false;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => BingoModel());
  }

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
    _model.maybeDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data =
        widget.dataStack ?? context.watch<FFAppState>().bingo.dataStack;
    final theme = FlutterFlowTheme.of(context);
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(theme.designToken.radius.lg),
      child: GestureDetector(
        behavior: widget.navigationBehind
            ? HitTestBehavior.deferToChild
            : HitTestBehavior.opaque,
        onTap: widget.navigationBehind
            ? null
            : () {
                logFirebaseEvent('BINGO_COMP_Card_99wwwxl3_ON_TAP');
                _playBalls();
                BingoScreenConfetti.replay(context);
              },
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
                child: ColoredBox(
                    color: theme.secondaryBackground,
                    child: BingoBallBackdrop(animation: _balls))),
            if (widget.showStackLayer)
              IgnorePointer(
                ignoring: widget.navigationBehind && data.length < 2,
                child: wrapWithModel(
                  model: _model.stackbingoModel,
                  updateCallback: () {},
                  child: StackbingoWidget(
                      dataStack: data,
                      active: widget.active,
                      onResultChanged: widget.onResultChanged),
                ),
              ),
          ],
        ),
      ),
    );
    return widget.embedded ? card : _BingoCardBounds(child: card);
  }
}

/// The dialog places the ticket above its navigation targets so a gesture
/// starting on the ticket turns the lot while one on the balls turns the story.
class BingoStackLayer extends StatelessWidget {
  const BingoStackLayer({super.key, required this.dataStack});
  final List<DataStackStruct> dataStack;

  @override
  Widget build(BuildContext context) => _BingoCardBounds(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
              FlutterFlowTheme.of(context).designToken.radius.lg),
          child: StackbingoWidget(dataStack: dataStack),
        ),
      );
}

/// Backdrop and gesture layers share the same square even on short screens.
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
