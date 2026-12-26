import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// Keep the story's media gestures separate from its fixed action buttons.
/// The mixed reader manages navigation with its own PageView.
class StoryBody extends StatelessWidget {
  const StoryBody({
    super.key,
    required this.child,
    required this.footer,
    this.onPrevious,
    this.onNext,
    this.onClose,
    this.onSwipeUp,
  });

  final Widget child;
  final Widget footer;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onClose;
  final VoidCallback? onSwipeUp;

  static Widget belowHeader(BuildContext context, Widget child) {
    final s = FlutterFlowTheme.of(context).designToken.spacing;
    final headerHeight = math.max(kMinInteractiveDimension,
        MediaQuery.textScalerOf(context).scale(kMinInteractiveDimension));
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(top: headerHeight + s.xl, bottom: s.md),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = FlutterFlowTheme.of(context).designToken.spacing;
    return LayoutBuilder(builder: (context, bounds) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onTapUp: onNext == null && onPrevious == null
                ? null
                : (event) {
                    if (event.localPosition.dx < bounds.maxWidth / 2) {
                      onPrevious?.call();
                    } else {
                      onNext?.call();
                    }
                  },
            onVerticalDragEnd: onClose == null && onSwipeUp == null
                ? null
                : (event) {
                    final velocity = event.primaryVelocity ?? 0;
                    if (velocity < -300) onSwipeUp?.call();
                    if (velocity > 300) onClose?.call();
                  },
            child: child,
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: bounds.maxHeight * .60),
          child: SingleChildScrollView(
            reverse: true,
            padding: EdgeInsets.fromLTRB(s.md, s.md, s.md, s.xs),
            child: footer,
          ),
        ),
      ]);
    });
  }
}
