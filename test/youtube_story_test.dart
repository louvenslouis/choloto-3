import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:choloto/app_state.dart';
import 'package:choloto/backend/schema/structs/stories_struct.dart';
import 'package:choloto/backend/schema/structs/youtube_item_struct.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/stories/story_action.dart';
import 'package:choloto/stories/story_artwork.dart';
import 'package:choloto/stories/story_backdrop.dart';
import 'package:choloto/stories/story_page/story_page_widget.dart';
import 'package:choloto/stories/story_viewer_shell.dart';
import 'package:choloto/youtube/youtube_feed_service.dart';
import 'package:choloto/youtube/youtube_story.dart';
import 'package:choloto/youtube/youtube_story_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/memory_firestore.dart';

// Test doubles for the mixed reader's existing Firestore stream.
// ignore: subtype_of_sealed_class
class _VideoReference extends MemoryReference {
  _VideoReference() : super('youtubeLinks/one');

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      Stream.value(_VideoSnapshot(this));
}

// ignore: subtype_of_sealed_class
class _VideoSnapshot extends MemorySnapshot<Map<String, dynamic>> {
  _VideoSnapshot(this.reference)
      : super(reference.id, {
          'link': 'https://youtu.be/one',
          'caption': 'Tiraj New York',
        });

  @override
  final _VideoReference reference;
}

YoutubeItemStruct _video({
  required String title,
  required DateTime publishedAt,
}) {
  final id = title.toLowerCase().replaceAll(' ', '-');
  return YoutubeItemStruct(
    title: title,
    link: 'https://www.youtube.com/watch?v=$id',
    thumbnail: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    pubDate: publishedAt.toIso8601String(),
  );
}

class _MemoryYoutubeStoryCache implements YoutubeStoryCacheStore {
  _MemoryYoutubeStoryCache([List<YoutubeItemStruct>? videos])
      : videos = videos ?? [];

  List<YoutubeItemStruct> videos;

  @override
  Future<List<YoutubeItemStruct>> read() async => videos;

  @override
  Future<void> write(List<YoutubeItemStruct> videos) async {
    this.videos = List.of(videos);
  }
}

Widget _app({
  required Locale locale,
  required ThemeMode themeMode,
  required Widget child,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
    localizationsDelegates: const [
      FFLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      FallbackMaterialLocalizationDelegate(),
      FallbackCupertinoLocalizationDelegate(),
    ],
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    themeMode: themeMode,
    home: Scaffold(body: child),
  );
}

