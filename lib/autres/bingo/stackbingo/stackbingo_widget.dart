import '/autres/bingo/bingo_result_tile.dart';
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_animations.dart';
import '/flutter_flow/flutter_flow_swipeable_stack.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'stackbingo_model.dart';
export 'stackbingo_model.dart';

class StackbingoWidget extends StatefulWidget {
  const StackbingoWidget({super.key});

  @override
  State<StackbingoWidget> createState() => _StackbingoWidgetState();
}

class _StackbingoWidgetState extends State<StackbingoWidget> {
  late final StackbingoModel _model;
  late final _entrance = AnimationInfo(
    trigger: AnimationTrigger.onPageLoad,
    effectsBuilder: () => [
      MoveEffect(
        curve: Curves.elasticOut,
        delay: 100.ms,
        duration: 800.ms,
        begin: const Offset(0, -15),
        end: Offset.zero,
      ),
    ],
  );

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => StackbingoModel());
  }

  @override
  void dispose() {
    _model.maybeDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return SizedBox(
      width: double.infinity,
      height: 56 + MediaQuery.textScalerOf(context).scale(72),
      child: StreamBuilder<List<BingoRecord>>(
        stream: queryBingoRecord(
          queryBuilder: (query) => query.orderBy('date', descending: true),
          singleRecord: true,
        ),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(
                child: CircularProgressIndicator(color: theme.primary));
          }
          final entries = snapshot.data!.firstOrNull?.dataStack ??
              const <DataStackStruct>[];
          if (entries.isEmpty) return const SizedBox.shrink();
          final stack = FlutterFlowSwipeableStack(
            key: ValueKey(entries.length),
            itemBuilder: (_, index) =>
                BingoResultTile(entry: entries[index], index: index),
            itemCount: entries.length,
            controller: _model.swipeableStackController,
            onSwipeFn: (_) {},
            onLeftSwipe: (_) {},
            onRightSwipe: (_) {},
            onUpSwipe: (_) {},
            onDownSwipe: (_) {},
            loop: true,
            cardDisplayCount: 3,
            cardPadding: EdgeInsets.all(theme.designToken.spacing.sm),
            scale: 1,
            backCardOffset: const Offset(0, 4),
          );
          return MediaQuery.disableAnimationsOf(context)
              ? stack
              : stack.animateOnPageLoad(_entrance);
        },
      ),
    );
  }
}
