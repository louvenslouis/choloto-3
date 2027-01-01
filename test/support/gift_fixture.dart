// ignore: depend_on_referenced_packages
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:choloto/support/support_bot.dart';

const giftMonCash = SupportBotPayment(
  id: 'moncash',
  name: 'MonCash',
  currency: 'HTG',
  amountMinor: 99900,
  account: '+509 3662 3281',
  recipient: 'CHOLOTO',
  enabled: true,
);

Map<String, dynamic> giftBot(
        [List<SupportBotPayment> methods = const [giftMonCash]]) =>
    SupportBotConfig(
      enabled: true,
      greeting: 'Bonjou',
      nodes: const [
        SupportBotNode(id: 'vip', parent: '', label: 'VIP', answer: 'VIP')
      ],
      paymentMethods: methods,
    ).toJson();

/// Exercise both real documentReferenceGet calls, including source and path.
List<String> mockGiftSettings({
  Map<String, dynamic>? Function()? read,
  Map<String, dynamic>? Function() payments = giftBot,
}) {
  // Do not retain a Future completed in another widget test's fake clock.
  rootBundle.evict('assets/jsons/gifts.json');
  final reads = <String>[];
  const codec = FirebaseFirestoreHostApi.codec;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler(
    'dev.flutter.pigeon.cloud_firestore_platform_interface.FirebaseFirestoreHostApi.documentReferenceGet',
    (message) async {
      final request = (codec.decodeMessage(message) as List).last
          as DocumentReferenceRequest;
      reads.add(request.path);
      expect(request.path, anyOf('giftSettings/config', 'support_bot/config'));
      expect(request.source, Source.server);
      try {
        return codec.encodeMessage([
          PigeonDocumentSnapshot(
            path: request.path,
            data: request.path == 'support_bot/config'
                ? payments()
                : read?.call(),
            metadata: PigeonSnapshotMetadata(
                hasPendingWrites: false, isFromCache: false),
          )
        ]);
      } on StateError {
        return codec.encodeMessage(['unavailable', 'offline', null]);
      }
    },
  );
  return reads;
}
