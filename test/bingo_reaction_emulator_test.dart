@TestOn('browser')
library;

import 'package:choloto/autres/bingo/bingo/bingo_reaction_service.dart';
import 'package:choloto/backend/backend.dart';
import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_web/firebase_auth_web.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a guest can save, reopen, change and remove a vote on the emulator',
      () async {
    // The browser test runner does not run the app's generated registrant.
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
    final db = FirebaseFirestore.instance;
    await auth.useAuthEmulator('127.0.0.1', 9099);
    db.useFirestoreEmulator('127.0.0.1', 8080);
    await auth.signOut();
    final pub = db.collection('bingo').doc('reaction-emulator-test');
    final bingo = BingoStruct(doc: pub);
    Future<BingoReactionUpdate> tap(BingoReaction value) =>
        toggleBingoReaction(bingo: bingo, requestedReaction: value);
    final win = await tap(BingoReaction.positive);
    final uid = auth.currentUser!.uid;
    expect(auth.currentUser!.isAnonymous, isTrue);
    final profile = db.collection('user').doc(uid);
    expect((await profile.get()).get('userStats.bingoGain'), 1);
    expect((await win.reference!.get()).get('gain'), true);
    final restored = await loadBingoReaction(pub, uid);
    expect(restored.reaction, BingoReaction.positive);
    expect(restored.reference, win.reference);
    // Selecting from a stale empty view must not add another win.
    await tap(BingoReaction.positive);
    expect((await profile.get()).get('userStats.bingoGain'), 1);
    // A vote written by a released client can use any document ID.
    final legacy = pub.collection('bingostats').doc();
    final migrate = db.batch();
    migrate.delete(win.reference!);
    migrate.set(legacy, {'user': uid, 'gain': true});
    await migrate.commit();
    bingo
      ..gagner = true
      ..refGain = win.reference;
    final miss = await tap(BingoReaction.negative);
    expect(miss.reference, legacy);
    expect((await legacy.get()).get('gain'), false);
    expect((await profile.get()).get('userStats.bingoGain'), 0);
    expect((await profile.get()).get('userStats.bingoRater'), 1);
    bingo
      ..gagner = false
      ..refGain = miss.reference;
    expect((await tap(BingoReaction.negative)).reaction, isNull);
    expect((await legacy.get()).exists, isFalse);
    expect((await profile.get()).get('userStats.bingoRater'), 0);

    // A second account on the same device keeps its own vote, even when the
    // visible status still holds the first account's selection.
    final guestVote = await tap(BingoReaction.positive);
    bingo
      ..gagner = true
      ..refGain = guestVote.reference;
    await auth.signOut();
    final member = await auth.createUserWithEmailAndPassword(
        email: 'voter-$uid@example.test', password: 'demo-password');
    final memberProfile = db.collection('user').doc(member.user!.uid);
    await memberProfile.set({'display_name': 'Voter'});
    final replies = await Future.wait([
      tap(BingoReaction.positive),
      tap(BingoReaction.positive),
    ]);
    expect(replies.first.reference, replies.last.reference);
    expect(replies.first.reference, isNot(guestVote.reference));
    expect((await guestVote.reference!.get()).get('user'), uid);
    expect((await memberProfile.get()).get('userStats.bingoGain'), 1);
  }, skip: !const bool.fromEnvironment('BINGO_EMULATOR'));
}
