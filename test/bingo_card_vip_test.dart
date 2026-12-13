import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:choloto/app_state.dart';
import 'package:choloto/services/interface_clip.dart';
import 'package:choloto/services/interface_sounds.dart';
import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/autres/bingo/bingo_card_v_i_p/bingo_card_v_i_p_widget.dart';
import 'package:choloto/autres/bingo/bingo/bingo_reaction_button.dart';
import 'package:choloto/autres/bingo/bingo_result_tile.dart';
import 'package:choloto/autres/bingo/stackbingo/stackbingo_widget.dart';
import 'package:choloto/components/vip_prediction_header.dart';
import 'package:choloto/components/draw_result_chip.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as font_testing;

class _Cue extends Fake implements InterfaceClip {
  _Cue(this.name, this.log);
  final String name;
  final List<String> log;
  @override
  bool get ready => true;
  @override
  void play() => log.add(name);
  @override
  void dispose() {}
}

class _SignedInUser extends Fake implements BaseAuthUser {
  @override
  bool get loggedIn => true;
  @override
  bool get isAnonymous => false;
}

class _TestFontManifest extends Fake implements AssetManifest {
  @override
  List<String> listAssets() => [
        '__test_fonts/Inter-Regular.ttf',
        '__test_fonts/Raleway-Black.ttf',
        '__test_fonts/ChangaOne-Regular.ttf',
        '__test_fonts/Inter-Light.ttf',
        '__test_fonts/Inter-Medium.ttf',
        '__test_fonts/Inter-Black.ttf',
        '__test_fonts/Inter-SemiBold.ttf',
        '__test_fonts/Inter-Bold.ttf',
      ];
}

