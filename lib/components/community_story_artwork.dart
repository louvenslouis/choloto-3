import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';

/// The public feed uses the same artwork for every author.
class CommunityStoryArtwork extends StatelessWidget {
  const CommunityStoryArtwork({super.key});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/home/community_bubbles.png',
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => Icon(Icons.groups_rounded,
            color: FlutterFlowTheme.of(context).designToken.vip.goldLight),
      );
}
