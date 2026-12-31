import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/components/launch_logo.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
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
  testWidgets('the launch artwork yields to the initial route mid-animation',
      (tester) async {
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
    await tester.pumpWidget(MaterialApp.router(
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
    await tester.pump();
    expect(find.byKey(const ValueKey('destination')), findsOneWidget);
    expect(find.byKey(const ValueKey('launch-logo')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one short pass, or a still logo with reduced motion',
      (tester) async {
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
    await tester.pump(const Duration(milliseconds: 817));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(launch(reduced: false));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(launch(reduced: true));
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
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