// Verifies the VIP-only compact entry and its expand/collapse interaction.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  const exportDirectory = String.fromEnvironment('BINGO_VIP_VISUAL_DIR');
  const interFont = String.fromEnvironment('VIP_INTER_FONT');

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
    await GoogleFonts.pendingFonts([
      for (final weight in [
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700
      ])
        GoogleFonts.inter(fontWeight: weight),
      GoogleFonts.raleway(fontWeight: FontWeight.w900),
      GoogleFonts.changaOne(),
    ]);
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.cloud_firestore_platform_interface.FirebaseFirestoreHostApi.querySnapshot',
      (_) async =>
          const StandardMessageCodec().encodeMessage(['bingo-vip-test']),
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel(
          'plugins.flutter.io/firebase_firestore/query/bingo-vip-test'),
      (_) async => null,
    );
  });

  for (final language in ['fr', 'en', 'cr']) {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      for (final (width, scale) in const [
        (320.0, 1.0),
        (390.0, 1.0),
        (1280.0, 1.0),
        (320.0, 2.0)
      ]) {
        testWidgets('VIP Bingo $language $brightness $width scale $scale',
            (tester) async {
          tester.binding.platformDispatcher.platformBrightnessTestValue =
              brightness;
          addTearDown(tester
              .binding.platformDispatcher.clearPlatformBrightnessTestValue);
          tester.view.physicalSize = Size(width, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          currentUser = _SignedInUser();
          addTearDown(() => currentUser = null);
          FFAppState.reset();
          final captureKey = GlobalKey();
          final cues = <String>[];
          final soundOn = brightness == Brightness.dark;
          final reduced = width == 320 && scale == 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(disableAnimations: reduced);
          addTearDown(
              tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
          final strings = FFLocalizations(Locale(language));
          await tester.pumpWidget(ChangeNotifierProvider.value(
              value: FFAppState(),
              child: InterfaceSounds(
                enabled: soundOn,
                createClip: (name) => _Cue(name, cues),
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
                    home: Builder(
                        builder: (context) => Scaffold(
                              backgroundColor: FlutterFlowTheme.of(context)
                                  .primaryBackground,
                              body: SingleChildScrollView(
                                  child: Column(children: [
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 376),
                                        child: const BingoCardVIPWidget())),
                                VipPredictionHeader(
                                  label: strings.getText('vipproblb'),
                                  percentage: '85%',
                                ),
                              ])),
                            )),
                  ),
                ),
              )));
          await tester
              .runAsync(() async => Future<void>.delayed(Duration.zero));
          await tester.pump();
          final card = find.byType(BingoCardVIPWidget);
          final toggle = find.byKey(const ValueKey('bingo-vip-toggle'));
          final context = tester.element(card);
          final pass = FlutterFlowTheme.of(context).designToken.vip.pass;
          await tester.runAsync(() => Future.wait([
                if (pass.image != null)
                  precacheImage(pass.image!.image, context),
                for (final letter in 'bingo'.split(''))
                  precacheImage(
                      AssetImage('assets/images/bingo/story_ball_$letter.webp'),
                      context),
              ]));
          await tester.pump();
          final letters =
              find.descendant(of: toggle, matching: find.byType(Image));
          expect(letters, findsNWidgets(5));
          final first = find.byKey(const ValueKey('bingo-letter-b'));
          final last = find.byKey(const ValueKey('bingo-letter-o'));
          final b = tester.getCenter(first);
          final o = tester.getCenter(last);
          await tester.pump(const Duration(milliseconds: 240));
          expect(tester.getCenter(first).dy,
              reduced ? equals(b.dy) : lessThan(b.dy));
          expect(tester.getCenter(last), o);
          await tester.pumpAndSettle();
          expect(tester.getCenter(first), b);
          expect(tester.getCenter(last), o);
          expect(cues, isEmpty);
          void checkFrame() {
            final rim = find.byKey(const ValueKey('bingo-vip-rim'));
            final surface = find.byKey(const ValueKey('bingo-vip-surface'));
            final box =
                tester.widget<DecoratedBox>(rim).decoration as BoxDecoration;
            final clip = tester.widget<ClipRRect>(surface);
            final bounds = tester.getRect(rim);
            final inner = tester.getRect(surface);
            final inset = inner.left - bounds.left;
            final radius = FlutterFlowTheme.of(context).designToken.radius.lg;
            expect(box.borderRadius, BorderRadius.circular(radius));
            expect(inset, greaterThan(0));
            expect(inner, bounds.deflate(inset));
            expect(clip.borderRadius, BorderRadius.circular(radius - inset));
            expect(clip.clipBehavior, Clip.antiAlias);
            expect(
                find.descendant(of: surface, matching: toggle), findsOneWidget);
          }

          void checkToggle(bool expanded) {
            checkFrame();
            final header = tester.widget<Semantics>(toggle);
            expect(header.properties.expanded, expanded);
            expect(
                header.properties.label, strings.getText('bingo_story_label'));
            expect(header.properties.hint,
                strings.getText(expanded ? 'bngreduce' : 'bngexpand'));
            expect(find.text(strings.getText('bngexpand')), findsNothing);
            expect(find.text(strings.getText('bngreduce')), findsNothing);
            expect(tester.getSize(toggle).height,
                greaterThanOrEqualTo(kMinInteractiveDimension));
          }

          checkToggle(false);
          expect(find.byType(StackbingoWidget), findsNothing);
          expect(tester.getSize(find.byType(BingoCardVIPWidget)).height,
              lessThanOrEqualTo(64));
          expect(tester.takeException(), isNull);

          Future<void> capture(String state) async {
            if (exportDirectory.isEmpty) return;
            final boundary = captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final picture = (await tester.runAsync(() => boundary.toImage()))!;
            final bytes = await tester.runAsync(
                () => picture.toByteData(format: ui.ImageByteFormat.png));
            await tester.runAsync(() async {
              final prefix = scale > 1 ? 'large-' : '';
              final file = File(
                  '$exportDirectory/$prefix$language-${brightness.name}-${width.toInt()}-$state.png');
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
            });
            picture.dispose();
          }

          await capture('collapsed');
          // The whole header, including its logo, opens the details.
          await tester.tapAt(b);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          checkFrame();
          await tester.pump(const Duration(milliseconds: 150));
          checkToggle(true);
          expect(cues, soundOn ? ['audios/ui_vip.wav'] : isEmpty);
          expect(find.byType(StackbingoWidget), findsOneWidget);
          expect(find.text(strings.getText('ch00aogu')), findsOneWidget);
          expect(find.byIcon(Icons.thumbs_up_down_outlined), findsOneWidget);
          expect(find.text(strings.getText('bingo_story_like')), findsNothing);
          // Exercise both the single result and the complete three-card deck.
          final stacked = width == 390 || scale > 1;
          tester.binding.defaultBinaryMessenger.handlePlatformMessage(
            'plugins.flutter.io/firebase_firestore/query/bingo-vip-test',
            const StandardMethodCodec().encodeSuccessEnvelope([
              [
                [
                  'bingo/test',
                  {
                    'dataStack': [
                      {
                        'boul': '12',
                        'valeur': '1er lot',
                        'tirage': 'Florida',
                        'periode': 'Soir'
                      },
                      if (stacked) ...[
                        {'boul': '42', 'tirage': 'New York'},
                        {'boul': '81', 'tirage': 'Tennessee'},
                      ],
                    ]
                  },
                  [false, false]
                ]
              ],
              [],
              [false, false],
            ]),
            (_) {},
          );
          await tester.pump();
          await tester
              .runAsync(() async => Future<void>.delayed(Duration.zero));
          await tester.pumpAndSettle();
          final chip = find.widgetWithText(DrawResultChip, '12');
          expect(tester.getSize(chip).width, 58);
          final tiles = find.byType(BingoResultTile);
          expect(tiles, findsNWidgets(stacked ? 3 : 1));
          final reaction =
              tester.getTopLeft(find.byType(BingoReactionButton)).dy;
          for (final tile in tiles.evaluate()) {
            final bounds = tester.getRect(find.byWidget(tile.widget));
            expect(reaction - bounds.bottom, greaterThanOrEqualTo(7.99));
          }
          expect(find.byKey(const ValueKey('bingo-coin-shine')),
              reduced ? findsNothing : findsOneWidget);
          expect(find.text('Florida'), findsOneWidget);
          expect(find.textContaining('Soir'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await capture('expanded');
          if (stacked) {
            await tester.drag(chip, const Offset(-160, 0));
            await tester.pumpAndSettle();
            expect(tester.widget<BingoResultTile>(tiles.last).entry.boul, '42');
            checkFrame();
          }
          await tester.tap(find.byType(BingoReactionButton));
          await tester.pumpAndSettle();
          expect(
              find.text(strings.getText('bingo_story_like')), findsOneWidget);
          expect(find.text(strings.getText('bingo_story_dislike')),
              findsOneWidget);
          expect(tester.takeException(), isNull);
          await capture('reaction-menu');
          await tester.tapAt(const Offset(4, 4));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('bingo-vip-chevron')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.byType(StackbingoWidget), findsNothing);
          expect(tester.getSize(find.byType(BingoCardVIPWidget)).height,
              lessThanOrEqualTo(64));
          expect(tester.takeException(), isNull);
          checkToggle(false);
          expect(cues, soundOn ? ['audios/ui_vip.wav'] : isEmpty);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  }
}
