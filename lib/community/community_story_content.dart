import 'dart:math' as math;

import 'package:flutter/material.dart';

import '/autres/bingo/bingo/bingo_eclat_painter.dart';
import '/components/community_story_artwork.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/stories/story_artwork.dart';
import 'community_story_service.dart';

/// Short messages sit on the same illustrated ticket as a Bingo result.
/// Keep longer messages and captions upright, scrollable and at reading size.
class CommunityStoryContent extends StatelessWidget {
  const CommunityStoryContent({super.key, required this.post, this.media});

  final CommunityPost post;
  final Widget? media;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final s = theme.designToken.spacing;
    return LayoutBuilder(builder: (context, bounds) {
      final side = math.min(bounds.maxHeight, bounds.maxWidth);
      final ticket = media == null && post.text.characters.length <= 64
          ? _ticket(context, side)
          : null;
      final style = (media != null
              ? theme.titleMedium
              : post.text.characters.length <= 100
                  ? theme.headlineMedium
                  : theme.titleLarge)
          .copyWith(height: 1.30);
      // Reserve the caption's actual height, including accessibility scaling.
      // Long posts can scroll, but a short caption should never clip the rim.
      final textHeight = post.text.isEmpty || ticket != null
          ? 0.0
          : _measure(context, style, bounds.maxWidth - 4 * s.md - 2 * s.xs) +
              2 * s.md;
      final available = bounds.maxHeight - 2 * s.sm - 2 * s.xs - textHeight;
      final artworkHeight =
          math.min(side * .34, available - s.sm - (media == null ? 0 : 124));
      final content = ticket ??
          SingleChildScrollView(
            hitTestBehavior: HitTestBehavior.translucent,
            padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (post.media != CommunityMedia.image &&
                  artworkHeight >= 64) ...[
                IgnorePointer(
                    child: SizedBox(
                        height: math.min(artworkHeight, 148),
                        child: const CommunityStoryArtwork())),
                SizedBox(height: s.sm),
              ],
              CommunityStoryFrame(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (post.media == CommunityMedia.image)
                    ConstrainedBox(
                        constraints: BoxConstraints(
                            maxHeight: math.max(kMinInteractiveDimension,
                                math.max(available, bounds.maxHeight * .48))),
                        child: media)
                  else if (media != null)
                    Padding(padding: EdgeInsets.all(s.md), child: media),
                  if (post.text.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.all(s.md),
                      child: Text(post.text,
                          style: style, textAlign: TextAlign.center),
                    ),
                ]),
              ),
            ]),
          );
      return StoryEntrance(child: content);
    });
  }

  double _measure(BuildContext context, TextStyle style, double width) {
    final measure = TextPainter(
      text: TextSpan(text: post.text, style: style),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
    )..layout(maxWidth: math.max(0, width));
    final height = measure.height;
    measure.dispose();
    return height;
  }

  Widget? _ticket(BuildContext context, double side) {
    final theme = FlutterFlowTheme.of(context);
    final t = theme.designToken;
    final unit = side / 600;
    // The black face of story_ticket.webp, clear of the two notches.
    final ink = Rect.fromLTWH(76 * unit, 313 * unit, 448 * unit, 152 * unit);
    for (final base in [
      theme.displayMedium,
      theme.headlineLarge,
      theme.headlineSmall,
      theme.titleLarge
    ]) {
      final style = base.copyWith(
          fontWeight: FontWeight.w900,
          height: 1.1,
          fontStyle: FontStyle.italic,
          color: t.vip.goldLight);
      final height = _measure(context, style, ink.width);
      if (height > ink.height) continue;
      Widget inscription =
          Text(post.text, style: style, textAlign: TextAlign.center);
      // Apply the foil in local coordinates on the tilted ticket. Leave
      // multicolour glyphs intact when a member includes them in the message.
      if (!post.text.runes.any((r) => r > 0x2000)) {
        inscription = ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: t.bingo.goldFace.createShader,
          child: inscription,
        );
      }
      return IgnorePointer(
        child: SizedBox.square(
          key: const ValueKey('community-story-ticket'),
          dimension: side,
          child: Stack(children: [
            Positioned(
                left: 0,
                right: 0,
                top: side * .025,
                height: side * .40,
                child: const CommunityStoryArtwork()),
            Positioned.fill(
                child: CustomPaint(
              foregroundPainter: BingoTicketGlints(theme),
              child: Image.asset('assets/images/bingo/story_ticket.webp',
                  excludeFromSemantics: true, fit: BoxFit.contain),
            )),
            Positioned.fromRect(
                rect: ink,
                child: Transform.rotate(
                  angle: -7.5 * math.pi / 180,
                  child: Center(child: inscription),
                )),
          ]),
        ),
      );
    }
    return null;
  }
}

class CommunityStoryFrame extends StatelessWidget {
  const CommunityStoryFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final t = theme.designToken;
    final edge = t.spacing.xs;
    return Container(
      padding: EdgeInsets.all(edge),
      decoration: BoxDecoration(
          gradient: t.vip.medallion,
          borderRadius: BorderRadius.circular(t.radius.md + edge),
          boxShadow: [t.shadow.goldEdge(1), t.shadow.lg]),
      child: DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(t.radius.md),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [t.home.surface.colors.last, theme.primaryBackground])),
        child: child,
      ),
    );
  }
}
