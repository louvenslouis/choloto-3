import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:choloto/app_state.dart';
import 'package:choloto/autres/bingo/bingo/bingo_ball_backdrop.dart';
import 'package:choloto/autres/bingo/bingo/bingo_comment_service.dart';
import 'package:choloto/autres/bingo/bingo/bingo_dialog.dart';
import 'package:choloto/autres/bingo/bingo/bingo_eclat_painter.dart';
import 'package:choloto/autres/bingo/bingo/bingo_screen_confetti.dart';
import 'package:choloto/services/interface_sounds.dart';
import 'package:choloto/autres/bingo/bingo/bingo_reaction_service.dart';
import 'package:choloto/autres/bingo/bingo/bingo_reaction_dialog.dart';
import 'package:choloto/autres/bingo/bingo/bingo_shareable_story.dart';
import 'package:choloto/autres/bingo/bingo/bingo_widget.dart';
import 'package:choloto/autres/bingo/stackbingo/bingo_story_result_ticket.dart';
import 'package:choloto/backend/schema/structs/index.dart';
import 'package:choloto/backend/schema/bingo_record.dart';
import 'package:choloto/components/don_widget.dart';
import 'package:choloto/components/vip_floating_actions.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/stories/story_page/story_page_widget.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as image;
import 'package:lottie/lottie.dart';
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as font_testing;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:choloto/services/poster_tracking.dart';

import 'support/gift_fixture.dart';
import 'support/memory_firestore.dart';

class _BingoShareSheet extends SharePlatform {
  final posters = <Uint8List>[];
  late Completer<ShareResult> sheet;

  @override
  Future<ShareResult> shareXFiles(
    List<XFile> files, {
    String? subject,
    String? text,
    Rect? sharePositionOrigin,
    List<String>? fileNameOverrides,
  }) async {
    expect(fileNameOverrides, ['bingo.jpg']);
    expect(files.single.mimeType, 'image/jpeg');
    expect(subject, 'Partager la carte BINGO');
    final link = Uri.parse(text!);
    expect(link.origin, 'https://app.choloto.com');
    expect(link.path, '/home');
    expect(link.queryParameters['ref'], matches(RegExp(r'^p1_[0-9a-f]{32}$')));
    expect(sharePositionOrigin?.isEmpty, isFalse);
    sheet = Completer<ShareResult>();
    posters.add(await files.single.readAsBytes());
    return sheet.future;
  }

  Future<image.Image> capture(WidgetTester tester, Finder share) async {
    final count = posters.length;
    await tester.tap(share);
    await tester.pump();
    for (var i = 0; i < 150 && posters.length == count; i++) {
      // Flutter's rasterizer and the JPEG encoder run outside the fake clock.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(posters, hasLength(count + 1));
    return image.decodeJpg(posters.last)!;
  }

  void dismiss() =>
      sheet.complete(const ShareResult('', ShareResultStatus.dismissed));

  void fail() => sheet.completeError(StateError('Share unavailable'));
}

final _lights = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is BingoStoryLights);

Animation<double> _lightClock(WidgetTester tester) =>
    (tester.widget<CustomPaint>(_lights).painter! as BingoStoryLights).progress;

Future<void> _openShareStory(WidgetTester tester, List<String> numbers,
    {required Size size,
    int initialTicket = 0,
    String prize = 'LOTO',
    String period = 'Soir',
    BingoReactionUpdater reactionUpdater = toggleBingoReaction}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ChangeNotifierProvider.value(
    value: FFAppState(),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DarkModeTheme().materialTheme,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
      localizationsDelegates: const [
        FFLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FallbackMaterialLocalizationDelegate(),
        FallbackCupertinoLocalizationDelegate(),
      ],
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                    onPressed: () => showBingoDialog<void>(
                        context: context,
                        initialTicket: initialTicket,
                        reactionUpdater: reactionUpdater,
                        stories: [
                          BingoStatusItem(
                            publishedAt: DateTime(2026, 11, 29),
                            dataStack: [
                              for (final number in numbers)
                                DataStackStruct(
                                    boul: number,
                                    valeur: prize,
                                    tirage: 'FLORIDA',
                                    periode: period),
                            ],
                          ),
                        ]),
                    child: const Text('Open'),
                  ))),
    ),
  ));
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

class _TestFontManifest extends Fake implements AssetManifest {
  @override
  List<String> listAssets() => [
        '__test_fonts/Inter-Regular.ttf',
        '__test_fonts/Inter-Medium.ttf',
        '__test_fonts/Inter-SemiBold.ttf',
        '__test_fonts/Inter-Bold.ttf',
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  const exportDirectory = String.fromEnvironment('BINGO_STACK_VISUAL_DIR');

  const interFontPath = String.fromEnvironment('BINGO_INTER_FONT');

  setUp(() {
    mockGiftSettings();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('xyz.luan/audioplayers.global/events'),
            (_) async => null);
  });

