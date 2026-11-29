import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '/flutter_flow/flutter_flow_theme.dart';

/// One continuous, non-interactive blur behind the story and its controls.
class StoryBackdrop extends StatelessWidget {
  const StoryBackdrop({super.key, required this.artwork});

  final Widget artwork;

  @override
  Widget build(BuildContext context) {
    final background = FlutterFlowTheme.of(context).primaryBackground;
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRect(
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  background.withValues(alpha: .82),
                  background.withValues(alpha: .50)
                ],
              ),
            ),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                  sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
              child: artwork,
            ),
          ),
        ),
      ),
    );
  }
}
