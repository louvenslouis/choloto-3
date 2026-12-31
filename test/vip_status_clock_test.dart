import 'package:choloto/accomplissements/member_vip_badge.dart';
import 'package:choloto/backend/schema/user_record.dart';
import 'package:choloto/settings/parametres/subscription_settings_tile.dart';
import 'package:choloto/settings/upgrade/subscription_transactions_panel.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_firestore.dart';
import 'support/vip_clock_fixture.dart';
import 'support_chat_view_test.dart' show localizedApp;

class _Store extends FirebaseFirestorePlatform {
  final listens = <String>[];

  @override
  FirebaseFirestorePlatform delegateFor(
          {required FirebaseApp app, required String databaseId}) =>
      this;
  @override
  DocumentReferencePlatform doc(String path) => _Config(this, path);
  @override
  CollectionReferencePlatform collection(String path) => _Receipts(this, path);
}

class _Config extends DocumentReferencePlatform {
  _Config(super.firestore, super.path);

  @override
  Stream<DocumentSnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) async* {
    (firestore as _Store).listens.add(path);
    yield DocumentSnapshotPlatform(firestore, path, null,
        PigeonSnapshotMetadata(hasPendingWrites: false, isFromCache: false));
  }
}

class _Receipts extends CollectionReferencePlatform {
  _Receipts(super.firestore, super.path) {
    parameters['where'] = <List<dynamic>>[];
  }

  @override
  QueryPlatform where(List<List<dynamic>> conditions) {
    expect(conditions.single.last, 'member');
    return this;
  }

  @override
  Stream<QuerySnapshotPlatform> snapshots({
    bool includeMetadataChanges = false,
    required ListenSource listenSource,
  }) async* {
    (firestore as _Store).listens.add(path);
    yield QuerySnapshotPlatform([], [], SnapshotMetadataPlatform(false, false));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async => Firebase.initializeApp());

  testWidgets('badge, settings and receipts expire together without new reads',
      (tester) async {
    final store = _Store();
    FirebaseFirestorePlatform.instance = store;
    final server = DateTime.utc(2099, 8, 20);
    const delay = Duration(minutes: 2);
    final end = server.add(delay);
    var elapsed = Duration.zero;
    var fetches = 0;
    final clock = installVipClock(
      fetch: (_) async {
        fetches++;
        return server;
      },
      elapsed: () => elapsed,
    );
    // Historical profile without a uid field, no badge config or receipts.
    final member = UserRecord.getDocumentFromData(
        {'end_sub': end}, MemoryReference('user/member'));
    await tester.pumpWidget(localizedApp(
      locale: const Locale('fr'),
      brightness: Brightness.dark,
      child: SingleChildScrollView(
        child: Column(children: [
          MemberVipBadge(
              user: member,
              expandedBuilder: (title, _) => Text(title ?? 'profile')),
          SubscriptionSettingsTile(expiration: end, onTap: () {}),
          SubscriptionTransactionsPanel(
              transactions: const [], subscriptionEnd: end, onRenew: () {}),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    expect(find.text('CHOLOTO VIP'), findsOneWidget);
    expect(find.text('Actif'), findsNothing);
    expect(find.text('Expiré'), findsNothing);
    expect(find.textContaining('Votre abonnement'), findsNothing);
    expect(find.byKey(const ValueKey('subscription-renew-button')),
        findsOneWidget);

    await clock.onSession('member');
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsNothing);
    expect(find.text('Actif'), findsOneWidget);
    expect(find.textContaining('Votre abonnement expire le'), findsOneWidget);

    elapsed = const Duration(minutes: 1);
    await tester.pump(elapsed);
    await tester.pumpAndSettle();
    expect(find.text('Actif'), findsOneWidget);
    elapsed = delay + const Duration(milliseconds: 1);
    await tester.pump(const Duration(minutes: 1, milliseconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    expect(find.text('Expiré'), findsOneWidget);
    expect(find.text('Votre abonnement est expiré'), findsOneWidget);
    expect(fetches, 1);
    expect(store.listens,
        unorderedEquals(['vip_badges/config', 'payment_transactions']));
  });
}