  setUpAll(() async {
    PosterTracking.instance =
        PosterTracking(member: () => null, send: (event, account) async {});
    await Firebase.initializeApp();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
      (_) async => const StandardMessageCodec().encodeMessage([null]),
    );
    final font = await rootBundle.load(
        'assets/fonts/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf');
    final interFont = interFontPath.isEmpty
        ? font
        : ByteData.sublistView(await File(interFontPath).readAsBytes());
    font_testing.assetManifest = _TestFontManifest();
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path.startsWith('__test_fonts/')) return interFont;
      return ByteData.sublistView(
          File('build/unit_test_assets/$path').readAsBytesSync());
    });
    await (FontLoader('Google sans flex')..addFont(Future.value(font))).load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await GoogleFonts.pendingFonts([
      GoogleFonts.inter(),
      GoogleFonts.inter(fontWeight: FontWeight.w500),
      GoogleFonts.inter(fontWeight: FontWeight.w600),
      GoogleFonts.inter(fontWeight: FontWeight.w700),
    ]);
  });

  testWidgets('an empty publication keeps its artwork without a result',
      (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: const MaterialApp(
        supportedLocales: [Locale('en')],
        localizationsDelegates: [FFLocalizationsDelegate()],
        home: Scaffold(body: Center(child: BingoWidget(result: null))),
      ),
    ));
    await tester.pump();
    expect(find.byType(BingoStoryResultTicket), findsNothing);
    expect(find.byType(CardSwiper), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Bingo viewer suppresses confetti with reduced motion',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: BingoStatusFrame(child: SizedBox.shrink()),
      ),
    ));
    expect(find.byKey(const ValueKey('bingo-screen-confetti')), findsNothing);
  });

  testWidgets('a short story keeps two stacked comments visible at 140% text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    final progress = AnimationController(vsync: tester, value: .1);
    addTearDown(progress.dispose);
    final comments = [
      for (final message in ['Mwen pran l tou!', 'Bravo!', 'Men nimewo pa m!'])
        parseBingoPublicComment(id: message, data: {'text': message})!,
    ];
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: MaterialApp(
        theme: DarkModeTheme().materialTheme,
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: Scaffold(
            body: Builder(
                builder: (context) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: const TextScaler.linear(1.4)),
                      child: BingoStatusFrame(
                        publishedAt: DateTime.now(),
                        progressAnimation: progress,
                        onReaction: (_) {},
                        onViewComments: () {},
                        onCommentPressed: () {},
                        commentPreviews: comments,
                        commentCount: 12,
                        child: BingoShareableStory(
                          navigationBehind: true,
                          result: DataStackStruct(
                              boul: '00X96',
                              valeur: 'MARIAGE',
                              tirage: 'FLORIDA',
                              periode: 'Midi'),
                        ),
                      ),
                    ))),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 700));
    for (var i = 0; i < comments.length; i++) {
      progress.value = .1 + i * .2;
      await tester.pump();
      expect(find.text(comments[i].text).hitTestable(), findsOneWidget);
      expect(
          find.text(comments[(i + 1) % 3].text).hitTestable(), findsOneWidget);
      expect(find.byKey(const ValueKey('bingo-story-share')).hitTestable(),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the five balls repeat their wave on the visible story only',
      (tester) async {
    Future<void> show(
            {required bool active,
            bool reduced = false,
            bool tickers = true}) =>
        tester.pumpWidget(MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
                child: SizedBox.square(
              dimension: 320,
              child: TickerMode(
                enabled: tickers,
                child: BingoWidget(result: null, active: active),
              ),
            )),
          ),
        ));

    List<double> heights() => [
          for (final letter in 'bingo'.split(''))
            tester
                .getCenter(find.image(
                    AssetImage('assets/images/bingo/story_ball_$letter.webp')))
                .dy,
        ];

    await show(active: false);
    await tester.runAsync(() =>
        BingoBallBackdrop.preload(tester.element(find.byType(BingoWidget))));
    await tester.pump();
    final rest = heights();
    await tester.pump(const Duration(milliseconds: 240));
    expect(heights(), rest);

    await show(active: true);
    await tester.pump(const Duration(milliseconds: 240));
    final firstHop = heights();
    expect(firstHop[0], lessThan(rest[0] - 12));
    expect(firstHop[1], lessThan(rest[1] - 6));
    expect(firstHop[3], rest[3]);
    expect(firstHop[4], rest[4]);
    await tester.pump(const Duration(milliseconds: 550));
    final lastHop = heights();
    expect(lastHop[0], closeTo(rest[0], .01));
    expect(lastHop[4], lessThan(rest[4] - 12));
    await tester.pump(const Duration(milliseconds: 500));
    expect(heights(), rest);
    await tester.pump(const Duration(milliseconds: 400));
    expect(heights(), rest);
    await show(active: true);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 240));
    expect(heights(), firstHop);

    await show(active: false);
    await tester.pump(const Duration(seconds: 3));
    expect(heights(), rest);
    await show(active: true);
    await tester.pump(const Duration(milliseconds: 240));
    expect(heights()[0], lessThan(rest[0] - 12));
    await show(active: true, reduced: true);
    expect(heights(), rest);
    await show(active: false, reduced: true);
    await show(active: true, reduced: true);
    await tester.pump(const Duration(milliseconds: 240));
    expect(heights(), rest);
    await show(active: true);
    await tester.pump(const Duration(milliseconds: 240));
    expect(heights(), firstHop);
    await tester.pump(const Duration(milliseconds: 960));
    await show(active: true, tickers: false);
    await tester.pump(const Duration(seconds: 3));
    expect(heights(), rest);
    await show(active: true);
    await tester.pump(const Duration(milliseconds: 240));
    expect(heights(), firstHop);
    await tester.pump(const Duration(milliseconds: 960));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('each visible burst requests one light impact', (tester) async {
    await tester
        .runAsync(() => AssetLottie('assets/jsons/Confetti.json').load());
    final impacts = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') impacts.add(call.arguments);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    const inside = ValueKey('inside-viewer');
    Future<void> show(int? story,
        {bool reduced = false, bool muted = false}) async {
      await tester.pumpWidget(MaterialApp(
          home: InterfaceSounds(
              enabled: !muted,
              child: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: BingoScreenConfetti(
                    storyId: story, child: const SizedBox(key: inside)),
              ))));
      await tester.pump(const Duration(milliseconds: 170));
      await tester.pump();
    }

    Future<void> replay() async {
      BingoScreenConfetti.replay(tester.element(find.byKey(inside)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 170));
      await tester.pump();
    }

    await show(null);
    await tester.runAsync(() async {
      final context = tester.element(find.byKey(inside));
      await Future.wait([
        BingoBallBackdrop.preload(context),
        precacheImage(
            const AssetImage('assets/images/bingo/story_ticket.webp'), context),
      ]);
    });
    expect(impacts, isEmpty);
    await show(1);
    await show(1);
    expect(impacts, ['HapticFeedbackType.lightImpact']);
    final confetti = find.descendant(
      of: find.byKey(const ValueKey('bingo-screen-confetti')),
      matching: find.byType(LottieBuilder),
    );
    expect(tester.widget<LottieBuilder>(confetti).controller!.status,
        AnimationStatus.forward);
    expect(
        tester
            .widgetList<Opacity>(
                find.ancestor(of: confetti, matching: find.byType(Opacity)))
            .first
            .opacity,
        1);
    await replay();
    await show(2);
    expect(impacts, List.filled(3, 'HapticFeedbackType.lightImpact'));
    await show(3, reduced: true);
    await replay();
    await show(null);
    await replay();
    expect(impacts, hasLength(3));
    await show(4, muted: true);
    expect(impacts, hasLength(4));
    expect(tester.widget<LottieBuilder>(confetti).controller!.status,
        AnimationStatus.forward);
  });

  testWidgets('the ticket rises once and opens at rest with reduced motion',
      (tester) async {
    final entry = DataStackStruct(boul: '68-12-34');
    Future<void> show(int story, {bool reduced = false}) =>
        tester.pumpWidget(MaterialApp(
          supportedLocales: const [Locale('en')],
          localizationsDelegates: const [FFLocalizationsDelegate()],
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
              child: SizedBox.square(
                dimension: 292,
                child: BingoWidget(
                    key: ValueKey(story), result: entry, embedded: true),
              ),
            ),
          ),
        ));
    final number = find.text('68-12-34', findRichText: true).first;
    await show(1);
    final start = tester.getCenter(number);
    await tester.pump(const Duration(milliseconds: 110));
    final rising = tester.getCenter(number);
    expect(rising.dy, lessThan(start.dy));
    await tester.pump(const Duration(milliseconds: 400));
    final settled = tester.getCenter(number);
    expect((settled - start).distance, inInclusiveRange(5, 18));
    await show(1);
    expect(tester.getCenter(number), settled);
    await show(2, reduced: true);
    expect(tester.getCenter(number), settled);
    await tester.pump(const Duration(milliseconds: 110));
    expect(tester.getCenter(number), settled);
  });

  testWidgets('a single Boloto keeps its full value at 200% text scale',
      (tester) async {
    final entry = DataStackStruct(
      boul: '68-12-34',
      valeur: 'BOLOTO',
      tirage: 'NEW YORK',
      periode: 'Soir',
    );
    await tester.pumpWidget(MaterialApp(
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: SizedBox.square(
              dimension: 292,
              child: BingoStoryResultTicket(entry: entry),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    final ticket = find.byType(BingoStoryResultTicket);
    final value = find.text(entry.boul, findRichText: true);
    expect(value, findsWidgets);
    expect(find.byKey(const ValueKey('bingo-story-stacked')), findsOneWidget);
    expect(find.text('×1'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('68-12-34.*BOLOTO.*NEW YORK')),
        findsOneWidget);
    final hit = tester.getRect(value.first);
    final frame = tester.getRect(ticket);
    expect(
        frame.contains(hit.topLeft) && frame.contains(hit.bottomRight), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the backdrop moves with playback and freezes while holding the story',
      (tester) async {
    await _openShareStory(tester, ['00X96', '107'], size: const Size(390, 844));
    final clock = _lightClock(tester);
    expect(
        clock,
        same(tester
            .widget<BingoStatusFrame>(find.byType(BingoStatusFrame))
            .progressAnimation));
    final start = clock.value;
    await tester.pump(const Duration(milliseconds: 380));
    expect(clock.value, greaterThan(start));
    final pointer = await tester
        .startGesture(tester.getCenter(find.byType(BingoStoryResultTicket)));
    await tester.pump(const Duration(milliseconds: 650));
    final held = clock.value;
    await tester.pump(const Duration(seconds: 1));
    expect(clock.value, held);
    await pointer.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(clock.value, greaterThan(held));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
      'the light layer changes the background without rebuilding the artwork',
      (tester) async {
    final progress = AnimationController(vsync: tester);
    addTearDown(progress.dispose);
    const key = ValueKey('capture-bingo-light');
    Future<void> show(
            {bool reduced = false, bool poster = false, bool tickers = true}) =>
        tester.pumpWidget(MaterialApp(
            home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: TickerMode(
              enabled: tickers,
              child: Center(
                  child: SizedBox(
                width: 320,
                height: poster ? 320 : 640,
                child: RepaintBoundary(
                    key: key,
                    child:
                        BingoStoryBackdrop(progress: progress, poster: poster)),
              ))),
        )));
    Future<Uint8List> pixels(double phase) async {
      progress.value = phase;
      await tester.pump();
      final boundary =
          tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final bytes = await tester.runAsync(() async {
        final frame = await boundary.toImage();
        try {
          return (await frame.toByteData(format: ui.ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
        } finally {
          frame.dispose();
        }
      });
      return bytes!;
    }

    await show();
    final layer = tester.widget<CustomPaint>(_lights);
    final first = await pixels(0);
    final second = await pixels(.08);
    expect(listEquals(first, second), isFalse);
    expect(listEquals(first, await pixels(1)), isTrue,
        reason: 'The end and start of the loop must join seamlessly');
    expect(tester.widget<CustomPaint>(_lights), same(layer));
    await show(tickers: false);
    expect(_lights, findsNothing);
    await show(reduced: true);
    expect(_lights, findsNothing);
    expect(listEquals(await pixels(.1), await pixels(.42)), isTrue);
    await show(poster: true);
    expect(_lights, findsNothing);
    expect(listEquals(await pixels(.2), await pixels(.73)), isTrue);
  });

  testWidgets('reduced motion holds the status until the reader advances it',
      (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _openShareStory(tester, ['27', '107'], size: const Size(320, 568));
    expect(_lights, findsNothing);
    final ticket = find.byType(BingoStoryResultTicket);
    String number() => tester.widget<BingoStoryResultTicket>(ticket).entry.boul;
    await tester.pump(const Duration(seconds: 18));
    expect(number(), '27');
    expect(find.byType(CardSwiper), findsNothing);
    await tester.flingFrom(tester.getCenter(ticket), const Offset(-90, 0), 900);
    await tester.pump();
    expect(number(), '107');
    await tester.pump(const Duration(seconds: 18));
    expect(number(), '107');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'shared Bingo opens the requested ticket and shares the same index',
      (tester) async {
    await _openShareStory(tester, ['27', '107', '32'],
        size: const Size(390, 844), initialTicket: 1);
    expect(
        tester
            .widget<BingoStoryResultTicket>(find.byType(BingoStoryResultTicket))
            .entry
            .boul,
        '107');
    expect(
        tester
            .widget<BingoShareableStory>(find.byType(BingoShareableStory))
            .ticket,
        1);
    expect(
        tester
            .widget<BingoStatusFrame>(find.byType(BingoStatusFrame))
            .currentStoryIndex,
        1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('each result is a navigable status in publication order',
      (tester) async {
    final stories = [
      BingoStatusItem(selectedReaction: BingoReaction.positive, dataStack: [
        for (final value in ['27', '107']) DataStackStruct(boul: value),
      ]),
      BingoStatusItem(selectedReaction: BingoReaction.negative, dataStack: [
        for (final value in ['09•30', '68-12-34', '00X96'])
          DataStackStruct(boul: value),
      ]),
    ];
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: FFAppState(),
      child: MaterialApp(
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                    onPressed: () => showBingoDialog<void>(
                        context: context, stories: stories),
                    child: const Text('Open'),
                  )),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final tickets = find.byType(BingoStoryResultTicket);
    final frame = find.byType(BingoStatusFrame);
    void expectStatus(int index, String number) {
      expect(tickets, findsOneWidget);
      expect(tester.widget<BingoStoryResultTicket>(tickets).entry.boul, number);
      expect(tester.widget<BingoStatusFrame>(frame).currentStoryIndex, index);
      expect(
          tester
              .widget<BingoShareableStory>(find.byType(BingoShareableStory))
              .ticket,
          index < 2 ? index : index - 2);
      expect(tester.widget<BingoStatusFrame>(frame).storyCount, 5);
      expect(tester.widget<BingoStatusFrame>(frame).selectedReaction,
          index < 2 ? BingoReaction.positive : BingoReaction.negative);
      expect(find.byType(CardSwiper), findsNothing);
    }

    final square = tester.getRect(find.byType(BingoBallBackdrop));
    final next = Offset(square.right - 35, square.top + square.height * .75);
    final back = Offset(square.left + 35, next.dy);
    expectStatus(0, '27');
    await tester.pump(const Duration(seconds: 4));
    expectStatus(0, '27');
    await tester.flingFrom(next, const Offset(-60, 0), 900);
    await tester.pump();
    expectStatus(1, '107');
    await tester.tapAt(back);
    await tester.pump();
    expectStatus(0, '27');
    await tester.pump(const Duration(milliseconds: 15100));
    await tester.pump();
    expectStatus(1, '107');
    for (final (i, n) in ['09•30', '68-12-34', '00X96'].indexed) {
      await tester.tapAt(next);
      await tester.pump();
      expectStatus(i + 2, n);
    }
    await tester.pump(const Duration(milliseconds: 15100));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(frame, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('muting Bingo keeps the ticket and progress and persists',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FFAppState.reset();
    addTearDown(FFAppState.reset);
    await FFAppState().initializePersistedState();
    await _openShareStory(tester, ['27', '107'], size: const Size(320, 568));
    final sound = find.byKey(const ValueKey('story-sound-toggle'));
    final close = find.byKey(const ValueKey('bingo-story-close-button'));
    expect(tester.getCenter(sound).dy, tester.getCenter(close).dy);
    expect(tester.getRect(sound).right,
        lessThanOrEqualTo(tester.getRect(close).left));
    expect(find.byTooltip('Couper le son'), findsOneWidget);
    final progress = _lightClock(tester);
    final before = progress.value;
    await tester.tap(sound);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byTooltip('Activer le son'), findsOneWidget);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    expect(_lightClock(tester), same(progress));
    expect(progress.value, greaterThan(before));
    expect(
        tester
            .widget<BingoStatusFrame>(find.byType(BingoStatusFrame))
            .currentStoryIndex,
        0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(
        tester
            .widget<BingoStatusFrame>(find.byType(BingoStatusFrame))
            .currentStoryIndex,
        1);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    FFAppState.reset();
    await FFAppState().initializePersistedState();
    expect(FFAppState().devicePreferences.soundEffects, isFalse);
  });

  testWidgets('the mixed reader offers sharing on its Bingo page',
      (tester) async {
    FFAppState.reset();
    addTearDown(FFAppState.reset);
    final state = FFAppState();
    state.bingo.dataStack = [
      DataStackStruct(boul: '00X96'),
      DataStackStruct(boul: '09•30')
    ];
    state.stories = [
      StoriesStruct(postText: 'Actualité'),
      StoriesStruct(bingo: MemoryReference('bingo/current')),
    ];
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: const MaterialApp(
        supportedLocales: [Locale('en')],
        localizationsDelegates: [FFLocalizationsDelegate()],
        home: Scaffold(body: StoryPageWidget(id: 0)),
      ),
    ));
    await tester.pump();
    final share = find.byKey(const ValueKey('bingo-story-share')).hitTestable();
    final effect = find.byKey(const ValueKey('bingo-screen-confetti'));
    expect(find.text('Actualité'), findsOneWidget);
    final sound =
        find.byKey(const ValueKey('story-sound-toggle')).hitTestable();
    expect(sound, findsNothing);
    expect(effect, findsNothing);
    expect(share, findsNothing);
    await tester.fling(find.byType(PageView), const Offset(-520, 0), 1100);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    final page = tester.widget<PageView>(find.byType(PageView)).controller!;
    expect(page.page, closeTo(1, .01));
    expect(sound, findsOneWidget);
    expect(find.byKey(const ValueKey('bingo-story-share')), findsOneWidget);
    expect(share, findsOneWidget);
    expect(find.text('00X96', findRichText: true), findsWidgets);
    expect(find.byType(CardSwiper), findsNothing);
    expect(
      tester.getRect(
          find.descendant(of: effect, matching: find.byType(LottieBuilder))),
      tester.getRect(find.byType(StoryPageWidget)),
    );
    final firstPoster = tester.getRect(find.byType(BingoBallBackdrop));
    final clock = _lightClock(tester);
    final start = clock.value;
    await tester.pump(const Duration(milliseconds: 500));
    expect(clock.value, greaterThan(start));
    await tester.tapAt(Offset(firstPoster.right - 24, firstPoster.center.dy));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(page.page, closeTo(2, .01));
    expect(find.text('09•30', findRichText: true), findsWidgets);
    for (var i = 0; i < 2; i++) {
      final poster = tester.getRect(find.byType(BingoBallBackdrop).last);
      await tester.flingFrom(
          Offset(poster.center.dx, poster.top + poster.height * .75),
          const Offset(520, 0),
          1100);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }
    expect(share, findsNothing);
    expect(sound, findsNothing);
    expect(find.text('Actualité'), findsOneWidget);
    expect(_lights, findsNothing);
    expect(effect, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'mixed reader opens the requested publication after a multi-result Bingo',
      (tester) async {
    FFAppState.reset();
    addTearDown(FFAppState.reset);
    final state = FFAppState();
    final reference = MemoryReference('bingo/current');
    state.bingo.doc = reference;
    state.bingo.dataStack = [
      for (var i = 0; i < 18; i++) DataStackStruct(boul: '$i')
    ];
    final other = MemoryReference('bingo/other');
    state.activeBingoStories = [
      BingoRecord.getDocumentFromData({
        'dataStack': [
          {'boul': '071'},
          {'boul': '89'}
        ]
      }, other)
    ];
    state.stories = [
      StoriesStruct(bingo: reference),
      StoriesStruct(bingo: other),
      StoriesStruct(postText: 'Actualité')
    ];
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: const MaterialApp(
        supportedLocales: [Locale('en')],
        localizationsDelegates: [FFLocalizationsDelegate()],
        home: Scaffold(body: StoryPageWidget(id: 1)),
      ),
    ));
    await tester.pump();
    final view = tester.widget<PageView>(find.byType(PageView));
    expect(view.controller!.page, 18);
    expect(find.text('071', findRichText: true), findsWidgets);
    for (final page in [19, 20]) {
      await tester.fling(find.byType(PageView), const Offset(-520, 0), 1100);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(view.controller!.page, closeTo(page, .01));
      if (page == 19) expect(find.text('89', findRichText: true), findsWidgets);
    }
    expect(find.text('Actualité'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'confirmed reactions open a shareable popup for the current ticket',
      (tester) async {
    final platform = SharePlatform.instance;
    final sheet = _BingoShareSheet();
    SharePlatform.instance = sheet;
    addTearDown(() => SharePlatform.instance = platform);
    BingoReaction? saved;
    var fail = false;
    await _openShareStory(tester, ['11', '88'], size: const Size(320, 568),
        reactionUpdater: (
            {required bingo,
            required requestedReaction,
            required updateCurrentState}) async {
      if (fail) throw StateError('write failed');
      saved = saved == requestedReaction ? null : requestedReaction;
      return BingoReactionUpdate(reaction: saved, reference: null);
    });
    final poster = tester.getRect(find.byType(BingoBallBackdrop));
    await tester.tapAt(Offset(poster.right - 24, poster.center.dy));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final popup = find.byType(BingoReactionDialog);
    Future<void> react(bool won) async {
      await tester.tap(find
          .byKey(ValueKey(won ? 'bingo-story-like' : 'bingo-story-dislike')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }

    for (final won in [true, false]) {
      await react(won);
      expect(popup, findsOneWidget);
      expect(
          find.descendant(
              of: popup,
              matching:
                  find.text(won ? 'Félicitations !' : 'Une prochaine fois !')),
          findsOneWidget);
      expect(
          tester
              .widget<BingoStoryResultTicket>(find.descendant(
                  of: popup, matching: find.byType(BingoStoryResultTicket)))
              .entry
              .boul,
          '88');
      await tester.pump(const Duration(seconds: 18));
      expect(popup, findsOneWidget);
      await tester.runAsync(() async {
        final context = tester.element(popup);
        await BingoBallBackdrop.preload(context);
        if (!context.mounted) return;
        await Future.wait([
          precacheImage(
              const AssetImage('assets/images/bingo/story_ticket.webp'),
              context),
          if (won)
            precacheImage(
                const AssetImage('assets/images/vip_gift.png'), context),
        ]);
      });
      await tester.pump();
      if (exportDirectory.isNotEmpty) {
        final boundary = tester
            .element(popup)
            .findAncestorRenderObjectOfType<RenderRepaintBoundary>()!;
        await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: 2);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          img.dispose();
          final file =
              File('$exportDirectory/popup-${won ? 'gain' : 'manque'}.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
        });
      }
      final tip =
          find.descendant(of: popup, matching: find.byType(VipTipButton));
      expect(tip, won ? findsOneWidget : findsNothing);
      final winBanner = find.descendant(
          of: popup, matching: find.text("J'ai gagné au Loto!"));
      expect(winBanner, won ? findsOneWidget : findsNothing);
      if (won) {
        await tester.ensureVisible(tip);
        await tester.tap(tip);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(DonWidget), findsOneWidget);
        expect(find.text('Choisir un cadeau'), findsOneWidget);
        expect(find.text('Cadeau avec MonCash'), findsNothing);
        await tester.tap(find.text('Rose'));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('gift-continue')));
        await tester.pump();
        expect(find.text('Cadeau avec MonCash'), findsOneWidget);
        expect(find.text('250 HTG'), findsOneWidget);
        await tester.tap(find.descendant(
            of: find.byType(DonWidget),
            matching: find.byIcon(Icons.close_outlined)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(popup, findsOneWidget);
      }
      final jpeg = await sheet.capture(
          tester,
          find.descendant(
              of: popup,
              matching: find.byKey(const ValueKey('bingo-story-share'))));
      expect(jpeg.width, 1080,
          reason: 'The winner and the regular poster use the same width');
      // Sample the top strip inside the card, away from its text and corners.
      final band = jpeg.getPixel(
          (jpeg.width * .15).round(), (jpeg.width * .035).round());
      expect(band.r > band.b + 25 && band.g > band.b + 25, won);
      if (exportDirectory.isNotEmpty) {
        await tester.runAsync(() =>
            File('$exportDirectory/partage-${won ? 'gain' : 'manque'}.jpg')
                .writeAsBytes(sheet.posters.last));
      }
      sheet.dismiss();
      await tester.pump();
      await tester.tap(find.descendant(
          of: popup,
          matching: find.byTooltip(
              FFLocalizations(const Locale('fr')).getText('story_close'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(popup, findsNothing);
      expect(
          tester
              .widget<BingoStoryResultTicket>(
                  find.byType(BingoStoryResultTicket))
              .entry
              .boul,
          '88');
    }
    await react(false);
    expect(saved, isNull);
    expect(popup, findsNothing);
    fail = true;
    await react(true);
    expect(popup, findsNothing);
    expect(find.text('Impossible d’enregistrer votre réaction pour le moment.'),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 16));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BingoStatusFrame), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the static Bingo print is independent of the viewport and the ball wave',
      (tester) async {
    final platform = SharePlatform.instance;
    final sheet = _BingoShareSheet();
    SharePlatform.instance = sheet;
    addTearDown(() => SharePlatform.instance = platform);
    await _openShareStory(tester, ['00X96'],
        size: const Size(390, 844), prize: 'MARIAGE', period: 'Midi');
    final share = find.byKey(const ValueKey('bingo-story-share'));
    final phone = await sheet.capture(tester, share);
    expect(phone.width, 1080);
    if (exportDirectory.isNotEmpty) {
      await tester.runAsync(() async {
        final file = File('$exportDirectory/bingo-partage-00X96.jpg');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(sheet.posters.single);
      });
    }
    sheet.dismiss();
    await tester.pump();
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await sheet.capture(tester, share);
    expect(listEquals(sheet.posters.first, sheet.posters.last), isTrue,
        reason: 'Only the still artwork and signature belong in the JPEG');
    sheet.dismiss();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sharing exports the visible ticket and pauses story playback',
      (tester) async {
    final platform = SharePlatform.instance;
    final sheet = _BingoShareSheet();
    SharePlatform.instance = sheet;
    addTearDown(() => SharePlatform.instance = platform);
    await _openShareStory(tester, ['11', '88'], size: const Size(320, 568));
    final share = find.byKey(const ValueKey('bingo-story-share'));
    final tickets = find.byType(BingoStoryResultTicket);
    String front() =>
        tester.widget<BingoStoryResultTicket>(tickets.last).entry.boul;
    double progress() => tester
        .widget<BingoStatusFrame>(find.byType(BingoStatusFrame))
        .progressAnimation!
        .value;

    expect(front(), '11');
    final first = await sheet.capture(tester, share);
    expect(first.width, 1080,
        reason: 'The print size is independent of the small phone');
    // Sample the exposed backdrop above the balls and outside the ticket.
    final backdrop =
        first.getPixel((first.width * .1).round(), (first.width * .08).round());
    expect(backdrop.b, greaterThan(backdrop.r + 15));
    expect(backdrop.b, greaterThan(backdrop.g + 15));
    expect(first.height, greaterThan(first.width),
        reason: 'The JPEG appends the signature below the square');
    final footer = image.copyCrop(first,
        x: 0,
        y: first.width,
        width: first.width,
        height: first.height - first.width);
    expect(footer.where((p) => p.luminance < 100).length,
        greaterThan(footer.length * .7));
    final inkRows =
        footer.where((p) => p.luminance > 180).map((p) => p.y).toSet();
    var lines = 0;
    var lastInkRow = -footer.height;
    for (final row in inkRows.toList()..sort()) {
      // Group detached accents with their letters at the 3× export resolution.
      if (row - lastInkRow > 6) lines++;
      lastInkRow = row;
    }
    expect(lines, 3, reason: 'Slogan, VIP invitation, then domain');
    for (final code in FFLocalizations.languages()) {
      final strings = FFLocalizations(Locale(code));
      expect(strings.getText('bingo_poster_slogan'), 'DÒMI PÒV, LEVE RICH!');
      expect(strings.getText('bingo_poster_invitation'),
          'Inskri nan VIP CHOLOTO a');
    }
    sheet.dismiss();
    await tester.pump();

    final poster = tester.getRect(find.byType(BingoBallBackdrop));
    await tester.tapAt(Offset(poster.right - 30, poster.center.dy));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(front(), '88');
    final second = await sheet.capture(tester, share);
    expect(second.width, first.width);
    expect(second.height, first.height);
    // Both lots have the same metadata. Count the gold ink on the number
    // itself to distinguish the two 8s from the two narrower 1s.
    int numeralInk(image.Image poster) {
      var ink = 0;
      for (var y = (poster.width * .56).round();
          y < poster.width * .76;
          y += 2) {
        for (var x = (poster.width * .14).round();
            x < poster.width * .54;
            x += 2) {
          final pixel = poster.getPixel(x, y);
          if (pixel.r > 165 && pixel.g > 100) ink++;
        }
      }
      return ink;
    }

    expect(numeralInk(second), greaterThan(numeralInk(first) * 1.15));
    if (exportDirectory.isNotEmpty) {
      await tester.runAsync(() async {
        final file = File('$exportDirectory/bingo-partage-88.jpg');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(sheet.posters.last);
      });
    }
    final pausedAt = progress();
    expect(_lightClock(tester).value, pausedAt);
    await tester.pump(const Duration(seconds: 18));
    await tester.pump();
    expect(progress(), pausedAt);
    expect(_lightClock(tester).value, pausedAt);
    expect(front(), '88');
    sheet.fail();
    await tester.pump();
    // The resumed ticker establishes its start time on the next frame.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('bingo-status-dialog')),
        matching:
            find.text('Impossible de partager la carte BINGO pour le moment.'),
      ),
      findsOneWidget,
    );
    expect(progress(), greaterThan(pausedAt));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  for (final language in ['fr', 'en', 'cr']) {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      for (final width in [320.0, if (language == 'fr') 360.0, 1280.0]) {
        testWidgets('reaction popup fits $language $brightness $width',
            (tester) async {
          tester.view.physicalSize = Size(width, width == 320 ? 568 : 720);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue);
          final locale = Locale(language);
          for (final reaction in BingoReaction.values) {
            await tester.pumpWidget(MaterialApp(
              theme: DarkModeTheme().materialTheme,
              locale: locale,
              supportedLocales: [locale],
              localizationsDelegates: const [
                FFLocalizationsDelegate(),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                FallbackMaterialLocalizationDelegate(),
                FallbackCupertinoLocalizationDelegate(),
              ],
              home: Scaffold(
                  body: BingoReactionDialog(
                reaction: reaction,
                result: DataStackStruct(boul: '88'),
              )),
            ));
            await tester.pumpAndSettle();
            expect(
                find.text(FFLocalizations(locale).getText(
                    reaction == BingoReaction.positive
                        ? 'bingo_won_popup'
                        : 'bingo_missed_popup')),
                findsOneWidget);
            expect(
                find
                    .byTooltip(FFLocalizations(locale).getText('story_close'))
                    .hitTestable(),
                findsOneWidget);
            expect(
                find.byKey(const ValueKey('bingo-story-share')).hitTestable(),
                findsOneWidget);
            expect(tester.takeException(), isNull);
            if (reaction == BingoReaction.positive) {
              final label = FFLocalizations(locale).getText('isn2t0tf');
              final gift = find.byTooltip(label);
              expect(gift, findsOneWidget);
              await tester.ensureVisible(gift);
              expect(find.text(label).hitTestable(), findsOneWidget);
              expect(
                  find.text(
                      FFLocalizations(locale).getText('bingo_poster_won')),
                  findsOneWidget);
              await tester.tap(gift);
              await tester.pumpAndSettle();
              expect(find.byType(DonWidget), findsOneWidget);
              final strings = FFLocalizations(locale);
              expect(find.text(strings.getText('gift_choose')), findsOneWidget);
              expect(find.text('250 HTG'), findsOneWidget);
              expect(find.textContaining('USD'), findsNothing);
              await tester.tap(find.text('500 HTG'));
              await tester.pumpAndSettle();
              await tester.tap(find.byKey(const ValueKey('gift-continue')));
              await tester.pumpAndSettle();
              expect(find.textContaining('$label '), findsOneWidget);
              expect(find.text('500 HTG'), findsOneWidget);
              expect(find.text('250 HTG'), findsNothing);
              expect(find.text('+509 3662 3281'), findsOneWidget);
              await tester.tap(find.byIcon(Icons.close_outlined));
              await tester.pumpAndSettle();
              expect(find.byType(DonWidget), findsNothing);
            }
          }
        });
        testWidgets(
            'single-ticket status navigation $language $brightness $width',
            (tester) async {
          tester.binding.platformDispatcher.platformBrightnessTestValue =
              brightness;
          addTearDown(tester
              .binding.platformDispatcher.clearPlatformBrightnessTestValue);
          final viewport = Size(width, width == 320 ? 568 : 720);
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final captureKey = GlobalKey();
          var index = 0;
          final data = [
            DataStackStruct(
                boul: '107',
                valeur: 'LOTO 3',
                tirage: 'GEORGIA',
                periode: 'Midi'),
            DataStackStruct(
                boul: '09•30',
                valeur: '2 lots',
                tirage: 'FLORIDA',
                periode: 'Soir'),
            DataStackStruct(
                boul: '00X96',
                valeur: 'MARIAGE',
                tirage: 'FLORIDA',
                periode: 'Midi'),
            DataStackStruct(
                boul: '68-12-34',
                valeur: 'BOLOTO',
                tirage: 'NEW YORK',
                periode: 'Soir'),
          ];
          await tester.pumpWidget(ChangeNotifierProvider.value(
            value: FFAppState(),
            child: RepaintBoundary(
              key: captureKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: DarkModeTheme().materialTheme,
                themeMode: ThemeMode.dark,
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
                home: Scaffold(
                  body: StatefulBuilder(
                      builder: (_, change) => BingoStatusFrame(
                            onPreviousStory: () => change(() => index--),
                            onNextStory: () => change(() => index++),
                            onClose: () {},
                            storyCount: data.length,
                            currentStoryIndex: index,
                            progressAnimation:
                                const AlwaysStoppedAnimation(.15),
                            onReaction: (_) {},
                            onCommentPressed: () {},
                            publishedAt: DateTime(2026, 11, 29),
                            child: BingoShareableStory(
                                result: data[index], navigationBehind: true),
                          )),
                ),
              ),
            ),
          ));
          await tester
              .runAsync(() async => Future<void>.delayed(Duration.zero));
          await tester.pump();
          await tester.runAsync(() async {
            final context = tester.element(find.byType(BingoBallBackdrop));
            await BingoBallBackdrop.preload(context);
            await precacheImage(
                const AssetImage('assets/images/bingo/story_ticket.webp'),
                context);
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1300));
          final effect = find.byKey(const ValueKey('bingo-screen-confetti'));
          final button = find.byKey(const ValueKey('bingo-story-share'));
          final frame =
              tester.getRect(find.byKey(const ValueKey('bingo-status-frame')));
          final sound = find.byKey(const ValueKey('story-sound-toggle'));
          expect(sound.hitTestable(), findsOneWidget);
          expect(
              find.byTooltip({
                'fr': 'Couper le son',
                'en': 'Mute',
                'cr': 'Koupe son an',
              }[language]!),
              findsOneWidget);
          expect(
              tester.getRect(sound).overlaps(tester
                  .getRect(find.byKey(const ValueKey('bingo-story-header')))),
              isFalse);
          expect(tester.getRect(find.byType(BingoStoryBackdrop)), frame);
          // Measure the actual animation. Its IgnorePointer can fill the
          // viewport even if the artwork is clipped to a short strip.
          final confetti =
              find.descendant(of: effect, matching: find.byType(LottieBuilder));
          expect(tester.getRect(confetti), Offset.zero & viewport);
          expect(tester.getRect(effect), Offset.zero & viewport);
          expect(tester.widget<LottieBuilder>(confetti).fit, BoxFit.cover);
          expect(
              find.descendant(
                  of: find.byKey(const ValueKey('bingo-status-frame')),
                  matching: effect),
              findsNothing);
          expect(
              find.descendant(
                  of: button,
                  matching: find.text({
                    'fr': 'Partager le visuel',
                    'en': 'Share image',
                    'cr': 'Pataje imaj la',
                  }[language]!)),
              findsOneWidget);
          expect(
              find.descendant(
                  of: button, matching: find.byIcon(Icons.ios_share_rounded)),
              findsOneWidget);
          // The share button has a single vertical gold gradient. The
          // diagonal streaks belong to selected reactions only.
          final gradients = tester
              .widgetList<Ink>(
                  find.descendant(of: button, matching: find.byType(Ink)))
              .map((ink) => ink.decoration)
              .whereType<BoxDecoration>()
              .map((decoration) => decoration.gradient)
              .whereType<LinearGradient>();
          expect(gradients, hasLength(1));
          expect(gradients.single.begin, Alignment.topCenter);
          expect(gradients.single.end, Alignment.bottomCenter);
          final paper = tester.getRect(find.byType(BingoBallBackdrop).first);
          expect(paper.left, closeTo(frame.left, .01));
          expect(paper.right, closeTo(frame.right, .01));
          Rect ball(String letter) => tester.getRect(find.descendant(
                of: find.byType(BingoBallBackdrop),
                matching: find.image(
                    AssetImage('assets/images/bingo/story_ball_$letter.webp')),
              ));
          expect(ball('b').left, lessThan(frame.left));
          expect(ball('o').right, greaterThan(frame.right));
          for (final letter in 'bingo'.split('')) {
            expect(paper.contains(ball(letter).center), isTrue);
          }
          final action = tester.getRect(button);
          for (final key in ['bingo-story-like', 'bingo-story-dislike']) {
            final choice = tester.getRect(find.byKey(ValueKey(key)));
            expect(choice.height, action.height);
            expect(choice.top - action.bottom,
                DarkModeTheme().designToken.spacing.sm);
            expect(key == 'bingo-story-like' ? choice.left : choice.right,
                key == 'bingo-story-like' ? action.left : action.right);
          }
          expect(action.top, greaterThanOrEqualTo(paper.bottom));
          expect(action.height, greaterThanOrEqualTo(kMinInteractiveDimension));
          expect((Offset.zero & viewport).contains(action.center), isTrue);
          expect(button.hitTestable(), findsOneWidget);
          final comments = tester
              .getRect(find.byKey(const ValueKey('bingo-story-comment-open')));
          expect(action.bottom, lessThanOrEqualTo(comments.top));
          expect(tester.widget<IgnorePointer>(effect).ignoring, isTrue);
          final cards = find.byType(BingoStoryResultTicket);
          expect(cards, findsOneWidget);
          expect(find.byType(CardSwiper), findsNothing);
          void expectFront(DataStackStruct entry) {
            expect(tester.widget<BingoStoryResultTicket>(cards.last).entry,
                same(entry));
            final layoutKey = entry.boul == '107'
                ? 'bingo-story-inline'
                : 'bingo-story-stacked';
            expect(
                find.descendant(
                    of: cards.last, matching: find.byKey(ValueKey(layoutKey))),
                findsOneWidget);
            expect(
                find.descendant(
                    of: cards.last,
                    matching: find.text(entry.boul, findRichText: true)),
                findsWidgets);
          }

          Future<void> exportFrame(String number) async {
            if (exportDirectory.isEmpty) return;
            final boundary = captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final picture =
                (await tester.runAsync(() => boundary.toImage(pixelRatio: 2)))!;
            final bytes = await tester.runAsync(
                () => picture.toByteData(format: ui.ImageByteFormat.png));
            await tester.runAsync(() async {
              final file = File(
                  '$exportDirectory/$language-${brightness.name}-${width.toInt()}-$number.png');
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
            });
            picture.dispose();
          }

          expectFront(data.first);
          await exportFrame(data.first.boul);
          final card = tester.getRect(find.byType(BingoBallBackdrop));
          final zone = Rect.fromLTRB(card.left, card.top + card.height * .58,
              card.right, card.top + card.height * .92);
          final right = Offset(zone.right - 24, zone.center.dy);
          final left = Offset(zone.left + 24, zone.center.dy);
          for (var i = 1; i < data.length; i++) {
            if (i.isOdd) {
              await tester.tapAt(right);
            } else {
              await tester.flingFrom(right, const Offset(-70, 0), 900);
            }
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
            expectFront(data[i]);
            await exportFrame(data[i].boul);
          }
          await tester.tapAt(left);
          await tester.pump();
          expectFront(data[2]);
          await tester.flingFrom(left, const Offset(70, 0), 900);
          await tester.pump();
          expectFront(data[1]);
          await tester.dragFrom(zone.center, const Offset(0, 40));
          await tester.pump();
          expectFront(data[1]);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 3));
        });
      }
    }
  }
}
