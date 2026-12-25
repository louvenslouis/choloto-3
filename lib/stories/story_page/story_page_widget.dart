import '/autres/bingo/bingo/bingo_ball_backdrop.dart';
import '/autres/bingo/bingo/bingo_dialog.dart' show bingoStatusDuration;
import '/autres/bingo/bingo/bingo_shareable_story.dart';
import '/autres/bingo/bingo/bingo_status_pages.dart';
import '/autres/bingo/bingo/bingo_screen_confetti.dart';
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/index.dart';
import '/stories/bule/bule_widget.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart'
    as smooth_page_indicator;

import 'story_page_model.dart';
export 'story_page_model.dart';

class StoryPageWidget extends StatefulWidget {
  const StoryPageWidget({
    super.key,
    required this.id,
  });

  final int? id;

  @override
  State<StoryPageWidget> createState() => _StoryPageWidgetState();
}

class _StoryPageWidgetState extends State<StoryPageWidget> {
  late StoryPageModel _model;
  int? _visibleIndex;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => StoryPageModel());
  }

  @override
  void dispose() {
    _model.maybeDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FFAppState>();
    final stories = state.stories;
    final resultsByBingo = {
      if (state.bingo.doc != null) state.bingo.doc!.path: state.bingo.dataStack,
      for (final record in state.activeBingoStories)
        record.reference.path: record.dataStack,
    };
    // An old local snapshot can have results but no document reference.
    // Associate it only when the feed identifies a single Bingo.
    if (state.bingo.doc == null && resultsByBingo.isEmpty) {
      final paths =
          stories.where((s) => s.hasBingo()).map((s) => s.bingo!.path).toSet();
      if (paths.length == 1) {
        resultsByBingo[paths.single] = state.bingo.dataStack;
      }
    }
    final statuses = bingoStatusPages(stories.map((story) =>
        resultsByBingo[story.bingo?.path] ?? const <DataStackStruct>[]));
    final initialPublication =
        (widget.id ?? 0).clamp(0, max(0, stories.length - 1));
    final initialPage = statuses.isEmpty
        ? 0
        : statuses.indexWhere((page) => page.publication == initialPublication);
    _model.pageViewController ??= PageController(initialPage: initialPage);

    final visibleIndex = min(_visibleIndex ?? initialPage, statuses.length - 1);
    final visibleBingo = visibleIndex < 0
        ? null
        : stories[statuses[visibleIndex].publication].bingo;
    final pages = ColoredBox(
      color: FlutterFlowTheme.of(context).primaryBackground,
      child: Stack(
        children: [
          if (stories.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 40.0),
              child: Column(
                children: [
                  _buildHeader(context, 0, 0),
                  const Expanded(child: _UnavailableStory()),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(0.0, 0.0, 0.0, 40.0),
              child: PageView.builder(
                controller: _model.pageViewController,
                itemCount: statuses.length,
                onPageChanged: (index) => setState(() => _visibleIndex = index),
                itemBuilder: (context, index) {
                  final page = statuses[index];
                  final story = stories[page.publication];
                  return Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      children: [
                        _buildHeader(context, index, statuses.length),
                        const SizedBox(height: 10.0),
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: FlutterFlowTheme.of(context)
                                  .secondaryBackground,
                            ),
                            child: _buildStoryContent(
                              context,
                              story,
                              index,
                              statuses.length,
                              result: page.result,
                              bingoAvailable:
                                  resultsByBingo.containsKey(story.bingo?.path),
                              active: index == visibleIndex,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          if (statuses.length > 1)
            Align(
              alignment: const AlignmentDirectional(0.0, -1.0),
              child: Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: LayoutBuilder(builder: (context, bounds) {
                  final cell = bounds.maxWidth / statuses.length;
                  final spacing = min(8.0, cell / 5);
                  return smooth_page_indicator.SmoothPageIndicator(
                    controller: _model.pageViewController!,
                    count: statuses.length,
                    axisDirection: Axis.horizontal,
                    onDotClicked: _goToPage,
                    effect: smooth_page_indicator.SlideEffect(
                      spacing: spacing,
                      radius: 8.0,
                      dotWidth: min(40.0, cell - spacing),
                      dotHeight: 8.0,
                      dotColor: FlutterFlowTheme.of(context).accent1,
                      activeDotColor: FlutterFlowTheme.of(context).primary,
                      paintStyle: PaintingStyle.fill,
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
    return SizedBox(
      width: double.infinity,
      height: MediaQuery.sizeOf(context).height,
      child: BingoScreenConfetti(
        storyId: visibleBingo != null &&
                resultsByBingo.containsKey(visibleBingo.path)
            ? (visibleBingo, visibleIndex)
            : null,
        child: pages,
      ),
    );
  }

  void _goToPage(int index) {
    final controller = _model.pageViewController!;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(index);
    } else {
      controller.animateToPage(index,
          duration: const Duration(milliseconds: 500), curve: Curves.ease);
    }
  }

  Widget _buildHeader(BuildContext context, int index, int storyCount) {
    final localizations = FFLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Hero(
            tag: 'bule',
            transitionOnUserGestures: true,
            child: Material(
              color: Colors.transparent,
              child: BuleWidget(
                key: Key('story_bubble_${index}_of_$storyCount'),
              ),
            ),
          ),
          Tooltip(
            message: localizations.getVariableText(
              frText: 'Actualiser',
              enText: 'Refresh',
              crText: 'Aktyalize',
            ),
            child: FlutterFlowIconButton(
              borderRadius: 8.0,
              buttonSize: 40.0,
              icon: Icon(
                Icons.refresh,
                color: FlutterFlowTheme.of(context).onDecorative,
                size: 24.0,
              ),
              onPressed: () {
                logFirebaseEvent('STORY_PAGE_COMP_refresh_ICN_ON_TAP');
                logFirebaseEvent('IconButton_update_app_state');
                FFAppState().stories = [];
                safeSetState(() {});
              },
            ),
          ),
          FlutterFlowIconButton(
            key: const ValueKey('story-close-button'),
            borderRadius: 8.0,
            buttonSize: 40.0,
            icon: Icon(
              Icons.close_outlined,
              color: FlutterFlowTheme.of(context).onDecorative,
              size: 24.0,
            ),
            onPressed: () {
              logFirebaseEvent('STORY_close_outlined_ICN_ON_TAP');
              logFirebaseEvent('IconButton_navigate_to');
              context.pushNamed(HomeWidget.routeName);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStoryContent(
    BuildContext context,
    StoriesStruct story,
    int index,
    int storyCount, {
    required DataStackStruct? result,
    required bool bingoAvailable,
    required bool active,
  }) {
    if (story.hasBingo()) {
      if (!bingoAvailable) return const _UnavailableStory();
      return LayoutBuilder(
          builder: (context, bounds) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) {
                  final next = index +
                      (tap.localPosition.dx < bounds.maxWidth / 2 ? -1 : 1);
                  if (next < 0 || next >= storyCount) return;
                  _goToPage(next);
                },
                child: _MixedBingoStory(
                  storyId: active ? (story.bingo, index) : null,
                  shareKey: Key('story_bingo_${index}_of_$storyCount'),
                  result: result,
                ),
              ));
    }
    if (story.hasYoutubeLinks()) {
      return StreamBuilder<YoutubeLinksRecord>(
        stream: YoutubeLinksRecord.getDocument(story.youtubeLinks!),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _UnavailableStory();
          }
          if (!snapshot.hasData) {
            return Center(
              child: SizedBox(
                width: 50.0,
                height: 50.0,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    FlutterFlowTheme.of(context).primary,
                  ),
                ),
              ),
            );
          }
          return _YouTubeStoryCard(record: snapshot.data!);
        },
      );
    }

    final text = story.postText.trim();
    if (text.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: AutoSizeText(
            text,
            textAlign: TextAlign.center,
            maxLines: 12,
            minFontSize: 18.0,
            overflow: TextOverflow.ellipsis,
            style: FlutterFlowTheme.of(context).bodyMedium.override(
                  font: GoogleFonts.inter(fontWeight: FontWeight.w500),
                  color: FlutterFlowTheme.of(context).primaryText,
                  letterSpacing: 0.0,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      );
    }

    return const _UnavailableStory();
  }
}

/// The mixed reader has no automatic progress bar. Only the current Bingo
/// page needs a clock, and its loop must never advance the page itself.
class _MixedBingoStory extends StatefulWidget {
  const _MixedBingoStory(
      {required this.storyId, required this.shareKey, required this.result});
  final Object? storyId;
  final Key shareKey;
  final DataStackStruct? result;

  @override
  State<_MixedBingoStory> createState() => _MixedBingoStoryState();
}

class _MixedBingoStoryState extends State<_MixedBingoStory>
    with SingleTickerProviderStateMixin {
  late final _clock =
      AnimationController(vsync: this, duration: bingoStatusDuration);
  bool _sharing = false;

  void _syncLight() {
    final enabled = widget.storyId != null &&
        !_sharing &&
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    if (enabled == _clock.isAnimating) return;
    if (enabled) {
      _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLight();
  }

  @override
  void didUpdateWidget(_MixedBingoStory old) {
    super.didUpdateWidget(old);
    if (widget.storyId != old.storyId) {
      _sharing = false;
      _syncLight();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        BingoStoryBackdrop(progress: widget.storyId == null ? null : _clock),
        BingoShareableStory(
          fullBleed: true,
          key: widget.shareKey,
          result: widget.result,
          navigationBehind: true,
          active: widget.storyId != null,
          onSharingChanged: (sharing) {
            _sharing = sharing;
            _syncLight();
          },
        ),
      ]);
}

class _YouTubeStoryCard extends StatelessWidget {
  const _YouTubeStoryCard({required this.record});

  final YoutubeLinksRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final localizations = FFLocalizations.of(context);
    final videoId = _youtubeVideoId(record);
    final videoUrl = record.link.trim().isNotEmpty
        ? record.link.trim()
        : videoId.isNotEmpty
            ? 'https://www.youtube.com/watch?v=$videoId'
            : '';

    if (videoUrl.isEmpty) {
      return const _UnavailableStory();
    }

    final title = localizations.getVariableText(
      frText: 'Regarder cette vidéo',
      enText: 'Watch this video',
      crText: 'Gade videyo sa a',
    );
    final description = localizations.getVariableText(
      frText: 'Ouvrez cette vidéo sur YouTube pour la regarder.',
      enText: 'Open this video on YouTube to watch it.',
      crText: 'Louvri videyo sa a sou YouTube pou gade li.',
    );
    final buttonLabel = localizations.getVariableText(
      frText: 'Regarder sur YouTube',
      enText: 'Watch on YouTube',
      crText: 'Gade sou YouTube',
    );
    final thumbnailLabel = localizations.getVariableText(
      frText: 'Miniature de la vidéo YouTube',
      enText: 'YouTube video thumbnail',
      crText: 'Ti imaj videyo YouTube la',
    );

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420.0),
          child: Material(
            color: theme.secondaryBackground,
            elevation: 4.0,
            borderRadius: BorderRadius.circular(18.0),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  image: true,
                  label: thumbnailLabel,
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: videoId.isEmpty
                        ? _YouTubeThumbnailFallback(theme: theme)
                        : Image.network(
                            'https://img.youtube.com/vi/$videoId/maxresdefault.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _YouTubeThumbnailFallback(theme: theme),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.titleLarge.override(
                          fontFamily: 'Google sans flex',
                          color: theme.primaryText,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.0,
                        ),
                      ),
                      if (record.caption.trim().isNotEmpty) ...[
                        const SizedBox(height: 8.0),
                        Text(
                          record.caption.trim(),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodyMedium.override(
                            color: theme.primaryText,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.0,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8.0),
                      Text(
                        description,
                        style: theme.bodyMedium.override(
                          color: theme.secondaryText,
                          letterSpacing: 0.0,
                        ),
                      ),
                      const SizedBox(height: 20.0),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => launchURL(videoUrl),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(buttonLabel),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _YouTubeThumbnailFallback extends StatelessWidget {
  const _YouTubeThumbnailFallback({required this.theme});

  final FlutterFlowTheme theme;

  @override
  Widget build(BuildContext context) => Container(
        color: theme.alternate,
        alignment: Alignment.center,
        child: Icon(
          Icons.play_circle_fill_rounded,
          color: theme.primary,
          size: 72.0,
        ),
      );
}

class _UnavailableStory extends StatelessWidget {
  const _UnavailableStory();

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final localizations = FFLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.hide_image_outlined,
              color: theme.secondaryText,
              size: 48.0,
            ),
            const SizedBox(height: 12.0),
            Text(
              localizations.getVariableText(
                frText: 'Contenu indisponible',
                enText: 'Content unavailable',
                crText: 'Kontni an pa disponib',
              ),
              textAlign: TextAlign.center,
              style: theme.titleMedium.override(
                fontFamily: 'Google sans flex',
                color: theme.primaryText,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.0,
              ),
            ),
            const SizedBox(height: 6.0),
            Text(
              localizations.getVariableText(
                frText: 'Cette actualité n’est plus disponible.',
                enText: 'This story is no longer available.',
                crText: 'Aktyalite sa a pa disponib ankò.',
              ),
              textAlign: TextAlign.center,
              style: theme.bodyMedium.override(
                color: theme.secondaryText,
                letterSpacing: 0.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _youtubeVideoId(YoutubeLinksRecord record) {
  final storedId = record.id.trim();
  if (storedId.isNotEmpty) {
    return storedId;
  }

  final uri = Uri.tryParse(record.link.trim());
  if (uri == null) {
    return '';
  }
  final queryId = uri.queryParameters['v']?.trim() ?? '';
  if (queryId.isNotEmpty) {
    return queryId;
  }
  if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
    return uri.pathSegments.first.trim();
  }
  return '';
}