void main() {
  final logo =
      find.image(const AssetImage('assets/images/home/video_play_3d_v2.png'));

  void expectNoBodyLogo() {
    expect(
        find.descendant(of: find.byType(YoutubeStoryContent), matching: logo),
        findsNothing);
  }

  test('YouTube stories contain only publications from the last 24 hours', () {
    final now = DateTime.utc(2026, 8, 23, 18);
    final mostRecent = _video(
      title: 'Most recent',
      publishedAt: now.subtract(const Duration(minutes: 5)),
    );
    final lessRecent = _video(
      title: 'Less recent',
      publishedAt: now.subtract(const Duration(hours: 12)),
    );
    final boundary = _video(
      title: 'Boundary',
      publishedAt: now.subtract(youtubeStoryWindow),
    );
    final tooOld = _video(
      title: 'Too old',
      publishedAt: now.subtract(
        youtubeStoryWindow + const Duration(milliseconds: 1),
      ),
    );
    final future = _video(
      title: 'Future',
      publishedAt: now.add(const Duration(seconds: 1)),
    );
    final invalid = YoutubeItemStruct(
      title: 'Invalid',
      link: 'https://www.youtube.com/watch?v=invalid',
      thumbnail: 'https://i.ytimg.com/vi/invalid/hqdefault.jpg',
      pubDate: 'not-a-date',
    );

    final result = youtubeVideosPublishedWithin(
      [lessRecent, future, tooOld, boundary, invalid, mostRecent],
      now: now,
    );

    expect(
      result.map((video) => video.title),
      ['Most recent', 'Less recent', 'Boundary'],
    );
  });

  test('a stale public feed falls back to current Firestore stories', () async {
    final now = DateTime.utc(2026, 9, 10, 12);
    final stale = _video(
      title: 'Stale public video',
      publishedAt: now.subtract(const Duration(days: 2)),
    );
    final current = _video(
      title: 'Current fallback video',
      publishedAt: now.subtract(const Duration(minutes: 10)),
    );
    final cache = _MemoryYoutubeStoryCache();
    var firestoreLoads = 0;

    final result = await loadYoutubeStoryVideos(
      fallbackTitle: 'Video',
      now: now,
      publicSource: () async => [stale],
      firestoreSource: () async {
        firestoreLoads += 1;
        return [current];
      },
      cache: cache,
    );

    expect(result.map((video) => video.title), ['Current fallback video']);
    expect(firestoreLoads, 1);
    expect(cache.videos.map((video) => video.title), [
      'Current fallback video',
    ]);
  });

  test('home receives the active cached cover while the feed is pending',
      () async {
    final now = DateTime.utc(2026, 9, 10, 12);
    final fresh = _video(title: 'Fresh', publishedAt: now);
    final cached = _video(
        title: 'Cached', publishedAt: now.subtract(const Duration(hours: 1)));
    final expired = _video(
        title: 'Expired', publishedAt: now.subtract(const Duration(days: 2)));
    final cache = _MemoryYoutubeStoryCache([expired, cached]);
    final cover = Completer<List<YoutubeItemStruct>>();
    final network = Completer<List<YoutubeItemStruct>>();
    final refresh = loadYoutubeStoryVideos(
      fallbackTitle: 'Video',
      now: now,
      cache: cache,
      onCachedVideos: cover.complete,
      publicSource: () => network.future,
    );
    expect(await cover.future, [cached]);
    network.complete([fresh]);
    expect(await refresh, [fresh]);
    expect(cache.videos, [fresh]);
  });

  test('a recent cache keeps stories visible during a transient outage',
      () async {
    final now = DateTime.utc(2026, 9, 10, 12);
    final cached = _video(
      title: 'Cached current video',
      publishedAt: now.subtract(const Duration(hours: 2)),
    );

    final result = await loadYoutubeStoryVideos(
      fallbackTitle: 'Video',
      now: now,
      publicSource: () async => throw StateError('offline'),
      firestoreSource: () async => throw StateError('offline'),
      cache: _MemoryYoutubeStoryCache([cached]),
    );

    expect(result.map((video) => video.title), ['Cached current video']);
  });

  test('an expired cache is never presented as an active story', () async {
    final now = DateTime.utc(2026, 9, 10, 12);
    final expired = _video(
      title: 'Expired cached video',
      publishedAt: now.subtract(const Duration(days: 2)),
    );

    await expectLater(
      loadYoutubeStoryVideos(
        fallbackTitle: 'Video',
        now: now,
        publicSource: () async => throw StateError('offline'),
        firestoreSource: () async => const [],
        cache: _MemoryYoutubeStoryCache([expired]),
      ),
      throwsA(isA<YoutubeFeedLoadException>()),
    );
  });

  test('YouTube story copy is available in every supported language', () {
    const keys = [
      'youtube_story_label',
      'youtube_story_open',
      'youtube_story_previous',
      'youtube_story_next',
      'youtube_story_close',
      'youtube_story_thumbnail',
      'ytwatch1',
    ];

    for (final language in FFLocalizations.languages()) {
      final localizations = FFLocalizations(Locale(language));
      for (final key in keys) {
        expect(localizations.getText(key).trim(), isNotEmpty);
        expect(localizations.getText(key), isNot(key));
      }
    }
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    for (final themeMode in const [ThemeMode.dark, ThemeMode.light]) {
      testWidgets(
        'YouTube story bubble renders ${locale.languageCode} on mobile in ${themeMode.name} mode',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final video = _video(
            title: 'Nouvelle vidéo CHOLOTO',
            publishedAt: DateTime.now().subtract(const Duration(hours: 1)),
          );

          await tester.pumpWidget(
            _app(
              locale: locale,
              themeMode: themeMode,
              child: Align(
                alignment: Alignment.topLeft,
                child: YoutubeStoryButton(video: video, onTap: () {}),
              ),
            ),
          );
          await tester.pump();

          expect(
            find.byKey(const ValueKey('youtube-story-button')),
            findsOneWidget,
          );
          expect(
            find.text(
              FFLocalizations(locale).getText('youtube_story_label'),
            ),
            findsOneWidget,
          );
          final thumbnail = tester.widget<CachedNetworkImage>(
            find.byKey(const ValueKey('youtube-story-thumbnail')),
          );
          expect(thumbnail.imageUrl, video.thumbnail);
          expect(
            tester.getSize(find.byKey(const ValueKey('youtube-story-circle'))),
            const Size.square(72.0),
          );
          final circle = tester
              .getRect(find.byKey(const ValueKey('youtube-story-circle')));
          final caption = tester
              .getRect(find.byKey(const ValueKey('youtube-story-caption')));
          expect(circle.bottom - caption.bottom, greaterThanOrEqualTo(8));
          expect(caption.left - circle.left, greaterThanOrEqualTo(8));
          expect(circle.right - caption.right, greaterThanOrEqualTo(8));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('YouTube bubble keeps its size and exposes the story count',
      (tester) async {
    final video = _video(
      title: 'Trois nouvelles vidéos',
      publishedAt: DateTime.now(),
    );
    await tester.pumpWidget(
      _app(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: Align(
          alignment: Alignment.topLeft,
          child: YoutubeStoryButton(
            video: video,
            viewed: true,
            storyCount: 3,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.getSize(find.byKey(const ValueKey('youtube-story-circle'))),
      const Size.square(72.0),
    );
    expect(find.byKey(const ValueKey('youtube-story-count')), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('youtube-story-label')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the mixed reader reuses the video preview without autoplay',
      (tester) async {
    FFAppState.reset();
    addTearDown(FFAppState.reset);
    final state = FFAppState()
      ..stories = [StoriesStruct(youtubeLinks: _VideoReference())];
    await tester.pumpWidget(_app(
      locale: const Locale('cr'),
      themeMode: ThemeMode.dark,
      child: ChangeNotifierProvider.value(
        value: state,
        child: const StoryPageWidget(id: 0),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 16));
    expect(find.byType(StoryBackdrop), findsOneWidget);
    expect(find.byType(StoryViewerShell), findsNothing);
    expectNoBodyLogo();
    expect(
        find.descendant(
            of: find.byType(YoutubeStoryContent),
            matching: find.text('Tiraj New York')),
        findsOneWidget);
    expect(find.text('Gade sou YouTube').hitTestable(), findsOneWidget);
    expect(
        tester
            .widget<CachedNetworkImage>(
                find.byKey(const ValueKey('youtube-story-viewer-thumbnail-0')))
            .imageUrl,
        'https://img.youtube.com/vi/one/maxresdefault.jpg');
    expect(tester.takeException(), isNull);
  });

  testWidgets('touch and opening a video pause the story countdown',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final launched = Completer<void>();
    var opens = 0;
    var closes = 0;
    await tester.pumpWidget(_app(
      locale: const Locale('fr'),
      themeMode: ThemeMode.dark,
      child: YoutubeStoryViewer(
        videos: [
          YoutubeItemStruct(title: 'A', link: 'https://youtu.be/a'),
          YoutubeItemStruct(title: 'B', link: 'https://youtu.be/b'),
        ],
        onOpenVideo: (_) {
          opens++;
          return launched.future;
        },
        onClose: () => closes++,
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    final shell =
        tester.widget<StoryViewerShell>(find.byType(StoryViewerShell));
    final clock = shell.progressAnimation;
    expect(
        find.descendant(
            of: find.byType(StoryBackdrop),
            matching: find.byType(ImageFiltered)),
        findsOneWidget);
    expect(find.descendant(of: find.byType(StoryAvatar), matching: logo),
        findsOneWidget);
    expectNoBodyLogo();
    final preview = find.byKey(const ValueKey('youtube-story-title'));
    final before = clock.value;
    expect(before, greaterThan(0));
    final touch = await tester.startGesture(tester.getCenter(preview));
    await tester.pump(const Duration(milliseconds: 150));
    expect(clock.value, before);
    await tester.pump(const Duration(seconds: 16));
    expect(clock.value, before);
    await touch.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(clock.value, greaterThan(before));
    final watch = find.byKey(const ValueKey('youtube-story-watch-button'));
    await tester.tap(watch);
    await tester.pump();
    final paused = clock.value;
    await tester.tap(watch);
    await tester.pump(const Duration(seconds: 16));
    expect(opens, 1);
    expect(clock.value, paused);
    launched.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('B'), findsOneWidget);
    await tester.fling(
        find.byType(YoutubeStoryContent), const Offset(0, 210), 900);
    await tester.pump();
    expect(closes, 1);
    expect(tester.takeException(), isNull);
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    testWidgets('manual video navigation and long titles in $locale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final longTitle = List.filled(14, 'CHOLOTO 509').join(' ');
      final strings = FFLocalizations(locale);
      var closes = 0;
      await tester.pumpWidget(_app(
        locale: locale,
        themeMode: ThemeMode.light,
        child: Builder(
            builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.5),
                    disableAnimations: locale.languageCode != 'cr',
                    accessibleNavigation: locale.languageCode == 'cr',
                  ),
                  child: YoutubeStoryViewer(
                    videos: [
                      YoutubeItemStruct(),
                      YoutubeItemStruct(title: longTitle)
                    ],
                    onClose: () => closes++,
                  ),
                )),
      ));
      await tester.pump(const Duration(seconds: 16));
      expect(find.text(strings.getText('ytfallback')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.pump(const Duration(seconds: 16));
      expect(closes, 0);
      final title = find.text(longTitle);
      expect(tester.widget<Text>(title).maxLines, isNull);
      final watch = find.byKey(const ValueKey('youtube-story-watch-button'));
      final button = tester.getRect(watch);
      expect(tester.widget<StoryAction>(watch).onPressed, isNull);
      expect(
          find.text(strings.getText('ytwatch1')).hitTestable(), findsOneWidget);
      final top = tester.getTopLeft(title).dy;
      await tester.dragFrom(const Offset(160, 278), const Offset(0, -160));
      await tester.pump();
      expect(tester.getTopLeft(title).dy, lessThan(top));
      expect(tester.getRect(watch), button);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a short landscape view keeps title, image and action visible',
      (tester) async {
    tester.view.physicalSize = const Size(740, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(
      locale: const Locale('en'),
      themeMode: ThemeMode.dark,
      child: YoutubeStoryViewer(videos: [
        _video(title: 'Florida', publishedAt: DateTime.now()),
      ]),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    final preview = tester.getRect(
        find.byKey(const ValueKey('youtube-story-viewer-thumbnail-0')));
    final title = tester.getRect(find.text('Florida'));
    final watch = tester.getRect(find.byType(StoryAction));
    expect(preview.right, lessThan(title.left));
    expect(preview.width / preview.height, closeTo(16 / 9, .001));
    expect(title.bottom, lessThan(watch.top));
    expect(watch.bottom, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('YouTube story viewer navigates recent videos on mobile',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var closed = false;
    final now = DateTime.now();
    final videos = [
      _video(
        title: 'Première vidéo',
        publishedAt: now.subtract(const Duration(minutes: 10)),
      ),
      _video(
        title:
            'Deuxième vidéo avec un titre assez long pour vérifier la mise en page',
        publishedAt: now.subtract(const Duration(hours: 2)),
      ),
    ];

    await tester.pumpWidget(
      _app(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: YoutubeStoryViewer(
          videos: videos,
          onClose: () => closed = true,
          storyDuration: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Première vidéo'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('youtube-story-progress')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('youtube-story-published-age')),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('youtube-story-viewer'))),
      const Size(320.0, 568.0),
    );
    expect(tester.takeException(), isNull);

    void expectPreview(int index) {
      expectNoBodyLogo();
      final backdrop = find.byType(StoryBackdrop);
      final blur =
          find.descendant(of: backdrop, matching: find.byType(ImageFiltered));
      final backgroundImage =
          find.descendant(of: blur, matching: find.byType(CachedNetworkImage));
      final foregroundImage =
          find.byKey(ValueKey('youtube-story-viewer-thumbnail-$index'));
      expect(tester.getRect(backdrop),
          tester.getRect(find.byKey(const ValueKey('youtube-story-viewer'))));
      expect(tester.widget<CachedNetworkImage>(backgroundImage).imageUrl,
          videos[index].thumbnail);
      expect(tester.widget<CachedNetworkImage>(foregroundImage).imageUrl,
          videos[index].thumbnail);
      expect(find.ancestor(of: foregroundImage, matching: blur), findsNothing);
      // The entire width between the two page margins belongs to the image.
      expect(tester.getSize(foregroundImage), const Size(288, 162));
    }

    expectPreview(0);
    final firstThumbnailRect = tester.getRect(
      find.byKey(const ValueKey('youtube-story-viewer-thumbnail-0')),
    );
    await tester.tapAt(Offset(
      firstThumbnailRect.left + (firstThumbnailRect.width * 0.75),
      firstThumbnailRect.center.dy,
    ));
    await tester.pump();

    expect(find.text('Première vidéo'), findsNothing);
    expect(find.text(videos.last.title), findsOneWidget);
    expectPreview(1);
    expect(
      find.byKey(const ValueKey('youtube-story-viewer-thumbnail-1')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    final secondThumbnailRect = tester.getRect(
      find.byKey(const ValueKey('youtube-story-viewer-thumbnail-1')),
    );
    await tester.tapAt(Offset(
      secondThumbnailRect.left + (secondThumbnailRect.width * 0.25),
      secondThumbnailRect.center.dy,
    ));
    await tester.pump();

    expect(find.text('Première vidéo'), findsOneWidget);
    expect(find.text(videos.last.title), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('youtube-story-close-button')));
    await tester.pump();

    expect(closed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only the yellow button opens the current YouTube video',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final video = _video(
      title: 'Vidéo cliquable',
      publishedAt: DateTime.now().subtract(const Duration(minutes: 15)),
    );
    final openedVideos = <YoutubeItemStruct>[];

    await tester.pumpWidget(
      _app(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: YoutubeStoryViewer(
          videos: [video],
          onClose: () {},
          onOpenVideo: (selectedVideo) async {
            openedVideos.add(selectedVideo);
          },
          storyDuration: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pump();

    await tester.tapAt(
      tester.getCenter(
        find.byKey(const ValueKey('youtube-story-viewer-thumbnail-0')),
      ),
    );
    await tester.pump();
    expect(openedVideos, isEmpty);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('youtube-story-watch-button')),
    );
    await tester.pump();
    expect(openedVideos, [video]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('YouTube viewer supports swipe and keyboard navigation',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var closed = false;
    final now = DateTime.now();
    final videos = [
      _video(
        title: 'Navigation une',
        publishedAt: now.subtract(const Duration(minutes: 5)),
      ),
      _video(
        title: 'Navigation deux',
        publishedAt: now.subtract(const Duration(minutes: 10)),
      ),
    ];

    await tester.pumpWidget(
      _app(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: YoutubeStoryViewer(
          videos: videos,
          storyDuration: const Duration(hours: 1),
          onClose: () => closed = true,
        ),
      ),
    );
    await tester.pump();

    await tester.fling(
      find.byKey(const ValueKey('youtube-story-viewer')),
      const Offset(-240.0, 0.0),
      1000.0,
    );
    await tester.pump();
    expect(find.text('Navigation deux'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('Navigation une'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Navigation deux'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(closed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('holding a Story pauses it until the pointer is released',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var pauseCount = 0;
    var resumeCount = 0;

    await tester.pumpWidget(
      _app(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: StoryViewerShell(
          frameKey: const ValueKey('hold-story-frame'),
          keyPrefix: 'hold',
          title: 'CHOLOTO',
          avatar: const SizedBox.shrink(),
          storyCount: 1,
          currentStoryIndex: 0,
          progressAnimation: const AlwaysStoppedAnimation<double>(0.5),
          onPreviousStory: () {},
          onNextStory: () {},
          onClose: () {},
          onPause: () => pauseCount += 1,
          onResume: () => resumeCount += 1,
          previousLabel: 'Précédent',
          nextLabel: 'Suivant',
          closeLabel: 'Fermer',
          child: const ColoredBox(color: Colors.transparent),
        ),
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('hold-story-frame'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(pauseCount, 1);
    expect(resumeCount, 0);

    await gesture.up();
    await tester.pump();
    expect(resumeCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('YouTube story viewer keeps a portrait frame on the Web',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _app(
        locale: const Locale('cr'),
        themeMode: ThemeMode.light,
        child: YoutubeStoryViewer(
          videos: [
            _video(
              title: 'Videyo CHOLOTO',
              publishedAt: DateTime.now().subtract(const Duration(hours: 3)),
            ),
          ],
          onClose: () {},
          storyDuration: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pump();

    final viewerSize =
        tester.getSize(find.byKey(const ValueKey('youtube-story-viewer')));
    expect(viewerSize.height, 800.0);
    expect(
      viewerSize.width / viewerSize.height,
      closeTo(youtubeStoryAspectRatio, 0.001),
    );
    expect(find.text('Videyo CHOLOTO'), findsOneWidget);
    expect(
      find.text(FFLocalizations(const Locale('cr')).getText('ytwatch1')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
