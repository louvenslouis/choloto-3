import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// Lift each illustration once without moving its caption or its tap target.
/// The same mounted artwork stays at rest through data and locale changes.
class EclatEntrance extends StatelessWidget {
  const EclatEntrance({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final lift = FlutterFlowTheme.of(context).designToken.spacing.sm;
    final total = 420 + delayMs;
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutBack),
      tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
      child: child,
      builder: (context, t, child) {
        final remaining = reduced ? 0.0 : 1 - t;
        return Transform(
          alignment: Alignment.bottomCenter,
          transformHitTests: false,
          transform: Matrix4.identity()
            ..translateByDouble(0, lift * remaining, 0, 1)
            ..rotateZ(-.10 * remaining)
            ..scaleByDouble(1 - .18 * remaining, 1 - .18 * remaining, 1, 1),
          child: child,
        );
      },
    );
  }
}
