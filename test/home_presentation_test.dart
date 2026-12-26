import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:choloto/autres/bingo/bingo/bingo_story_button.dart';
import 'package:choloto/backend/schema/structs/youtube_item_struct.dart';
import 'package:choloto/components/home_feature_section.dart';
import 'package:choloto/components/home_page_scaffold.dart';
import 'package:choloto/components/home_header_actions.dart';
import 'package:choloto/components/home_stories_rail.dart';
import 'package:choloto/app_state.dart';
import 'package:choloto/settings/device_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:choloto/backend/schema/resultats_record.dart';
import 'package:choloto/components/tirages_home_widget.dart';
import 'package:firebase_core/firebase_core.dart';
// Firebase's test helper stubs the native platform; no backend is contacted.
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'support/memory_firestore.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/main.dart';
import 'package:choloto/youtube/youtube_story.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
// The package exposes this manifest override specifically for offline tests.
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as font_testing;

class _TestFontManifest extends Fake implements AssetManifest {
  @override
  List<String> listAssets() => [
        '__test_fonts/Inter-Regular.ttf',
        '__test_fonts/Inter-SemiBold.ttf',
        '__test_fonts/Inter-Bold.ttf',
      ];
}

// Uses the real draw widgets with local cached fixtures, without contacting Firebase.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  const exportDirectory = String.fromEnvironment('HOME_VISUAL_DIR');
  const interFont = String.fromEnvironment('HOME_INTER_FONT');
  const thumbnailUrl = 'https://example.invalid/stories/thumbnail.png';
  late ui.Image thumbnail;

  setUpAll(() async {
    await Firebase.initializeApp();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
      (_) async => const StandardMessageCodec().encodeMessage([null]),
    );
    final fontBytes = interFont.isNotEmpty
        ? ByteData.sublistView(await File(interFont).readAsBytes())
        : await rootBundle.load(
            'assets/fonts/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf');
    final thumbnailBytes =
        await rootBundle.load('assets/images/youtube_-_Moyenne.png');
    final codec = await ui.instantiateImageCodec(
        Uint8List.sublistView(thumbnailBytes),
        targetWidth: 112);
    thumbnail = (await codec.getNextFrame()).image;
    codec.dispose();
    font_testing.assetManifest = _TestFontManifest();
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path.startsWith('__test_fonts/')) return fontBytes;
      return ByteData.sublistView(
          File('build/unit_test_assets/$path').readAsBytesSync());
    });
    final titleLoader = FontLoader('Google sans flex')
      ..addFont(rootBundle.load(
        'assets/fonts/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf',
      ));
    await titleLoader.load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await (FontLoader('packages/font_awesome_flutter/FontAwesomeSolid')
          ..addFont(rootBundle.load(
            'packages/font_awesome_flutter/lib/fonts/fa-solid-900.ttf',
          )))
        .load();
    await (FontLoader('packages/font_awesome_flutter/FontAwesomeRegular')
          ..addFont(rootBundle.load(
            'packages/font_awesome_flutter/lib/fonts/fa-regular-400.ttf',
          )))
        .load();
    if (interFont.isNotEmpty) {
      for (final family in ['Inter', 'Inter_regular']) {
        await (FontLoader(family)
              ..addFont(File(interFont).readAsBytes().then(
                    (bytes) => ByteData.sublistView(bytes),
                  )))
            .load();
      }
    }
  });
  tearDownAll(() => thumbnail.dispose());

  setUp(() async {
    FFAppState.reset();
    ResultatsRecord record(String market, List<String> numbers) =>
        ResultatsRecord.getDocumentFromData({
          'date': DateTime(2026, 11, 17, 20),
          'periode': 'Soir',
          'tirage': market,
          'numeros': numbers,
        }, MemoryReference('resultats/fixture-$market'));
    await FFAppState().newYorkTirage(
        requestFn: () async => [
              record('ny', ['427', '18', '64'])
            ]);
    await FFAppState().floridaTirage(
        requestFn: () async => [
              record('fl', ['516', '09', '32'])
            ]);
  });

  testWidgets(
      'home results follow the preferred market without mixing its numbers',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await FFAppState().initializePersistedState();
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      supportedLocales: [Locale('en')],
      localizationsDelegates: [
        FFLocalizationsDelegate(),
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: TiragesHomeWidget()),
    ));
    // The cached draw futures were populated in setUp outside the widget clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    final ny = find.byKey(const ValueKey(HomeDrawMarket.ny));
    final fl = find.byKey(const ValueKey(HomeDrawMarket.fl));
    expect(tester.getTopLeft(ny).dy, lessThan(tester.getTopLeft(fl).dy));
    await FFAppState().devicePreferences.setMarket(HomeDrawMarket.fl);
    await tester.pump();
    expect(tester.getTopLeft(fl).dy, lessThan(tester.getTopLeft(ny).dy));
    expect(find.descendant(of: fl, matching: find.text('516')), findsOneWidget);
    expect(find.descendant(of: ny, matching: find.text('427')), findsOneWidget);
  });

  for (final language in ['fr', 'en', 'cr']) {
    for (final brightness in Brightness.values) {
      for (final width in [320.0, 390.0, 1440.0]) {
        testWidgets('home presentation $language ${brightness.name} $width',
            (tester) async {
          tester.binding.platformDispatcher.platformBrightnessTestValue =
              brightness;
          addTearDown(tester
              .binding.platformDispatcher.clearPlatformBrightnessTestValue);
          final viewport =
              Size(width, width == 320 ? 568 : (width == 390 ? 844 : 900));
          final pixelRatio = exportDirectory.isEmpty ? 1.0 : 2.0;
          tester.view.devicePixelRatio = pixelRatio;
          tester.view.physicalSize = viewport * pixelRatio;
          tester.view.padding = FakeViewPadding(
            top: width < 600 ? 24 * pixelRatio : 0,
            bottom: width == 390 ? 24 * pixelRatio : 0,
          );
          addTearDown(tester.view.resetPadding);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          // Exercise the real YouTube cover widget with its thumbnail cached locally.
          PaintingBinding.instance.imageCache.putIfAbsent(
            const CachedNetworkImageProvider(thumbnailUrl),
            () => OneFrameImageStreamCompleter(
              Future.value(ImageInfo(image: thumbnail.clone())),
            ),
          );
          final captureKey = GlobalKey();
          await tester.pumpWidget(RepaintBoundary(
            key: captureKey,
            child: MaterialApp(
              locale: Locale(language),
              supportedLocales: const [
                Locale('fr'),
                Locale('en'),
                Locale('cr')
              ],
              localizationsDelegates: const [
                FFLocalizationsDelegate(),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                FallbackMaterialLocalizationDelegate(),
                FallbackCupertinoLocalizationDelegate(),
              ],
              debugShowCheckedModeBanner: false,
              theme: DarkModeTheme().materialTheme,
              themeMode: ThemeMode.dark,
              home: NavBarPage(
                initialPage: 'Home',
                page: HomePageScaffold(
                  inTabShell: true,
                  support:
                      HomeSupportFab(messageCount: 2, onSupport: () async {}),
                  sections: [
                    HomeFeatureSection(
                      stories: HomeStoriesRail(
                        onPublish: () {},
                        onCommunity: () {},
                        loading: false,
                        loadFailed: false,
                        onRetry: () {},
                        stories: [
                          BingoStoryButton(
                              viewed: false, storyCount: 3, onTap: () {}),
                          YoutubeStoryButton(
                            video: YoutubeItemStruct(
                                title: 'CHOLOTO', thumbnail: thumbnailUrl),
                            viewed: true,
                            onTap: () {},
                          ),
                        ],
                      ),
                      onViewResults: () {},
                      onVip: () {},
                      onChance: () {},
                      onVideo: () {},
                      onSaints: () {},
                      onTchala: () {},
                      onHistory: () {},
                      draws: const TiragesHomeWidget(),
                    ),
                  ],
                ),
              ),
            ),
          ));
          await tester.runAsync(() async {
            await Future<void>.delayed(Duration.zero);
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 800));
          await tester.runAsync(() async {
            for (final element in find.byType(Image).evaluate()) {
              await precacheImage((element.widget as Image).image, element);
            }
          });
          await tester.runAsync(() async {
            await Future<void>.delayed(Duration.zero);
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 800));
          expect(find.text('À la une'), findsNothing);
          final homeTheme = DarkModeTheme();
          final headerSurface = find.byWidgetPredicate((w) =>
              w is DecoratedBox &&
              w.decoration == homeTheme.designToken.background.pageHeader());
          expect(tester.getSize(headerSurface).width, width);
          expect(tester.getSize(headerSurface).height,
              greaterThanOrEqualTo(kToolbarHeight));
          if (width < 600) {
            expect(
              tester
                  .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
                  .backgroundColor,
              homeTheme.designToken.background.home,
            );
          }
          final background = tester.widget<DecoratedBox>(
            find.byKey(const ValueKey('home-background-gradient')),
          );
          expect(
            (background.decoration as BoxDecoration).gradient,
            homeTheme.designToken.background.homeGradient,
          );

          final stories = find.byType(HomeStoriesRail);
          final hero = find.byKey(const ValueKey('home-vip-hero'));
          final drawsCard =
              find.byKey(const ValueKey('home-feature-gradient-draws'));
          final draws = find.byKey(const ValueKey('home-draws-gradient-card'));
          expect(find.byType(BingoStoryButton).hitTestable(), findsOneWidget);
          expect(find.byType(YoutubeStoryButton).hitTestable(), findsOneWidget);
          final railBounds = tester.getRect(stories);
          final addBounds = tester
              .getRect(find.byKey(const ValueKey('community-add-button')));
          final communityBounds = tester
              .getRect(find.byKey(const ValueKey('community-story-circle')));
          expect(
              addBounds.width, greaterThanOrEqualTo(kMinInteractiveDimension));
          expect(communityBounds.right, lessThanOrEqualTo(railBounds.right));
          final spacing = homeTheme.designToken.spacing;
          expect(
              tester.getTopLeft(hero).dy - tester.getBottomLeft(stories).dy,
              greaterThanOrEqualTo(
                  width < 600 ? spacing.md + spacing.xs : spacing.xl));
          final strings = FFLocalizations(Locale(language));
          for (final (id, labelKey) in [
            ('community-story', 'community_title'),
            ('youtube-story', 'youtube_story_label'),
          ]) {
            final circle = tester.getRect(find.byKey(ValueKey('$id-circle')));
            final label = find.byKey(ValueKey('$id-label'));
            expect(tester.widget<Text>(label).data, strings.getText(labelKey));
            expect(find.ancestor(of: label, matching: find.byType(ShaderMask)),
                findsOneWidget);
            // Measure after FittedBox scales the actual localized font. The
            // lower corners are closest to the circular clip under the rim.
            for (final corner in [
              tester.getBottomLeft(label),
              tester.getBottomRight(label),
            ]) {
              expect((corner - circle.center).distance,
                  lessThanOrEqualTo(circle.width / 2 - spacing.xs),
                  reason: '$id ($language) should fit inside the circle');
            }
          }
          expect(
              find.descendant(
                  of: hero,
                  matching: find.text(strings
                      .getText('covzb0rd')
                      .replaceFirst('VIP', '')
                      .trim())),
              findsOneWidget);
          expect(find.byKey(const ValueKey('home-open-vip')).hitTestable(),
              findsOneWidget);
          expect(hero.hitTestable(), findsOneWidget);
          expect(tester.getTopLeft(draws).dy,
              greaterThan(tester.getTopLeft(hero).dy));
          final support = find.byKey(const ValueKey('home-support-button'));
          expect(support.hitTestable(), findsOneWidget);
          final supportRect = tester.getRect(support);
          final chance = find.byKey(const ValueKey('home-feature-card-chance'));
          final chanceLabels =
              find.descendant(of: chance, matching: find.byType(Text));
          expect(
              tester.widgetList<Text>(chanceLabels).map((label) => label.data),
              [FFLocalizations.of(tester.element(chance)).getText('afym167o')]);
          if (width == 320) {
            final chanceTitle =
                find.byKey(const ValueKey('home-feature-title-chance'));
            final title = tester.renderObject<RenderParagraph>(chanceTitle);
            final end = title.text.toPlainText().length;
            final lastLetter = title
                .getBoxesForSelection(
                    TextSelection(baseOffset: end - 1, extentOffset: end))
                .single;
            expect(
                lastLetter
                    .toRect()
                    .shift(title.localToGlobal(Offset.zero))
                    .overlaps(supportRect),
                isFalse);
          }
          if (width == 390) {
            for (final number in ['64', '32']) {
              final chip = find.ancestor(
                of: find.text(number),
                matching: find.byKey(const ValueKey('home-result-chip')),
              );
              expect(
                  tester.getRect(chip).right,
                  closeTo(
                      tester.getRect(draws).right -
                          homeTheme.designToken.spacing.md,
                      0.01));
            }
          }
          final badge =
              find.byKey(const ValueKey('home-support-message-count'));
          expect(find.descendant(of: support, matching: badge), findsOneWidget);
          expect(supportRect.center.dx, greaterThan(viewport.width * .8));
          if (width < 600) {
            expect(supportRect.bottom, lessThanOrEqualTo(railBounds.top));
            expect(
                supportRect.left,
                greaterThanOrEqualTo(tester
                    .getTopRight(
                        find.byKey(const ValueKey('home-header-actions')))
                    .dx));
            final shortcuts =
                find.byKey(const ValueKey('home-shortcuts-surface'));
            expect(
                tester.getTopLeft(shortcuts).dy -
                    tester.getBottomLeft(draws).dy,
                closeTo(spacing.md, .01));
            expect(
                tester.getTopLeft(draws).dy -
                    tester.getBottomLeft(drawsCard).dy,
                greaterThanOrEqualTo(spacing.md - .01));
            if (width == 390) {
              expect(
                  tester.getBottomLeft(shortcuts).dy,
                  lessThanOrEqualTo(tester
                      .getTopLeft(find
                          .byKey(const ValueKey('primary-bottom-navigation')))
                      .dy));
            }
          } else {
            expect(supportRect.center.dy, greaterThan(viewport.height * .65));
          }
          if (width < 600) {
            expect(
                supportRect.bottom,
                lessThan(tester
                    .getTopLeft(
                        find.byKey(const ValueKey('primary-bottom-navigation')))
                    .dy));
          }
          if (width > 1000) {
            final chanceCard =
                find.byKey(const ValueKey('home-feature-gradient-chance'));
            expect(tester.getBottomLeft(chanceCard).dy,
                closeTo(tester.getBottomLeft(hero).dy, .01));
            expect(tester.getTopLeft(drawsCard).dx,
                greaterThanOrEqualTo(tester.getTopRight(hero).dx));
            expect(tester.getTopLeft(draws).dy - tester.getBottomLeft(hero).dy,
                greaterThanOrEqualTo(homeTheme.designToken.spacing.xl - 0.01));
          } else {
            expect(
                tester.getTopLeft(drawsCard).dy - tester.getBottomLeft(hero).dy,
                closeTo(spacing.lg + spacing.xs, 0.01));
          }
          expect(find.text('427'), findsOneWidget);
          expect(find.text('516'), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (exportDirectory.isNotEmpty) {
            await tester.runAsync(() async {
              final boundary = captureKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: pixelRatio);
              final bytes =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              await Directory(exportDirectory).create(recursive: true);
              await File(
                      '$exportDirectory/$language-${brightness.name}-${width.toInt()}.png')
                  .writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          // Scrolling brings each final number into view above the floating controls.
          for (final number in ['64', '32']) {
            final chip = find.text(number);
            await tester.ensureVisible(chip);
            await tester.pump();
            expect(tester.getRect(support), supportRect);
            expect(chip.hitTestable(), findsOneWidget);
            expect(tester.getRect(support).overlaps(tester.getRect(chip)),
                isFalse);
          }
        });
      }
    }
  }
}
