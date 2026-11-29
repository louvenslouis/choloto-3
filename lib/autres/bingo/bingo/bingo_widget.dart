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
  });

  final List<DataStackStruct>? dataStack;
  final bool showStackLayer;
  final bool active;

  @override
  State<BingoWidget> createState() => _BingoWidgetState();
}

class _BingoWidgetState extends State<BingoWidget>
    with SingleTickerProviderStateMixin {
  late final BingoModel _model;
  late final _balls = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  Future<void>? _loadingArtwork;
  bool _artworkReady = false;

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => BingoModel());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadingArtwork ??= _prepareArtwork();
    if (MediaQuery.disableAnimationsOf(context)) _balls.value = 1;
  }

  Future<void> _prepareArtwork() async {
    await BingoBallBackdrop.preload(context);
    if (!mounted) return;
    _artworkReady = true;
    _playBalls();
  }

  void _playBalls() {
    if (_artworkReady &&
        widget.active &&
        !MediaQuery.disableAnimationsOf(context)) {
      _balls.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(BingoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      _playBalls();
    } else {
      _balls.value = 1;
    }
  }

  @override
  void dispose() {
    _balls.dispose();
    _model.maybeDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data =
        widget.dataStack ?? context.watch<FFAppState>().bingo.dataStack;
    final theme = FlutterFlowTheme.of(context);
    return _BingoCardBounds(
      child: Material(
        color: theme.secondaryBackground,
        borderRadius: BorderRadius.circular(theme.designToken.radius.lg),
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          onTap: () {
            logFirebaseEvent('BINGO_COMP_Card_99wwwxl3_ON_TAP');
            _playBalls();
            BingoScreenConfetti.replay(context);
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              BingoBallBackdrop(animation: _balls),
              if (widget.showStackLayer)
                wrapWithModel(
                  model: _model.stackbingoModel,
                  updateCallback: () {},
                  child: StackbingoWidget(dataStack: data),
                ),
            ],
          ),
        ),
      ),
    );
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
