import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

class StoryAvatar extends StatelessWidget {
  const StoryAvatar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: tokens.home.bluePrism),
        border: Border.all(color: tokens.vip.goldLight, width: 1.5),
        shape: BoxShape.circle,
      ),
      child: child,
    );
  }
}

/// Settle each new post or video into place without moving the controls.
class StoryEntrance extends StatelessWidget {
  const StoryEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reduced ? 1 : 0, end: 1),
        curve: Curves.easeOutCubic,
        duration: const Duration(milliseconds: 460),
        child: child,
        builder: (context, value, child) => Transform.translate(
            offset: Offset(0, reduced ? 0 : (1 - value) * 10), child: child),
      ),
    );
  }
}
