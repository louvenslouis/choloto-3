import 'package:choloto/autres/bingo/bingo/bingo_story_button.dart';
import 'package:choloto/backend/schema/structs/index.dart';
import 'package:choloto/components/home_stories_rail.dart';
import 'package:choloto/components/vip_casino_card.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/youtube/youtube_story.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/navigation_audio.dart';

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
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 720.0, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets(
      'Community switch removes both actions together and frees their slots',
      (tester) async {
    for (final width in [320.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final enabled in [true, false, true]) {
        await tester.pumpWidget(_app(
          locale: const Locale('fr'),
          themeMode: ThemeMode.dark,
          child: HomeStoriesRail(
            communityEnabled: enabled,
            loading: false,
            loadFailed: false,
            onPublish: () {},
            onCommunity: () {},
            onRetry: () {},
            stories: [
              BingoStoryButton(viewed: true, onTap: () {}),
              YoutubeStoryButton(
                  video: YoutubeItemStruct(title: 'CHOLOTO'),
                  viewed: true,
                  onTap: () {}),
            ],
          ),
        ));
        await tester.pumpAndSettle();
        for (final id in ['community-add', 'community-story']) {
          expect(find.byKey(ValueKey('$id-button')),
              enabled ? findsOneWidget : findsNothing);
        }
        final bingo = find.byType(BingoStoryButton);
        final youtube = find.byType(YoutubeStoryButton);
        expect(bingo.hitTestable(), findsOneWidget);
        expect(youtube.hitTestable(), findsOneWidget);
        if (!enabled) {
          expect(tester.getTopLeft(bingo).dx, 0);
          expect(tester.getTopLeft(youtube).dx, tester.getTopRight(bingo).dx);
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets(
      'empty rail collapses with Community off but keeps retry and loading',
      (tester) async {
    for (final state in ['empty', 'loading', 'error']) {
      final rail = HomeStoriesRail(
        communityEnabled: false,
        stories: const [],
        loading: state == 'loading',
        loadFailed: state == 'error',
        onPublish: () {},
        onCommunity: () {},
        onRetry: () {},
      );
      await tester.pumpWidget(_app(
          locale: const Locale('en'), themeMode: ThemeMode.light, child: rail));
      expect(rail.hasContent, state != 'empty');
      if (state == 'empty') {
        expect(tester.getSize(find.byType(HomeStoriesRail)).height, 0);
      } else {
        expect(find.byKey(ValueKey('home-stories-$state')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('community-add-button')), findsNothing);
      expect(
          find.byKey(const ValueKey('community-story-button')), findsNothing);
    }
  });

  testWidgets('unread rim glints once and pauses in a hidden tab',
      (tester) async {
    Widget scene({bool ticking = true, bool reduceMotion = false}) => _app(
          locale: const Locale('fr'),
          themeMode: ThemeMode.dark,
          child: TickerMode(
            enabled: ticking,
            child: MediaQuery(
              data: MediaQueryData(disableAnimations: reduceMotion),
              child: BingoStoryButton(viewed: false, onTap: () {}),
            ),
          ),
        );

    await tester.pumpWidget(scene());
    final glint = tester
        .widget<CustomPaint>(
          find.byKey(const ValueKey('bingo-story-glint')),
        )
        .painter!;
    var frames = 0;
    void onFrame() => frames++;
    glint.addListener(onFrame);
    await tester.pump(const Duration(milliseconds: 200));
    expect(frames, greaterThan(0));

    await tester.pumpWidget(scene(ticking: false));
    frames = 0;
    await tester.pump(const Duration(seconds: 2));
    expect(frames, 0);
    await tester.pumpWidget(scene());
    await tester.pump(const Duration(milliseconds: 300));
    expect(frames, greaterThan(0));
    await tester.pumpAndSettle();
    frames = 0;
    await tester.pump(const Duration(seconds: 2));
    expect(frames, 0);
    glint.removeListener(onFrame);

    // Recreate an unread item with the system's motion preference enabled.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(scene(reduceMotion: true));
    final stillGlint = tester
        .widget<CustomPaint>(
          find.byKey(const ValueKey('bingo-story-glint')),
        )
        .painter!;
    stillGlint.addListener(onFrame);
    await tester.pump(const Duration(milliseconds: 250));
    expect(frames, 0);
    stillGlint.removeListener(onFrame);
  });

  testWidgets('reading a story changes its chip rim and preserves both actions',
      (tester) async {
    final audio = recordNavigationAudio(tester);
    var publishTaps = 0;
    var communityTaps = 0;
    var bingoTaps = 0;
    var youtubeTaps = 0;
    const locale = Locale('fr');
    final strings = FFLocalizations(locale);
    final video = YoutubeItemStruct(title: 'CHOLOTO');
    for (final viewed in [false, true]) {
      await tester.pumpWidget(_app(
        locale: locale,
        themeMode: ThemeMode.dark,
        child: HomeStoriesRail(
          loading: false,
          loadFailed: false,
          onPublish: () => publishTaps++,
          onCommunity: () => communityTaps++,
          onRetry: () {},
          stories: [
            BingoStoryButton(
                viewed: viewed, storyCount: 2, onTap: () => bingoTaps++),
            YoutubeStoryButton(
                video: video, viewed: !viewed, onTap: () => youtubeTaps++),
          ],
        ),
      ));
      final bingo = find.byType(BingoStoryButton);
      final youtube = find.byType(YoutubeStoryButton);
      double captionInset(String id) =>
          tester.getBottomLeft(find.byKey(ValueKey('$id-circle'))).dy -
          tester.getBottomLeft(find.byKey(ValueKey('$id-caption'))).dy;
      expect(captionInset('community-story'), captionInset('youtube-story'));
      expect(find.byKey(const ValueKey('bingo-story-caption')), findsNothing);
      for (final id in ['bingo-story', 'youtube-story']) {
        expect(tester.getRect(find.byKey(ValueKey('$id-bevel'))),
            tester.getRect(find.byKey(ValueKey('$id-circle'))));
      }
      expect(find.byKey(const ValueKey('bingo-story-glint')),
          viewed ? findsNothing : findsOneWidget);
      expect(find.descendant(of: bingo, matching: find.byType(VipCasinoChip)),
          viewed ? findsNothing : findsOneWidget);
      expect(find.descendant(of: youtube, matching: find.byType(VipCasinoChip)),
          viewed ? findsOneWidget : findsNothing);
      expect(
          tester
              .getSemantics(
                  find.bySemanticsLabel(strings.getText('bingo_story_open')))
              .value,
          '${strings.getText(viewed ? 'home_story_seen' : 'home_story_unseen')}, 2');
      final ids = [
        'community-add',
        'bingo-story',
        'youtube-story',
        'community-story'
      ];
      final positions = [
        for (final id in ids)
          tester.getTopLeft(find.byKey(ValueKey('$id-button'))).dx,
      ];
      expect(positions, orderedEquals(positions.toList()..sort()));
      await tester.tap(find.bySemanticsLabel(strings.getText('community_add')));
      await tester
          .tap(find.bySemanticsLabel(strings.getText('community_title')));
      await tester.tap(find.byKey(const ValueKey('bingo-story-button')));
      await tester.tap(find.byKey(const ValueKey('youtube-story-button')));
    }
    expect(audio, isEmpty);
    expect(publishTaps, 2);
    expect(communityTaps, 2);
    expect(bingoTaps, 2);
    expect(youtubeTaps, 2);
    expect(tester.takeException(), isNull);
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    for (final variant in const [
      (Size(320.0, 568.0), ThemeMode.dark),
      (Size(1280.0, 800.0), ThemeMode.light),
    ]) {
      testWidgets(
        'stories rail renders ${locale.languageCode} at ${variant.$1.width.toInt()} px in ${variant.$2.name}',
        (tester) async {
          tester.view.physicalSize = variant.$1;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _app(
              locale: locale,
              themeMode: variant.$2,
              child: HomeStoriesRail(
                loading: false,
                loadFailed: false,
                onPublish: () {},
                onCommunity: () {},
                onRetry: () {},
                stories: const [
                  Center(
                    child: SizedBox.square(
                      key: ValueKey('story-bubble-contract'),
                      dimension: 72.0,
                    ),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          final railWidth = variant.$1.width < 720.0 ? variant.$1.width : 720.0;
          expect(
            find.text(
              FFLocalizations(locale).getText('home_stories_title'),
            ),
            findsNothing,
          );
          expect(
            tester.getSize(find.byKey(const ValueKey('home-stories-rail'))),
            Size(railWidth, 80.0),
          );
          expect(
            tester.getSize(
              find.byKey(const ValueKey('story-bubble-contract')),
            ),
            const Size.square(72.0),
          );
          expect(
            find.byKey(const ValueKey('home-stories-loading')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('stories rail reserves its place while loading', (tester) async {
    tester.view.physicalSize = const Size(320.0, 568.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _app(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: HomeStoriesRail(
          stories: const [],
          loading: true,
          loadFailed: false,
          onPublish: () {},
          onCommunity: () {},
          onRetry: () {},
        ),
      ),
    );

    expect(find.byKey(const ValueKey('home-stories-rail')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-stories-loading')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-stories-title')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stories rail exposes a retry action after a load error',
      (tester) async {
    var retried = false;
    await tester.pumpWidget(
      _app(
        locale: const Locale('cr'),
        themeMode: ThemeMode.light,
        child: HomeStoriesRail(
          stories: const [],
          loading: false,
          loadFailed: true,
          onPublish: () {},
          onCommunity: () {},
          onRetry: () => retried = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home-stories-error')), findsOneWidget);
    expect(
      find.text(FFLocalizations(const Locale('cr')).getText('story_retry')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('home-stories-error')));
    await tester.pump();
    expect(retried, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'publishing and community remain available without Bingo or YouTube',
      (tester) async {
    await tester.pumpWidget(
      _app(
        locale: const Locale('en'),
        themeMode: ThemeMode.dark,
        child: HomeStoriesRail(
          stories: const [],
          loading: false,
          loadFailed: false,
          onPublish: () {},
          onCommunity: () {},
          onRetry: () {},
        ),
      ),
    );

    expect(find.byKey(const ValueKey('community-add-button')), findsOneWidget);
    expect(find.text('Community'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
