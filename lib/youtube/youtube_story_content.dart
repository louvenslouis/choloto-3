import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/stories/story_action.dart';
import '/stories/story_artwork.dart';
import '/stories/story_backdrop.dart';
import '/stories/story_body.dart';

/// Shared by the home story and the video pages of the mixed reader.
class YoutubeStoryContent extends StatefulWidget {
  const YoutubeStoryContent({
    super.key,
    required this.title,
    required this.thumbnail,
    required this.index,
    required this.onWatch,
    this.mixed = false,
    this.onPrevious,
    this.onNext,
    this.onClose,
  });

  final bool mixed;
  final String title;
  final String thumbnail;
  final int index;
  final VoidCallback? onWatch;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onClose;

  @override
  State<YoutubeStoryContent> createState() => _YoutubeStoryContentState();
}

class _YoutubeStoryContentState extends State<YoutubeStoryContent> {
  int _attempt = 0;

  Future<void> _retry() async {
    final url = widget.thumbnail;
    await CachedNetworkImage.evictFromCache(url);
    if (mounted && widget.thumbnail == url) setState(() => _attempt++);
  }

  Duration get _fade => MediaQuery.disableAnimationsOf(context) ||
          MediaQuery.accessibleNavigationOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final body = StoryBody(
      onPrevious: widget.onPrevious,
      onNext: widget.onNext,
      onClose: widget.onClose,
      footer: StoryAction(
        key: const ValueKey('youtube-story-watch-button'),
        label: FFLocalizations.of(context).getText('ytwatch1'),
        icon: const Icon(Icons.open_in_new_rounded, size: 20),
        onPressed: widget.onWatch,
      ),
      child: StoryEntrance(child: LayoutBuilder(builder: _buildPreview)),
    );

    // Only the edge-to-edge layer is blurred. A retry refreshes both uses
    // of the cached thumbnail, without resetting the reader or its timer.
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
          gradient: FlutterFlowTheme.of(context).designToken.home.hero),
    );
    return Stack(fit: StackFit.expand, children: [
      StoryBackdrop(
        artwork: widget.thumbnail.isEmpty
            ? fallback
            : CachedNetworkImage(
                key: ValueKey((widget.thumbnail, _attempt)),
                imageUrl: widget.thumbnail,
                fit: BoxFit.cover,
                fadeInDuration: _fade,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              ),
      ),
      if (widget.mixed)
        Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420), child: body))
      else
        StoryBody.belowHeader(context, body),
    ]);
  }

  Widget _buildPreview(BuildContext context, BoxConstraints bounds) {
    final theme = FlutterFlowTheme.of(context);
    final t = theme.designToken;
    final s = t.spacing;
    final caption = widget.title.trim().isEmpty
        ? FFLocalizations.of(context).getText('ytfallback')
        : widget.title;
    final width = bounds.maxWidth - 2 * s.md;
    final horizontal =
        widget.thumbnail.isNotEmpty && bounds.maxHeight < 260 && width >= 360;
    final style = (horizontal ? theme.titleMedium : theme.titleLarge).copyWith(
        height: 1.2,
        fontWeight: FontWeight.w800,
        color: theme.primaryText,
        shadows: [t.shadow.sm]);
    final heading = Text(caption,
        key: const ValueKey('youtube-story-title'),
        textAlign: TextAlign.center,
        style: style);
    final padding = EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm);
    if (widget.thumbnail.isEmpty) {
      return SingleChildScrollView(padding: padding, child: heading);
    }
    final preview = ClipRRect(
      borderRadius: BorderRadius.circular(t.radius.md),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: _thumbnail(context),
      ),
    );
    if (horizontal) {
      return SingleChildScrollView(
        padding: padding,
        child: Row(children: [
          SizedBox(width: width * .38, child: preview),
          SizedBox(width: s.md),
          Expanded(child: heading),
        ]),
      );
    }
    return SingleChildScrollView(
      hitTestBehavior: HitTestBehavior.translucent,
      padding: padding,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        preview,
        SizedBox(height: s.md),
        heading,
      ]),
    );
  }

  Widget _thumbnail(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final strings = FFLocalizations.of(context);
    return Semantics(
      image: true,
      label: strings.getText('youtube_story_thumbnail'),
      child: KeyedSubtree(
        key: ValueKey(_attempt),
        child: CachedNetworkImage(
          key: ValueKey('youtube-story-viewer-thumbnail-${widget.index}'),
          imageUrl: widget.thumbnail,
          fit: BoxFit.cover,
          fadeInDuration: _fade,
          placeholder: (context, _) => Center(
            child: CircularProgressIndicator(
                key: const ValueKey('youtube-story-thumbnail-loading'),
                color: theme.primary,
                strokeWidth: 3),
          ),
          errorWidget: (context, _, __) => Center(
            child: TextButton.icon(
              key: const ValueKey('youtube-story-thumbnail-retry'),
              onPressed: _retry,
              style: TextButton.styleFrom(
                  foregroundColor: theme.primary,
                  minimumSize: const Size.square(kMinInteractiveDimension)),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(strings.getText('story_retry')),
            ),
          ),
        ),
      ),
    );
  }
}
