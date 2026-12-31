import 'dart:async';

import 'package:choloto/ads/draw_ad_eligibility.dart';
import 'package:choloto/croix/croix_history_service.dart';
import 'package:choloto/services/vip_clock.dart';
import 'package:choloto/vip/vip_audio.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final server = DateTime.utc(2050, 1, 10);
  final expired = server.subtract(const Duration(days: 1));
  late VipClock previous;
  late VipClock clock;
  late DateTime wall;
  late Duration elapsed;
  late Future<DateTime> Function(String uid) fetch;
  late int calls;

  setUp(() {
    previous = VipClock.instance;
    calls = 0;
    wall = DateTime.utc(2001);
    elapsed = Duration.zero;
    fetch = (_) async => server;
    clock = VipClock.instance = VipClock(
      fetch: (uid) {
        calls++;
        return fetch(uid);
      },
      elapsed: () => elapsed,
      wallTime: () => wall,
    );
  });

  tearDown(() {
    clock.dispose();
    VipClock.instance = previous;
  });

  test('a device behind Firebase cannot reopen expired Croix or audio',
      () async {
    final audio = VipAudioController(
        info: const VipAudioInfo('a', 1000, [1]),
        load: () => fail('no fetch after expiry'),
        expires: expired);
    addTearDown(audio.dispose);
    await clock.onSession('member');
    final profile = croixHistoryMemberForProfile(
        'member', {'end_sub': Timestamp.fromDate(expired)});
    expect(profile!.isActiveAt(clock.now), isFalse);
    expect(audio.expired, isTrue);
    await audio.toggle();
  });

  test(
      'one pending call, no guest calls, no stale result after sign-out or account change',
      () async {
    final first = Completer<DateTime>();
    fetch = (uid) => uid == 'a' ? first.future : Future.value(server);
    await clock.onSession(null);
    await clock.refresh();
    expect(calls, 0);
    final pending = clock.onSession('a');
    expect(clock.onSession('a'), same(pending));
    expect(clock.refresh(), same(pending));
    expect(clock.now, isNull);
    expect(calls, 1);
    await clock.onSession(null);
    await clock.onSession('b');
    first.complete(expired);
    await pending;
    expect(clock.now, server);
    await clock.onSession('b');
    expect(calls, 2);
    await clock.onSession(null);
    expect(clock.now, isNull);
  });

  test('changing wall time never advances or rewinds the server estimate',
      () async {
    await clock.onSession('member');
    wall = DateTime.utc(2099);
    elapsed = const Duration(minutes: 8);
    expect(clock.now, server.add(elapsed));
    wall = DateTime.utc(1990);
    elapsed += const Duration(seconds: 5);
    expect(clock.now, server.add(elapsed));
    expect(calls, 1);
    fetch = (_) async => expired;
    await clock.refresh();
    expect(clock.now, server.add(elapsed));
  });

  test(
      'resuming reuses the sample unless the monotonic clock lost time or the device date changed',
      () async {
    await clock.onSession('member');
    void resume(Duration ticks, Duration change) {
      clock.didChangeAppLifecycleState(AppLifecycleState.hidden);
      clock.didChangeAppLifecycleState(AppLifecycleState.paused);
      elapsed += ticks;
      wall = wall.add(change);
      clock.didChangeAppLifecycleState(AppLifecycleState.resumed);
    }

    const short = Duration(seconds: 20);
    resume(short, short);
    expect(calls, 1);
    expect(clock.now, server.add(short));
    const long = Duration(hours: 5);
    resume(long, long);
    expect(clock.now, server.add(short + long));
    expect(calls, 1);
    resume(Duration.zero, const Duration(hours: -1));
    expect(clock.now, isNull);
    await clock.refresh();
    expect(calls, 2);
    resume(Duration.zero, const Duration(hours: 1));
    await clock.refresh();
    expect(calls, 3);
  });

  testWidgets(
      'timeout and offline recheck never use the device date, retry succeeds',
      (tester) async {
    fetch = (_) => Completer<DateTime>().future;
    final start = clock.onSession('member');
    await tester.pump(const Duration(seconds: 10));
    await start;
    expect(clock.failed, isTrue);
    expect(clock.now, isNull);
    fetch = (_) async => server;
    await tester.pump(const Duration(seconds: 15));
    expect(clock.now, server);
    expect(calls, 2);
    fetch = (_) async => throw StateError('offline');
    await clock.refresh();
    expect(clock.failed, isTrue);
    expect(clock.now, isNull);
    fetch = (_) async => server.add(const Duration(hours: 1));
    await clock.refresh();
    await tester.pump(const Duration(minutes: 1));
    expect(clock.now, server.add(const Duration(hours: 1)));
    expect(calls, 4);
  });

  testWidgets(
      'ad eligibility follows trusted expiry without another profile event',
      (tester) async {
    final accounts = <DrawAdAccount>[];
    final expiration = server.add(const Duration(minutes: 2));
    final listener = drawAdAccountForProfile('member', {
      'end_sub': Timestamp.fromDate(expiration),
    }).listen(accounts.add);
    await tester.pump();
    expect(accounts.single, (freeUid: null, checking: true));
    await clock.onSession('member');
    await tester.pump();
    expect(accounts.last, (freeUid: null, checking: false));
    elapsed = const Duration(minutes: 1);
    await tester.pump(elapsed);
    expect(accounts, hasLength(2));
    elapsed += const Duration(minutes: 1, milliseconds: 1);
    await tester.pump(const Duration(minutes: 1, milliseconds: 1));
    expect(accounts.last, (freeUid: 'member', checking: false));
    expect(calls, 1);
    unawaited(listener.cancel());
    await tester.pump();
  });
}
