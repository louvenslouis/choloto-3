import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/main.dart';
import 'package:choloto/croix/croix_widget.dart';
import 'package:choloto/tirages/tirages/tirages_widget.dart';
import 'package:choloto/components/poster_share.dart';
import 'package:choloto/community/community_story_link.dart';
import 'package:choloto/community/community_story_viewer.dart';
import 'package:choloto/autres/home/home_widget.dart';
import 'package:choloto/services/interface_clip.dart';
import 'package:choloto/services/interface_sounds.dart';
import 'package:choloto/services/push_notification_service.dart';
import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:choloto/tchala/tchala_data_repository.dart';
import 'package:choloto/tchala/tchala_widget.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _Visitor extends Fake implements BaseAuthUser {
  @override
  bool get loggedIn => false;
}

class _TabClip extends Fake implements InterfaceClip {
  _TabClip(this.asset, this.log);
  final String asset;
  final List<String> log;
  @override
  bool get ready => true;
  @override
  void play() => log.add(asset);
  @override
  void dispose() {}
}

Widget _navigationApp({
  required Locale locale,
  required ThemeMode themeMode,
  required String initialPage,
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
    home: NavBarPage(
      initialPage: initialPage,
      page: const ColoredBox(
        key: ValueKey('navigation-test-page'),
        color: Colors.transparent,
      ),
    ),
  );
}

