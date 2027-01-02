@TestOn('browser')
library;

import 'dart:convert';

import 'package:choloto/auth/firebase_auth/auth_util.dart';
import 'package:choloto/backend/backend.dart';
import 'package:choloto/croix/croix_history_service.dart';
import 'package:choloto/croix/croix_publication.dart';
import 'package:choloto/services/vip_clock.dart';
import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_web/firebase_auth_web.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:http/http.dart' as http;

// Only the local emulator accepts this fixture. Keep two identical dates
// across the page boundary to exercise the document ID tie-breaker.
Future<void> _publishCrosses() async {
  const root = 'projects/demo-choloto/databases/(default)/documents';
  final response = await http.post(
    Uri.parse('http://127.0.0.1:8080/v1/$root:commit'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer owner'
    },
    body: jsonEncode({
      'writes': [
        for (var day = 1; day <= 15; day++)
          {
            'update': {
              'name': '$root/croix/cross-$day',
              'fields': {
                'date': {
                  'timestampValue': DateTime.utc(2026, 12, day == 2 ? 3 : day)
                      .toIso8601String()
                },
                'numeros': {
                  'arrayValue': {
                    'values': [
                      {'stringValue': '07'}
                    ]
                  }
                }
              }
            }
          }
      ]
    }),
  );
  expect(response.statusCode, 200, reason: response.body);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('VIP can read older crosses and a shared cross through FlutterFire Web',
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
    await expectLater(loadCroixHistory('vip', null),
        throwsA(isA<CroixHistoryAccessDenied>()));
    await _publishCrosses();
    final user = (await auth.createUserWithEmailAndPassword(
            email: 'cross-vip@example.test', password: 'demo-password'))
        .user!;
    final clock = VipClock();
    addTearDown(clock.dispose);
    await clock.start();
    await maybeCreateUser(user);
    final profile = db.doc('user/${user.uid}');
    await profile.update({'end_sub': FieldValue.serverTimestamp()});
    await profile.update({'device': 'Web'});
    await profile.update({
      'end_sub': Timestamp.fromDate(clock.now!.add(const Duration(days: 1)))
    });
    // The app already listens to the current profile on the public page.
    await authenticatedUserStream
        .firstWhere((profile) => profile?.uid == user.uid);
    final latest =
        await watchLatestCroix().firstWhere((list) => list.isNotEmpty);
    expect(latest.first.reference.id, 'cross-15');
    final member =
        await watchCroixHistoryMember().firstWhere((member) => member != null);
    expect(member!.isActiveAt(clock.now), isTrue);
    await expectLater(loadCroixHistory('other', null),
        throwsA(isA<CroixHistoryAccessDenied>()));
    final first = await loadCroixHistory(member.uid, null);
    expect(first.entries.map((entry) => entry.id),
        List.generate(12, (i) => 'cross-${14 - i}'));
    expect(first.cursor!.id, 'cross-3');
    final next = await loadCroixHistory(member.uid, first.cursor);
    expect(next.entries.map((entry) => entry.id), ['cross-2', 'cross-1']);
    expect(next.cursor, isNull);
    final shared =
        await loadCroixHistory(member.uid, null, sharedId: 'cross-3');
    expect(shared.entries.single.id, 'cross-3');
    final missing =
        await loadCroixHistory(member.uid, null, sharedId: 'missing');
    expect(missing.entries, isEmpty);
    await auth.signOut();
  }, skip: !const bool.fromEnvironment('CROIX_EMULATOR'));
}
