import 'package:choloto/services/poster_tracking.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const first = '57c261ff-77e7-4d41-b28e-9a24a2922674';
  const second = '69c261ff-77e7-4d41-b28e-9a24a2922674';
  final bingo = Uri.parse('/home?bingoId=abc&ref=$first');
  final cross = Uri.parse('/croix?ref=$second');
  late DateTime now;
  String? member;
  final events = <Map<String, String>>[];
  final devices = <Map<String, String>>[];

  PosterTracking client() => PosterTracking(
      now: () => now,
      member: () => member,
      send: (event, account) async {
        final destination = event['action'] == 'device' ? devices : events;
        destination.add({...event, if (account != null) 'account': account});
      });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2026, 12, 20);
    member = null;
    events.clear();
    devices.clear();
  });

  test('a member registers the installation without a link, once per account',
      () async {
    final tracker = client();
    await tracker.onAuthChanged();
    expect(devices, isEmpty);
    member = 'first';
    await tracker.onAuthChanged();
    await client().onAuthChanged();
    member = null;
    await tracker.onAuthChanged();
    expect(devices.single['account'], 'first');
    member = 'second';
    await tracker.onAuthChanged();
    expect(devices.last['account'], 'second');
    expect(devices.last['visitorId'], devices.first['visitorId']);
    expect(
        devices.last.keys, unorderedEquals(['action', 'visitorId', 'account']));
    expect(events, isEmpty);
  });

  test('a failed device registration cannot interrupt a claim or prevent retry',
      () async {
    final tracker = client();
    await tracker.onRoute(bingo);
    member = 'reader';
    final offline = PosterTracking(
      now: () => now,
      member: () => member,
      send: (event, account) async {
        if (event['action'] == 'device') throw StateError('offline');
        events.add(event);
      },
    );
    await offline.onAuthChanged();
    expect(events.last['action'], 'claim');
    await tracker.onAuthChanged();
    expect(devices.single['account'], 'reader');
    expect(devices.single['visitorId'], events.first['visitorId']);
  });

  test(
      'same referral across devices and sources, distinct tracked destinations',
      () async {
    member = 'sender';
    final tracking = client();
    final a = tracking.createLink(PosterSource.bingo,
        publicationId: 'b ?&', ticket: 1);
    final again = tracking.createLink(PosterSource.bingo,
        publicationId: 'b ?&', ticket: 1);
    final b = tracking.createLink(PosterSource.bingo,
        publicationId: 'b ?&', ticket: 2);
    final c =
        tracking.createLink(PosterSource.croix, publicationId: 'cross-id');
    final d = tracking.createLink(PosterSource.draw, publicationId: 'draw-id');
    final community =
        tracking.createLink(PosterSource.community, publicationId: 'post-id');
    await Future<void>.delayed(Duration.zero);
    expect(a, again);
    expect(a.queryParameters['bingoId'], 'b ?&');
    expect(b.queryParameters['ticket'], '2');
    expect(c.queryParameters['croixId'], 'cross-id');
    expect(d.queryParameters['drawId'], 'draw-id');
    expect(community.queryParameters['story'], 'post-id');
    const code = 'p1_7adf7e8134eeabdcb56a74a0da0b7838';
    expect(events.map((e) => e['requestId']).toSet(), hasLength(6));
    expect(events.map((e) => e['shareId']).toSet(), {code});
    member = 'another';
    expect(tracking.createLink(PosterSource.bingo).queryParameters['ref'],
        isNot(code));
    member = 'sender';
    SharedPreferences.setMockInitialValues({});
    expect(
        client().createLink(PosterSource.croix, publicationId: 'cross-id'), c);
    await Future<void>.delayed(Duration.zero);
    member = 'reader';
    events.clear();
    final receiver = client();
    for (final link in [a, again, b, c, d, community]) {
      expect(link.queryParameters['ref'], code);
      await receiver.onRoute(link);
    }
    expect(events.map((e) => e['source']),
        ['bingo', 'bingo', 'croix', 'draw', 'community']);
    expect(events.map((e) => e['publicationId']),
        ['b ?&', 'b ?&', 'cross-id', 'draw-id', 'post-id']);
    expect(events.map((e) => e['ticket']), ['1', '2', '0', '0', '0']);
    expect(events.every((e) => e['action'] == 'open'), isTrue);
  });

  test(
      'guest links are stable within one installation and separate from a member',
      () async {
    final tracking = client();
    final a = tracking.createLink(PosterSource.bingo);
    await Future<void>.delayed(Duration.zero);
    final restored = client()
      ..restoreVisitor(await SharedPreferences.getInstance());
    expect(restored.createLink(PosterSource.bingo), a);
    member = 'signed-in';
    expect(restored.createLink(PosterSource.bingo), isNot(a));
    member = null;
    expect(restored.createLink(PosterSource.bingo), a);
    SharedPreferences.setMockInitialValues({});
    expect(client().createLink(PosterSource.bingo), isNot(a));
    await Future<void>.delayed(Duration.zero);
  });

  test('guest opening survives reload, login claims the same visit once',
      () async {
    final tracking = client();
    await tracking.onRoute(bingo);
    await tracking.onRoute(bingo);
    await client().onRoute(bingo);
    await tracking.onAuthChanged();
    expect(events.single['action'], 'open');
    expect(events.single['account'], isNull);
    now = now.add(const Duration(days: 3));
    member = 'first';
    await client().onAuthChanged();
    expect(
        events.last, {...events.first, 'action': 'claim', 'account': member});
    member = 'second';
    await client().onAuthChanged();
    expect(events, hasLength(2));
  });

  test('last referral wins, even if authentication is restored mid-open',
      () async {
    final tracking = client();
    await tracking.onRoute(bingo);
    final open = tracking.onRoute(cross);
    member = 'reader';
    await Future.wait([open, tracking.onAuthChanged()]);
    expect(events.map((e) => e['action']), ['open', 'open', 'claim']);
    expect(events.map((e) => e['shareId']), [first, second, second]);
    expect(events.map((e) => e['visitorId']).toSet(), hasLength(1));
    expect(events[1]['visitId'], events[2]['visitId']);
    expect(events[2]['account'], 'reader');
  });

  test('signed-in opening is bound directly, later visit is distinct',
      () async {
    member = 'reader';
    await client().onRoute(bingo);
    await client().onAuthChanged();
    await client().onRoute(bingo);
    expect(events.single['account'], 'reader');
    now = now.add(const Duration(minutes: 1));
    await client().onRoute(bingo);
    expect(events.last['visitId'], isNot(events.first['visitId']));
    expect(events.last['visitorId'], events.first['visitorId']);
  });

  test('ignore old URLs, unrelated stories, invalid IDs and expired claims',
      () async {
    final tracking = client();
    for (final path in [
      '/home?bingoId=abc',
      '/community?ref=$first',
      '/croix?ref=bad'
    ]) {
      await tracking.onRoute(Uri.parse(path));
    }
    expect(events, isEmpty);
    await tracking.onRoute(bingo);
    now = now.add(const Duration(days: 31));
    member = 'late';
    await tracking.onAuthChanged();
    expect(events.single['action'], 'open');
  });
}
