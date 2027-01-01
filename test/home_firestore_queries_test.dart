import 'dart:async';

import 'package:choloto/autres/home/home_bingo.dart';
import 'package:choloto/backend/backend.dart';
import 'package:choloto/youtube/youtube_feed_service.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_firestore.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });
  final now = DateTime.utc(2026, 10, 3, 8);
  BingoRecord bingo(String id, int daysAgo, {DateTime? expiration}) =>
      BingoRecord.getDocumentFromData({
        'date': now.subtract(Duration(days: daysAgo)),
        if (expiration != null) 'expiration': expiration,
      }, MemoryReference('bingo/$id'));

  test('Home never subscribes to the entire Bingo archive', () async {
    final queries = <Map<String, dynamic>>[];
    final records = await watchHomeBingos(now, watch: (query) {
      queries.add(query.parameters);
      return Stream.value([]);
    }).first;
    expect(records, isEmpty);
    expect(queries, hasLength(2));
    final latest = queries.singleWhere((q) => q['limit'] == 1);
    expect(latest['orderBy'], [
      [FieldPath.fromString('date'), true]
    ]);
    final active = queries.singleWhere((q) => q['limit'] == null);
    expect(active['where'], [
      [FieldPath.fromString('expiration'), '>=', now]
    ]);
  });

  test(
      'Home keeps latest even without expiry, sorts active stories and cancels both listeners',
      () async {
    final latest = StreamController<List<BingoRecord>>();
    final active = StreamController<List<BingoRecord>>();
    final stream = watchHomeBingos(now,
        watch: (query) =>
            query.parameters['limit'] == 1 ? latest.stream : active.stream);
    final events = StreamIterator(stream);
    final first = events.moveNext();
    final recent = bingo('z', 1, expiration: now);
    final extended =
        bingo('old', 5, expiration: now.add(const Duration(days: 1)));
    active.add([
      extended,
      bingo('a', 1, expiration: now),
      recent,
      BingoRecord.getDocumentFromData(
          {'expiration': now}, MemoryReference('bingo/no-date'))
    ]);
    latest.add([bingo('legacy', 0)]);
    expect(await first, isTrue);
    List<String> ids() =>
        events.current.map((row) => row.reference.id).toList();
    expect(ids(), ['legacy', 'z', 'a', 'old']);
    latest.add([recent]);
    expect(await events.moveNext(), isTrue);
    expect(ids(), ['z', 'a', 'old']);
    active.add([recent]);
    expect(await events.moveNext(), isTrue);
    expect(ids(), ['z']);
    await events.cancel();
    expect(latest.hasListener || active.hasListener, isFalse);
    await latest.close();
    await active.close();
  });

  test('only the YouTube story fallback restricts Firestore to its time window',
      () {
    final source = YoutubeLinksRecord.collection;
    const window = Duration(hours: 12);
    final story = youtubeFeedQuery(source, now: now, window: window).parameters;
    final date = FieldPath.fromString('date');
    expect(story['where'], [
      [date, '>=', now.subtract(window)],
      [date, '<=', now]
    ]);
    final full = youtubeFeedQuery(source).parameters;
    expect(full['where'], isEmpty);
    expect(full['orderBy'], [
      [date, true]
    ]);
  });
}
