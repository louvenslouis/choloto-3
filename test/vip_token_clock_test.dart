import 'dart:async';

import 'package:choloto/croix/croix_history_service.dart';
import 'package:choloto/services/vip_clock.dart';
import 'package:choloto/settings/upgrade/subscription_transaction.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

class _Auth extends FirebaseAuthPlatform {
  final users = StreamController<UserPlatform?>.broadcast();

  @override
  Stream<UserPlatform?> userChanges() => users.stream;
  @override
  FirebaseAuthPlatform delegateFor(
          {required FirebaseApp app, Persistence? persistence}) =>
      this;
  @override
  FirebaseAuthPlatform setInitialValues(
          {Object? currentUser, String? languageCode}) =>
      this;
  @override
  UserPlatform? currentUser;
}

class _Profiles extends FirebaseFirestorePlatform {
  final listens = <String>[];

  @override
  FirebaseFirestorePlatform delegateFor(
          {required FirebaseApp app, required String databaseId}) =>
      this;

  @override
  DocumentReferencePlatform doc(String path) => _Profile(this, path);
}

class _Profile extends DocumentReferencePlatform {
  _Profile(super.firestore, super.path);

  @override
  Stream<DocumentSnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) {
    (firestore as _Profiles).listens.add(path);
    return const Stream.empty();
  }
}

class _MultiFactor extends MultiFactorPlatform {
  _MultiFactor(super.auth);
}

class _Token extends IdTokenResult {
  _Token(String subject, DateTime? issued)
      : super(PigeonIdTokenResult(
          token: 'test-token',
          claims: {'sub': subject},
          authTimestamp: DateTime.utc(2020).millisecondsSinceEpoch,
          issuedAtTimestamp: issued?.millisecondsSinceEpoch,
        ));
}

class _Member extends UserPlatform {
  _Member(_Auth auth, {String uid = 'member', bool guest = false})
      : super(
            auth,
            _MultiFactor(auth),
            PigeonUserDetails(
                userInfo: PigeonUserInfo(
                    uid: uid, isAnonymous: guest, isEmailVerified: true),
                providerData: []));

  final requests = <bool>[];
  final response = Completer<IdTokenResult>();

  @override
  Future<IdTokenResult> getIdTokenResult(bool forceRefresh) {
    requests.add(forceRefresh);
    return response.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  final auth = _Auth();
  final issued = DateTime.utc(2050, 1, 10);
  setUpAll(() async {
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = auth;
  });
  tearDownAll(auth.users.close);

  testWidgets('a token change never reopens the Croix profile listener',
      (tester) async {
    final profiles = _Profiles();
    FirebaseFirestorePlatform.instance = profiles;
    final member = auth.currentUser = _Member(auth);
    final clock = VipClock();
    addTearDown(clock.dispose);
    final startup = clock.start();
    expect(profiles.listens, isEmpty);
    // An unusually slow response can finish after the page already opened.
    await tester.pump(const Duration(seconds: 2));
    await startup;
    final listener = watchCroixHistoryMember().listen((_) {});
    auth.users.add(member);
    await tester.pump();
    expect(profiles.listens, ['user/member']);
    member.response.complete(_Token(member.uid, issued));
    auth.users.add(_Member(auth));
    await tester.pump();
    expect(clock.now, isNotNull);
    expect(profiles.listens, ['user/member']);
    auth.users.add(_Member(auth, uid: 'next'));
    await tester.pump();
    expect(profiles.listens, ['user/member', 'user/next']);
    unawaited(listener.cancel());
    await tester.pump();
  });

  test('one forced refresh per cold start, shared with the auth listener',
      () async {
    final member = auth.currentUser = _Member(auth);
    for (var launch = 1; launch <= 2; launch++) {
      var elapsed = Duration.zero;
      final clock =
          VipClock(elapsed: () => elapsed, wallTime: () => DateTime.utc(1990));
      addTearDown(clock.dispose);
      final start = clock.start();
      final restored = clock.onSession(member.uid);
      if (launch == 1) {
        expect(clock.now, isNull);
        member.response.complete(_Token(member.uid, issued.toLocal()));
      }
      await Future.wait([start, restored]);
      final upperBound = issued.add(const Duration(seconds: 1));
      expect(clock.now, upperBound);
      elapsed = const Duration(minutes: 30);
      await clock.onSession(member.uid);
      expect(clock.now, upperBound.add(elapsed));
      expect(member.requests, List.filled(launch, true));
    }
  });

  test('signed out, anonymous and unrelated users never request a token',
      () async {
    final clock = VipClock();
    addTearDown(clock.dispose);
    auth.currentUser = null;
    await clock.start();
    final guest = auth.currentUser = _Member(auth, guest: true);
    await clock.start();
    expect(guest.requests, isEmpty);
    expect(clock.now, isNull);
    final member = auth.currentUser = _Member(auth);
    await clock.onSession('different');
    expect(member.requests, isEmpty);
    expect(clock.now, isNull);
    await clock.onSession(null);
    member.response.complete(_Token(member.uid, issued));
    await clock.onSession(member.uid);
    expect(member.requests, [true]);
    expect(clock.now, isNotNull);
    await clock.onSession(null);
    expect(clock.now, isNull);
  });

  test(
      'a server timestamp on first login cannot briefly unlock VIP or start a payment listener',
      () async {
    final member = auth.currentUser = _Member(auth);
    var elapsed = Duration.zero;
    final clock = VipClock(elapsed: () => elapsed);
    addTearDown(clock.dispose);
    final start = clock.start();
    // Auth rounds down to the second. The profile may be stamped with a more
    // precise time while the token response is still travelling to the app.
    elapsed = const Duration(milliseconds: 350);
    final end = issued.add(const Duration(milliseconds: 1210));
    member.response.complete(_Token(member.uid, issued));
    await start;
    expect(hasActiveVipSubscription(expiration: end, now: clock.now!), isFalse);
    expect(
        shouldWatchSubscriptionTransactions(
            loggedIn: true,
            userUid: member.uid,
            profileEnd: end,
            now: clock.now!),
        isFalse);
  });

  test('a missing or invalid iat or foreign token cannot open VIP', () async {
    for (final token in [
      _Token('member', null),
      _Token('member', DateTime.utc(1970)),
      _Token('other', issued),
    ]) {
      final clock = VipClock();
      addTearDown(clock.dispose);
      final member = auth.currentUser = _Member(auth);
      member.response.complete(token);
      await clock.start();
      expect(clock.failed, isTrue);
      expect(clock.now, isNull);
    }
  });

  test('a session can change before the auth stream delivers the new UID',
      () async {
    final clock = VipClock();
    addTearDown(clock.dispose);
    final member = auth.currentUser = _Member(auth);
    final startup = clock.start();
    auth.currentUser = _Member(auth, uid: 'other');
    member.response.complete(_Token(member.uid, issued));
    await startup;
    expect(clock.now, isNull);
  });

  testWidgets('slow startup releases the app and keeps one pending sync',
      (tester) async {
    final member = auth.currentUser = _Member(auth);
    final clock = VipClock();
    addTearDown(clock.dispose);
    final startup = clock.start();
    await tester.pump(const Duration(seconds: 2));
    await startup;
    expect(clock.now, isNull);
    final pending = clock.onSession(member.uid);
    member.response.complete(_Token(member.uid, issued));
    await tester.pump();
    await pending;
    expect(clock.now, isNotNull);
    expect(member.requests, [true]);
  });
}
