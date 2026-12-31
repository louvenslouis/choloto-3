import 'dart:async';

import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/components/launch_logo.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:choloto/main.dart' show AppLaunch;
import 'package:choloto/services/startup_images.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuthUser extends BaseAuthUser {
  _TestAuthUser({
    required this.loggedIn,
    this.isAnonymous = false,
    String? uid,
  }) : _authUserInfo = AuthUserInfo(uid: uid);

  @override
  final bool loggedIn;

  @override
  final bool isAnonymous;

  final AuthUserInfo _authUserInfo;

  @override
  AuthUserInfo get authUserInfo => _authUserInfo;

  @override
  bool get emailVerified => false;

  @override
  Future<void> delete() async {}

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> updateEmail(String email) async {}

  @override
  Future<void> updatePassword(String newPassword) async {}
}

void main() {
  late ImageInfo logo;
  setUpAll(() async => logo = ImageInfo(image: await createTestImage()));
  tearDownAll(() => logo.dispose());

  Future<void> provideLogo(WidgetTester tester,
      {Completer<ImageInfo>? pending}) async {
    final key = await StartupImages.logo.obtainKey(ImageConfiguration.empty);
    final cache = PaintingBinding.instance.imageCache;
    cache.evict(key);
    final frame = pending ?? Completer<ImageInfo>();
    cache.putIfAbsent(key, () => OneFrameImageStreamCompleter(frame.future));
    if (pending == null) {
      frame.complete(logo.clone());
      await tester.pump();
    }
  }

  testWidgets('the first route loads behind a single uninterrupted second',
      (tester) async {
    await provideLogo(tester);
    final application = Completer<Widget>();
    final notifier = AppStateNotifier.createForTesting();
    final router = GoRouter(
      refreshListenable: notifier,
      routes: [
        FFRoute(
          name: 'initial',
          path: '/',
          builder: (_, __) => const SizedBox(key: ValueKey('destination')),
        ).toRoute(notifier),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(AppLaunch(
      application: application.future,
      session: notifier,
      reduceMotion: false,
    ));
    expect(find.byKey(const ValueKey('launch-logo')), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    application.complete(MaterialApp.router(
      routerConfig: router,
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('launch-logo')), findsOneWidget);
    expect(find.byKey(const ValueKey('destination')), findsNothing);
    await tester.pump(const Duration(milliseconds: 80));
    notifier.update(_TestAuthUser(loggedIn: true, uid: 'existing-user'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 819));
    expect(find.byKey(const ValueKey('destination'), skipOffstage: false),
        findsOneWidget);
    expect(find.byKey(const ValueKey('destination')), findsNothing);
    expect(find.byKey(const ValueKey('launch-logo')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump();
    expect(find.byKey(const ValueKey('destination')), findsOneWidget);
    expect(find.byKey(const ValueKey('launch-logo')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one short pass, or a still logo with reduced motion',
      (tester) async {
    await provideLogo(tester);
    Widget launch({required bool reduced}) => MediaQuery(
          data: MediaQueryData(
            size: const Size(320, 568),
            disableAnimations: reduced,
          ),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: LaunchLogo(),
          ),
        );
    await tester.pumpWidget(launch(reduced: false));
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.getSize(find.byKey(const ValueKey('launch-logo'))),
        const Size.square(320));
    // The controller releases its ticker on the first frame past the end.
    await tester.pump(const Duration(milliseconds: 999));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(launch(reduced: false));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(launch(reduced: true));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a late decode still gets a full second and never loops',
      (tester) async {
    final pending = Completer<ImageInfo>();
    await provideLogo(tester, pending: pending);
    final session = AppStateNotifier.createForTesting();
    await tester.pumpWidget(AppLaunch(
      application: Future.value(const SizedBox(key: ValueKey('destination'))),
      session: session,
      reduceMotion: false,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isFalse);
    pending.complete(logo.clone());
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 999));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byKey(const ValueKey('launch-logo')), findsOneWidget);
    session.update(_TestAuthUser(loggedIn: false));
    await tester.pump();
    expect(find.byKey(const ValueKey('destination')), findsOneWidget);
    expect(find.byKey(const ValueKey('launch-logo')), findsNothing);
  });

  for (final reduced in [false, true]) {
    testWidgets('a stalled logo cannot block a ready app, reduced=$reduced',
        (tester) async {
      final pending = Completer<ImageInfo>();
      await provideLogo(tester, pending: pending);
      final session = AppStateNotifier.createForTesting();
      await tester.pumpWidget(AppLaunch(
        application: Future.value(const SizedBox(key: ValueKey('destination'))),
        session: session,
        reduceMotion: reduced,
      ));
      session.update(_TestAuthUser(loggedIn: true, uid: 'existing-user'));
      await tester.pump();
      if (!reduced) await tester.pump(LaunchLogo.duration);
      await tester.pump();
      expect(find.byKey(const ValueKey('destination')), findsOneWidget);
      pending.complete(logo.clone());
      await tester.pump();
      expect(find.byType(LaunchLogo), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a missing logo yields to the app without waiting for a timer',
      (tester) async {
    final pending = Completer<ImageInfo>();
    await provideLogo(tester, pending: pending);
    final session = AppStateNotifier.createForTesting();
    await tester.pumpWidget(AppLaunch(
      application: Future.value(const SizedBox(key: ValueKey('destination'))),
      session: session,
      reduceMotion: false,
    ));
    pending.completeError(StateError('unavailable'));
    await tester.pump();
    await tester.pump();
    expect(find.text('CHOLOTO'), findsOneWidget);
    session.update(_TestAuthUser(loggedIn: false));
    await tester.pump();
    expect(find.byKey(const ValueKey('destination')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('turning motion back on does not replay the opening',
      (tester) async {
    await provideLogo(tester);
    final session = AppStateNotifier.createForTesting();
    final app = AppLaunch(
      application: Future.value(const SizedBox(key: ValueKey('destination'))),
      session: session,
      reduceMotion: false,
    );
    Widget withMotion(bool enabled) => MediaQuery(
        data: MediaQueryData(disableAnimations: !enabled), child: app);
    await tester.pumpWidget(withMotion(false));
    expect(tester.hasRunningAnimations, isFalse);
    session.update(_TestAuthUser(loggedIn: true, uid: 'restored'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('destination')), findsOneWidget);
    await tester.pumpWidget(withMotion(true));
    expect(find.byType(LaunchLogo), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  test('reveals home as soon as a restored authenticated session arrives', () {
    final notifier = AppStateNotifier.createForTesting();
    var notificationCount = 0;
    notifier.addListener(() => notificationCount += 1);

    expect(notifier.loading, isTrue);

    notifier.update(_TestAuthUser(loggedIn: true, uid: 'existing-user'));

    expect(notifier.loading, isFalse);
    expect(notifier.loggedIn, isTrue);
    expect(notifier.initiallyLoggedIn, isTrue);
    expect(notificationCount, 1);
  });

  test('reveals authentication only after the signed-out state resolves', () {
    final notifier = AppStateNotifier.createForTesting();

    expect(notifier.loading, isTrue);

    notifier.update(_TestAuthUser(loggedIn: false));

    expect(notifier.loading, isFalse);
    expect(notifier.loggedIn, isFalse);
    expect(notifier.initiallyLoggedIn, isFalse);
  });

  test('anonymous support session does not unlock the member application', () {
    final notifier = AppStateNotifier.createForTesting();

    notifier.update(
      _TestAuthUser(
        loggedIn: true,
        isAnonymous: true,
        uid: 'anonymous-support-guest',
      ),
    );

    expect(notifier.loading, isFalse);
    expect(notifier.loggedIn, isFalse);
    expect(notifier.initiallyLoggedIn, isFalse);
  });

  test('anonymous support identity remains a private Firebase session', () {
    final previousUser = currentUser;
    addTearDown(() => currentUser = previousUser);
    currentUser = _TestAuthUser(
      loggedIn: true,
      isAnonymous: true,
      uid: 'anonymous-support-guest',
    );

    expect(hasFirebaseSession, isTrue);
    expect(currentUserIsAnonymous, isTrue);
    expect(loggedIn, isFalse);
  });
}
