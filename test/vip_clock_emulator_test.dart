@TestOn('browser')
library;

import 'package:choloto/backend/backend.dart';
import 'package:choloto/services/vip_clock.dart';
import 'package:choloto/settings/upgrade/subscription_transaction.dart';
import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_web/firebase_auth_web.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('restored session refreshes a valid token before reading the profile',
      () async {
    FirebaseCoreWeb.registerWith(webPluginRegistrar);
    FirebaseAuthWeb.registerWith(webPluginRegistrar);
    FirebaseFirestoreWeb.registerWith(webPluginRegistrar);
    await Firebase.initializeApp(
        options: const FirebaseOptions(
      apiKey: 'demo-key',
      projectId: 'demo-choloto',
      messagingSenderId: '123',
      appId: '1:123:web:demo',
      authDomain: 'demo-choloto.firebaseapp.com',
    ));
    final auth = FirebaseAuth.instance;
    await auth.useAuthEmulator('127.0.0.1', 9099);
    final db = FirebaseFirestore.instance;
    db.useFirestoreEmulator('127.0.0.1', 8080);
    await auth.signOut();
    final clock = VipClock(wallTime: () => DateTime.utc(1990));
    addTearDown(clock.dispose);
    await clock.start();
    expect(clock.now, isNull);

    final member = (await auth.createUserWithEmailAndPassword(
            email: 'vip-clock@example.test', password: 'demo-password'))
        .user!;
    final original = await member.getIdTokenResult();
    // Firebase iat has one-second precision. Keep a valid cached token.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await clock.start();
    await clock.onSession(member.uid);
    final refreshed = await member.getIdTokenResult();
    expect(refreshed.issuedAtTime!.isAfter(original.issuedAtTime!), isTrue);
    expect(clock.now!.isBefore(refreshed.issuedAtTime!), isFalse);
    expect(
        clock.now!.difference(refreshed.issuedAtTime!).inSeconds, lessThan(3));
    expect(auth.currentUser!.uid, member.uid);

    // Use the real first-login read, create and profile completion sequence.
    final profile = db.doc('user/${member.uid}');
    await maybeCreateUser(member);
    await profile.update({'end_sub': FieldValue.serverTimestamp()});
    await profile.update({'device': 'Web'});
    final restored = await profile.get(const GetOptions(source: Source.server));
    expect(restored.get('uid'), member.uid);
    expect(restored.get('device'), 'Web');
    final end = (restored.get('end_sub') as Timestamp).toDate();
    expect(hasActiveVipSubscription(expiration: end, now: clock.now!), isFalse);
    await auth.signOut();
    await clock.onSession(null);
    expect(clock.now, isNull);
  }, skip: !const bool.fromEnvironment('VIP_CLOCK_EMULATOR'));
}
