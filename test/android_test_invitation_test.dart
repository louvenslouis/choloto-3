import 'package:choloto/autres/home/android_test_browser.dart';
import 'package:choloto/autres/home/android_test_art.dart';
import 'package:choloto/autres/home/android_test_invitation.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late AndroidTestInvitation invitation;
  const email = 'member@gmail.com';
  const join = ValueKey('play-test-join');
  const later = ValueKey('play-test-later');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    invitation = AndroidTestInvitation(prefs, 'member1');
  });

  test('no invitation in a native app or for a non-Gmail account', () {
    expect(canOfferPlayTest, isFalse);
    for (final value in [null, '', 'member@example.org', 'a@gmail.com.test']) {
      expect(invitation.isDue(value, DateTime.now()), isFalse);
    }
    expect(invitation.isDue(' Member@GMAIL.com ', DateTime.now()), isTrue);
  });

  Future<BuildContext> home(WidgetTester tester,
      {bool selected = true, String locale = 'fr', double scale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      theme: DarkModeTheme().materialTheme,
      locale: Locale(locale),
      supportedLocales: FFLocalizations.languages().map((l) => Locale(l)),
      localizationsDelegates: const [
        FFLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FallbackMaterialLocalizationDelegate(),
        FallbackCupertinoLocalizationDelegate(),
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale), disableAnimations: true),
        child: child!,
      ),
      home: TickerMode(enabled: selected, child: const Scaffold()),
    ));
    await tester.pumpAndSettle();
    return tester.element(find.byType(Scaffold));
  }

  testWidgets('inactive home and another dialog take priority', (tester) async {
    final hidden = await home(tester, selected: false);
    await invitation.show(hidden);
    expect(find.byType(AndroidTestDialog), findsNothing);
    final active = await home(tester);
    showDialog<void>(context: active, builder: (_) => const Dialog());
    await tester.pumpAndSettle();
    await invitation.show(active);
    expect(find.byType(AndroidTestDialog), findsNothing);
    expect(invitation.isDue(email, DateTime.now()), isTrue);
  });

  testWidgets('the phone moves, then stays still with reduced motion',
      (tester) async {
    Future<void> render(bool reduced) async {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: const Center(
              child: SizedBox(width: 320, child: AndroidTestArt())),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 800));
    }

    Matrix4 pose() => tester
        .widget<Transform>(
          find
              .ancestor(
                  of: find.byType(Image), matching: find.byType(Transform))
              .first,
        )
        .transform;
    await render(false);
    final first = pose();
    await tester.pump(const Duration(milliseconds: 800));
    expect(pose(), isNot(first));
    await render(true);
    final still = pose();
    await tester.pump(const Duration(seconds: 1));
    expect(pose(), still);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final locale in FFLocalizations.languages()) {
    testWidgets('Later snoozes one day at large text size in $locale',
        (tester) async {
      final context = await home(tester, locale: locale, scale: 1.5);
      final closed =
          invitation.show(context, open: (_) => fail('Unexpected link'));
      await tester.pumpAndSettle();
      expect(
          find.text(FFLocalizations(Locale(locale)).getText('play_test_title')),
          findsOneWidget);
      for (final key in [join, later]) {
        final button = find.byKey(key);
        await tester.ensureVisible(button);
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.getSize(button).height,
            greaterThanOrEqualTo(kMinInteractiveDimension));
      }
      await tester.tap(find.byKey(later));
      await tester.pumpAndSettle();
      await closed;
      final now = DateTime.now();
      expect(
          invitation.isDue(email, now.add(const Duration(hours: 23))), isFalse);
      expect(invitation.isDue(email, now.add(const Duration(days: 1))), isTrue);
      expect(AndroidTestInvitation(prefs, 'another').isDue(email, now), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('opens the opt-in URL only on tap and allows retry after failure',
      (tester) async {
    final context = await home(tester);
    final links = <Uri>[];
    final closed = invitation.show(context, open: (uri) async {
      links.add(uri);
      if (links.length == 1) throw StateError('private failure');
      return true;
    });
    await tester.pumpAndSettle();
    expect(links, isEmpty);
    await tester.tap(find.byKey(join));
    await tester.pumpAndSettle();
    expect(links.single.toString(),
        'https://play.google.com/apps/testing/com.mycompany.choloto');
    expect(find.textContaining('private failure'), findsNothing);
    expect(find.textContaining('Impossible'), findsOneWidget);
    expect(invitation.isDue(email, DateTime.now()), isTrue);
    await tester.tap(find.byKey(join));
    await tester.pumpAndSettle();
    await closed;
    expect(links, hasLength(2));
    expect(find.byType(AndroidTestDialog), findsNothing);
    expect(
        invitation.isDue(email, DateTime.now().add(const Duration(days: 90))),
        isFalse);
    expect(prefs.getKeys().single, isNot(contains(email)));
  });
}
