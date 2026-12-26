import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '/backend/schema/structs/index.dart';
import '/components/home_story_bubble.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/stories/story_artwork.dart';
import '/stories/story_viewer_shell.dart';
import 'youtube_story_content.dart';

const youtubeStoryAspectRatio = cholotoStoryAspectRatio;
const youtubeStoryMobileBreakpoint = cholotoStoryMobileBreakpoint;
const youtubeStoryDuration = Duration(seconds: 15);
const _youtubeStoryArtwork = 'assets/images/home/video_play_3d_v2.png';

class YoutubeStoryButton extends StatelessWidget {
  const YoutubeStoryButton({
    super.key,
    required this.video,
    required this.onTap,
    this.viewed = false,
    this.storyCount = 1,
  });

  final YoutubeItemStruct video;
  final VoidCallback onTap;
  final bool viewed;
  final int storyCount;

  @override
  Widget build(BuildContext context) {
    final strings = FFLocalizations.of(context);
    return HomeStoryBubble(
      id: 'youtube-story',
      viewed: viewed,
      storyCount: storyCount,
      onTap: onTap,
      semanticLabel: "${strings.getText('youtube_story_open')}: ${video.title}",
      child: HomeStoryCover(
        id: 'youtube-story',
        label: strings.getText('youtube_story_label'),
        illustration: Image.asset(_youtubeStoryArtwork,
            fit: BoxFit.contain, excludeFromSemantics: true),
        thumbnailUrl: video.thumbnail,
      ),
    );
  }
}

class YoutubeStoryViewer extends StatefulWidget {
  const YoutubeStoryViewer({
    super.key,
    required this.videos,
    this.onClose,
    this.onOpenVideo,
    this.storyDuration = youtubeStoryDuration,
  }) : assert(videos.length > 0);

  final List<YoutubeItemStruct> videos;
  final VoidCallback? onClose;
  final Future<void> Function(YoutubeItemStruct video)? onOpenVideo;
  final Duration storyDuration;

  @override
  State<YoutubeStoryViewer> createState() => _YoutubeStoryViewerState();
}

class _YoutubeStoryViewerState extends State<YoutubeStoryViewer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _progressController;
  var _currentIndex = 0;
  var _lifecyclePaused = false;
  var _accessibilityPaused = false;
  final _pointers = <int>{};
  bool _opening = false;
  bool _routeVisible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _progressController = AnimationController(
      vsync: this,
      duration: widget.storyDuration,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_onProgressStatusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _preloadNextThumbnail();
    });
  }

  void _preloadNextThumbnail() {
    final next = _currentIndex + 1;
    if (next >= widget.videos.length) return;
    final url = widget.videos[next].thumbnail;
    if (url.isEmpty) return;
    unawaited(precacheImage(CachedNetworkImageProvider(url), context,
        onError: (_, __) {
      // The viewer can retry the image when this story is opened.
    }));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressController
      ..removeStatusListener(_onProgressStatusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = ModalRoute.isCurrentOf(context) ?? true;
    _accessibilityPaused = MediaQuery.accessibleNavigationOf(context) ||
        MediaQuery.disableAnimationsOf(context);
    _syncProgress();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecyclePaused = state != AppLifecycleState.resumed;
    _syncProgress();
  }

  void _release(PointerEvent event) {
    _pointers.remove(event.pointer);
    _syncProgress();
  }

  void _syncProgress() {
    if (_lifecyclePaused ||
        _accessibilityPaused ||
        !_routeVisible ||
        _opening ||
        _pointers.isNotEmpty) {
      _progressController.stop();
    } else if (!_progressController.isAnimating &&
        !_progressController.isCompleted) {
      _progressController.forward();
    }
  }

  void _onProgressStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _showNextStory();
    }
  }

  void _selectStory(int index) {
    setState(() => _currentIndex = index);
    _progressController.reset();
    _syncProgress();
    _preloadNextThumbnail();
  }

  void _showPreviousStory() => _selectStory(math.max(0, _currentIndex - 1));

  void _showNextStory() {
    if (!mounted) {
      return;
    }
    if (_currentIndex >= widget.videos.length - 1) {
      _close();
      return;
    }
    _selectStory(_currentIndex + 1);
  }

  void _close() {
    _progressController.stop();
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _openVideo(YoutubeItemStruct video) async {
    if (_opening || video.link.isEmpty) return;
    setState(() => _opening = true);
    _syncProgress();
    try {
      if (widget.onOpenVideo != null) {
        await widget.onOpenVideo!(video);
      } else {
        await launchURL(video.link);
      }
    } finally {
      if (mounted) {
        setState(() => _opening = false);
        _syncProgress();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FlutterFlowTheme.of(context).designToken;
    final s = tokens.spacing;
    final strings = FFLocalizations.of(context);
    final video = widget.videos[_currentIndex];
    final publishedAt = DateTime.tryParse(video.pubDate);
    final viewport = MediaQuery.sizeOf(context);
    final landscape = viewport.width > viewport.height && viewport.height < 480;
    return Listener(
      onPointerDown: (event) {
        _pointers.add(event.pointer);
        _progressController.stop();
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: StoryViewerShell(
        frameKey: const ValueKey('youtube-story-viewer'),
        keyPrefix: 'youtube',
        title: strings.getText('youtube_story_label'),
        publishedAt: publishedAt,
        publishedAge:
            publishedAt == null ? null : strings.storyAge(publishedAt),
        headerDetailColor: tokens.home.mutedText,
        avatar: StoryAvatar(
          child: Padding(
            padding: EdgeInsets.all(s.xs),
            child: Image.asset(_youtubeStoryArtwork,
                fit: BoxFit.contain, excludeFromSemantics: true),
          ),
        ),
        aspectRatio: landscape
            ? math.min(viewport.width, youtubeStoryMobileBreakpoint) /
                math.max(1, viewport.height)
            : math.max(
                youtubeStoryAspectRatio, 320 / math.max(1, viewport.height)),
        storyCount: widget.videos.length,
        currentStoryIndex: _currentIndex,
        progressAnimation: _accessibilityPaused
            ? const AlwaysStoppedAnimation(1)
            : _progressController,
        onPreviousStory: _showPreviousStory,
        onNextStory: _showNextStory,
        onClose: _close,
        navigationEnabled: !_opening,
        previousLabel: strings.getText('youtube_story_previous'),
        nextLabel: strings.getText('youtube_story_next'),
        closeLabel: strings.getText('youtube_story_close'),
        child: YoutubeStoryContent(
          key: ValueKey(_currentIndex),
          index: _currentIndex,
          title: video.title,
          thumbnail: video.thumbnail,
          onWatch:
              _opening || video.link.isEmpty ? null : () => _openVideo(video),
          onPrevious: _opening ? null : _showPreviousStory,
          onNext: _opening ? null : _showNextStory,
          onClose: _close,
        ),
      ),
    );
  }
}

Future<T?> showYoutubeStoryDialog<T>({
  required BuildContext context,
  required List<YoutubeItemStruct> videos,
  Duration storyDuration = youtubeStoryDuration,
}) {
  if (videos.isEmpty) {
    return Future<T?>.value();
  }

  return showDialog<T>(
    context: context,
    useSafeArea: false,
    builder: (dialogContext) {
      final theme = FlutterFlowTheme.of(dialogContext);

      return Dialog.fullscreen(
        key: const ValueKey('youtube-story-dialog'),
        backgroundColor: theme.primaryBackground,
        child: YoutubeStoryViewer(
          videos: videos,
          storyDuration: storyDuration,
        ),
      );
    },
  );
}
