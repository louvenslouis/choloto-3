import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/stories/story_artwork.dart';
import 'community_story_service.dart';

class CommunityStoryContent extends StatelessWidget {
  const CommunityStoryContent({super.key, required this.post, this.media});

  final CommunityPost post;
  final Widget? media;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final s = tokens.spacing;
    final padding = EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm);
    if (media == null) {
      final length = post.text.characters.length;
      final style = length <= 64
          ? theme.headlineLarge
          : length <= 100
              ? theme.headlineMedium
              : theme.titleLarge;
      return StoryEntrance(
        child: SingleChildScrollView(
          hitTestBehavior: HitTestBehavior.translucent,
          padding: padding,
          child: Text(post.text,
              textAlign: TextAlign.center, style: style.copyWith(height: 1.3)),
        ),
      );
    }

    final style =
        theme.titleMedium.copyWith(height: 1.3, shadows: [tokens.shadow.sm]);
    return LayoutBuilder(builder: (context, bounds) {
      final isPhoto = post.media == CommunityMedia.image;
      final height = bounds.maxHeight - padding.vertical;
      var photoHeight = height;
      if (isPhoto && post.text.isNotEmpty) {
        // Leave room for short captions. Long ones scroll with the photo.
        final caption = TextPainter(
          text: TextSpan(text: post.text, style: style),
          textScaler: MediaQuery.textScalerOf(context),
          textDirection: Directionality.of(context),
        )..layout(maxWidth: math.max(0, bounds.maxWidth - padding.horizontal));
        photoHeight = math.max(height * .48, height - caption.height - s.md);
        caption.dispose();
      }
      return StoryEntrance(
        child: SingleChildScrollView(
          hitTestBehavior: HitTestBehavior.translucent,
          padding: padding,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (isPhoto)
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: math.max(kMinInteractiveDimension, photoHeight)),
                child: media,
              )
            else
              media!,
            if (post.text.isNotEmpty) ...[
              SizedBox(height: s.md),
              Text(post.text, style: style, textAlign: TextAlign.center),
            ],
          ]),
        ),
      );
    });
  }
}