Future<void> _pumpAtSize(
  WidgetTester tester, {
  required Size size,
  Locale locale = const Locale('fr'),
  ThemeMode themeMode = ThemeMode.dark,
  String initialPage = 'VIP',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    _navigationApp(
        locale: locale, themeMode: themeMode, initialPage: initialPage),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });

  testWidgets(
      'home changes navigation at the tablet breakpoint without replacing the page',
      (tester) async {
    await _pumpAtSize(tester, size: const Size(766, 900), initialPage: 'Home');
    final pageFinder = find.byKey(const ValueKey('navigation-test-page'));
    final pageElement = tester.element(pageFinder);
    expect(
        tester
            .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
            .currentIndex,
        0);
    tester.view.physicalSize = const Size(767, 900);
    await tester.pumpAndSettle();
    expect(tester.element(pageFinder), same(pageElement));
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(
        find.byKey(const ValueKey('home-desktop-navigation')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-header-logo')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-header-actions')), findsOneWidget);
    for (final name in ['Home', 'Tirages', 'VIP', 'Tchala']) {
      expect(find.byKey(ValueKey('desktop-tab-$name')).hitTestable(),
          findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Tchala in the home header selects its existing tab',
      (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
      (_) async => const StandardMessageCodec().encodeMessage([null]),
    );
    await _pumpAtSize(tester, size: const Size(1440, 900), initialPage: 'Home');
    await tester.tap(find.byKey(const ValueKey('desktop-tab-Tchala')));
    await tester.pump();
    expect(find.byType(TchalaWidget), findsOneWidget);
    final tab = tester
        .widget<TextButton>(find.byKey(const ValueKey('desktop-tab-Tchala')));
    expect(tab.style!.foregroundColor!.resolve({}),
        DarkModeTheme().designToken.home.statsAccent);
    expect(find.byKey(const ValueKey('tchala-desktop-navigation')),
        findsOneWidget);
    final pages =
        tester.widget<IndexedStack>(find.byType(IndexedStack)).children;
    expect((pages.first as TickerMode).enabled, isFalse);
    expect(pages.last, isA<TchalaWidget>());
    expect(find.byKey(const ValueKey('home-desktop-navigation')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a visitor following a Bingo push gets the Home tab with that story',
      (tester) async {
    final notifier = AppStateNotifier.createForTesting()
      ..user = _Visitor()
      ..stopShowingSplashImage();
    final router = createRouter(notifier);
    addTearDown(router.dispose);
    final link = webPushRoute({'type': 'new_bingo', 'bingoId': 'tirage & 1'},
        signedInUid: null)!;
    final matches = router.configuration.findMatch(link);
    final route = matches.last.route as GoRoute;
    final state = router.configuration.buildTopLevelGoRouterState(matches);
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    expect(await route.redirect!(context, state), isNull);
    final page = route.pageBuilder!(context, state) as MaterialPage;
    final shell = page.child as NavBarPage;
    expect(shell.initialPage, 'Home');
    expect((shell.page as HomeWidget).bingoId, 'tirage & 1');
  });

  testWidgets('tracked posters preserve guest destinations and Home tabs',
      (tester) async {
    final notifier = AppStateNotifier.createForTesting()
      ..user = _Visitor()
      ..stopShowingSplashImage();
    final router = createRouter(notifier);
    addTearDown(router.dispose);
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    const ref = '57c261ff-77e7-4d41-b28e-9a24a2922674';
    for (final path in [
      '/home?ref=$ref',
      '/home?bingoId=abc&ticket=2&ref=$ref',
      '/resultats?drawId=ny&ref=$ref',
      '/croix?croixId=edition&ref=$ref'
    ]) {
      final matches = router.configuration.findMatch(path);
      final route = matches.last.route as GoRoute;
      final state = router.configuration.buildTopLevelGoRouterState(matches);
      expect(await route.redirect!(context, state), isNull);
      final page = route.pageBuilder!(context, state) as MaterialPage;
      if (path.startsWith('/croix')) {
        expect((page.child as CroixWidget).croixId, 'edition');
      } else if (path.startsWith('/resultats')) {
        final shell = page.child as NavBarPage;
        expect(shell.initialPage, 'Tirages');
        expect((shell.page as TiragesWidget).drawId, 'ny');
      } else {
        final shell = page.child as NavBarPage;
        expect(shell.initialPage, 'Home');
        if (path.contains('bingoId')) {
          expect((shell.page as HomeWidget).bingoId, 'abc');
          expect((shell.page as HomeWidget).bingoTicket, 2);
        }
      }
    }
  });

  testWidgets('poster download offers the exact link in all locales',
      (tester) async {
    final link = Uri.parse('https://app.choloto.com/croix?ref=abc');
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    for (final entry in const {
      'fr': 'Copier le lien',
      'en': 'Copy link',
      'cr': 'Kopye lyen an'
    }.entries) {
      for (final size in [const Size(320, 568), const Size(1280, 800)]) {
        copied = null;
        await _pumpAtSize(tester, size: size, locale: Locale(entry.key));
        final context =
            tester.element(find.byKey(const ValueKey('navigation-test-page')));
        ScaffoldMessenger.of(context)
            .showSnackBar(posterDownloadNotice(context, link));
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
        expect(copied, isNull);
        await tester.tap(find.text(entry.value));
        await tester.pumpAndSettle();
        expect(copied, link.toString());
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('a shared community link opens the exact story for a visitor',
      (tester) async {
    final notifier = AppStateNotifier.createForTesting()
      ..user = _Visitor()
      ..stopShowingSplashImage();
    final router = createRouter(notifier);
    addTearDown(router.dispose);
    final link = communityStoryShareUri('sample-story');
    expect(link.host, 'app.choloto.com');
    final matches = router.configuration.findMatch(link.toString());
    final route = matches.last.route as GoRoute;
    final state = router.configuration.buildTopLevelGoRouterState(matches);
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    expect(await route.redirect!(context, state), isNull);
    final page = route.pageBuilder!(context, state) as MaterialPage;
    final viewer = page.child as CommunityStoryViewer;
    expect(viewer.initialStoryId, 'sample-story');
    expect(viewer.shareUri('sample-story'), link);
  });

  testWidgets(
      'Tirages keeps its selection and page across the header breakpoint',
      (tester) async {
    await _pumpAtSize(tester,
        size: const Size(766, 900), initialPage: 'Tirages');
    final page = find.byKey(const ValueKey('navigation-test-page'));
    final element = tester.element(page);
    expect(
        tester
            .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
            .currentIndex,
        1);

    tester.view.physicalSize = const Size(767, 900);
    await tester.pumpAndSettle();
    expect(tester.element(page), same(element));
    expect(find.byKey(const ValueKey('tirages-desktop-navigation')),
        findsOneWidget);
    final palette = FlutterFlowTheme.of(element);
    Color? colorOf(String tab) => tester
        .widget<TextButton>(
          find.byKey(ValueKey('desktop-tab-$tab')).hitTestable(),
        )
        .style!
        .foregroundColor!
        .resolve({});
    expect(colorOf('Tirages'), palette.designToken.home.statsAccent);
    expect(colorOf('Home'), palette.primaryText);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets(
      'Saints route opens the calendar and back restores Tchala symbols',
      (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
      (_) async => const StandardMessageCodec().encodeMessage([null]),
    );
    await tester.runAsync(() => tchalaDataRepository.reload());
    Future<void> settleRoute() async {
      await tester.pump();
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    final notifier = AppStateNotifier.createForTesting()
      ..user = _Visitor()
      ..stopShowingSplashImage();
    final router = createRouter(notifier)..goNamed(TchalaWidget.routeName);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: router,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: const [
        FFLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ));
    await settleRoute();
    int tab() => tester.widget<TabBar>(find.byType(TabBar)).controller!.index;
    expect(tab(), 0);
    router.pushNamed(TchalaWidget.saintsRouteName);
    await settleRoute();
    expect(tab(), 1);
    expect(find.text('Rechercher un saint ou une date'), findsOneWidget);
    expect(find.byKey(const ValueKey('saints-focus')), findsOneWidget);
    router.pop();
    await settleRoute();
    expect(tab(), 0);
    expect(tester.takeException(), isNull);
  });

  for (final reduced in [false, true]) {
    testWidgets('mobile tab feedback plays once, reduced motion $reduced',
        (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_analytics_platform_interface.FirebaseAnalyticsHostApi.logEvent',
        (_) async => const StandardMessageCodec().encodeMessage([null]),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final log = <String>[];
      await tester.pumpWidget(InterfaceSounds(
        enabled: true,
        createClip: (asset) => _TabClip(asset, log),
        child: _navigationApp(
            locale: const Locale('fr'),
            themeMode: ThemeMode.dark,
            initialPage: 'Home'),
      ));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      final target = find.byIcon(Icons.menu_book_outlined);
      await tester.tap(target);
      await tester.pump();
      expect(log, ['audios/ui_tab.wav']);
      final selection = find.byKey(const ValueKey('nav-pop-14smzvpm'));
      double scale() => tester
          .widget<Transform>(find
              .descendant(of: selection, matching: find.byType(Transform))
              .first)
          .transform
          .entry(0, 0);
      expect(scale(), reduced ? equals(1.0) : lessThan(1.0));
      await tester.pump(const Duration(milliseconds: 350));
      expect(scale(), 1.0);
      await tester.tap(target);
      // Navigation feedback ends independently of the catalogue's loading state.
      await tester.pump(const Duration(milliseconds: 350));
      expect(scale(), 1.0);
      expect(log, hasLength(1));
      expect(find.byType(TchalaWidget), findsOneWidget);
    });
  }

  testWidgets('keeps bottom navigation on a small phone', (tester) async {
    await _pumpAtSize(tester, size: const Size(320, 568));

    expect(
      find.byKey(const ValueKey('primary-bottom-navigation')),
      findsOneWidget,
    );
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      tester
          .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
          .currentIndex,
      2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps bottom navigation on tablet portrait', (tester) async {
    await _pumpAtSize(tester, size: const Size(600, 900));

    expect(
      find.byKey(const ValueKey('primary-bottom-navigation')),
      findsOneWidget,
    );
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    for (final themeMode in const [ThemeMode.dark, ThemeMode.light]) {
      for (final size in const [Size(800, 600), Size(1440, 900)]) {
        testWidgets(
          'VIP shares the horizontal tab bar in ${locale.languageCode} '
          'with ${themeMode.name} appearance at ${size.width}',
          (tester) async {
            await _pumpAtSize(tester,
                size: size, locale: locale, themeMode: themeMode);
            final bar = find.byKey(const ValueKey('vip-desktop-navigation'));
            final strings = FFLocalizations(locale);

            expect(bar, findsOneWidget);
            expect(find.byType(BottomNavigationBar), findsNothing);
            expect(
                find.byKey(const ValueKey('home-header-logo')), findsOneWidget);
            for (final tab in const {
              'Home': 'uer2q4no',
              'Tirages': 'wakkucok',
              'VIP': 'xj2saev3',
              'Tchala': '14smzvpm',
            }.entries) {
              final command = find.byKey(ValueKey('desktop-tab-${tab.key}'));
              expect(command.hitTestable(), findsOneWidget);
              expect(
                  find.descendant(
                      of: command,
                      matching: find.text(strings.getText(tab.value))),
                  findsOneWidget);
            }
            final selected = tester.widget<TextButton>(
                find.byKey(const ValueKey('desktop-tab-VIP')));
            expect(selected.style!.foregroundColor!.resolve({}),
                DarkModeTheme().designToken.home.amethystGlow);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
