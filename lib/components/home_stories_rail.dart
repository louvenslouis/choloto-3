import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'community_story_artwork.dart';
import 'home_story_bubble.dart';

class HomeStoriesRail extends StatelessWidget {
  const HomeStoriesRail({
    super.key,
    this.communityEnabled = true,
    required this.stories,
    required this.loading,
    required this.loadFailed,
    required this.onRetry,
    required this.onPublish,
    required this.onCommunity,
  });

  final bool communityEnabled;
  final List<Widget> stories;
  final bool loading;
  final bool loadFailed;
  final VoidCallback onRetry;
  final VoidCallback onPublish;
  final VoidCallback onCommunity;

  bool get hasContent =>
      communityEnabled || stories.isNotEmpty || loading || loadFailed;

  @override
  Widget build(BuildContext context) {
    if (!hasContent) return const SizedBox.shrink();
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);

    final slotWidth = HomeStoryBubble.diameter + tokens.spacing.xs * 2;
    return SizedBox(
      key: const ValueKey('home-stories-rail'),
      width: double.infinity,
      height: slotWidth,
      child: LayoutBuilder(builder: (context, constraints) {
        final otherSlots = stories.length +
            (communityEnabled ? 1 : 0) +
            (loading ? 1 : 0) +
            (loadFailed ? 1 : 0);
        final addWidth = (constraints.maxWidth - slotWidth * otherSlots)
            .clamp(kMinInteractiveDimension, slotWidth);
        final spread = communityEnabled &&
            constraints.maxWidth - slotWidth * otherSlots - addWidth >= 0 &&
            constraints.maxWidth < slotWidth * (otherSlots + 2);
        final children = <Widget>[
          if (communityEnabled)
            Center(
                child: HomeStoryBubble(
              id: 'community-add',
              faceDiameter: addWidth - tokens.spacing.xs * 2,
              semanticLabel: strings.getText('community_add'),
              onTap: onPublish,
              child: Icon(Icons.add_rounded,
                  size: tokens.spacing.xl, color: theme.primary),
            )),
          ...stories,
          if (loading)
            HomeStoryBubble(
              key: const ValueKey('home-stories-loading'),
              id: 'story-loading',
              semanticLabel: strings.getText('ytloading'),
              child: Icon(Icons.hourglass_empty_rounded,
                  color: tokens.home.mutedText, size: tokens.spacing.lg),
            ),
          if (loadFailed)
            HomeStoryBubble(
              key: const ValueKey('home-stories-error'),
              id: 'story-retry',
              semanticLabel: strings.getText('story_retry'),
              onTap: onRetry,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.refresh_rounded,
                      color: tokens.home.mutedText, size: tokens.spacing.lg),
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: tokens.spacing.xs),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(strings.getText('story_retry'),
                          style: theme.labelSmall.copyWith(
                              color: theme.primaryText,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          if (communityEnabled)
            HomeStoryBubble(
              id: 'community-story',
              semanticLabel: strings.getText('community_title'),
              onTap: onCommunity,
              child: HomeStoryCover(
                id: 'community-story',
                label: strings.getText('community_title'),
                illustration: const FractionallySizedBox(
                    widthFactor: 1.15, child: CommunityStoryArtwork()),
              ),
            ),
        ];
        return spread
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: children)
            : ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                children: children);
      }),
    );
  }
}
