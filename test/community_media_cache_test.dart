import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/story_media_store.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _endpoint = Uri.parse(
    'http://localhost:8080/v1/projects/demo-choloto/databases/(default)/documents');
final _id = 'a' * 64;
final _unavailable = throwsA(isA<CommunityStoryException>());
final _jpeg =
    Uint8List.fromList([0xff, 0xd8, ...List.filled(40, 0), 0xff, 0xd9]);
final _voice = SupportAudio.fromPcm(Uint8List(1600)).bytes;

class _Store implements StoryMediaStore {
  final data = <String, Uint8List>{};
  final firstSave = Completer<void>();
  Completer<void>? pauseWrites;
  bool blocked = false;
  @override
  Future<List<String>> keys() async => data.keys.toList();
  @override
  Future<void> remove(String key) async => data.remove(key);
  @override
  Future<void> write(String key, Uint8List bytes) async {
    if (blocked) throw StateError('blocked');
    await pauseWrites?.future;
    data[key] = bytes;
    if (!firstSave.isCompleted) firstSave.complete();
  }

  @override
  Future<Uint8List?> read(String key) async {
    if (blocked) throw StateError('blocked');
    return data[key];
  }
}

class _Feed {
  _Feed(this.media);
  final CommunityMedia media;
  final store = _Store();
  Uint8List get bytes => media == CommunityMedia.image ? _jpeg : _voice;
  String? user;
  bool removed = false;
  bool suspended = false;
  bool missing = false;
  bool offline = false;
  String? revision = '1234567890abcdefghij';
  String caption = 'Bon chans';
  DateTime created = DateTime.utc(2026, 7, 7);
  Duration age = Duration.zero;
  int downloads = 0;
  int reads = 0;
  int status = 200;
  Completer<void>? pause;

  CommunityStoryService service() => CommunityStoryService(
        endpoint: _endpoint,
        mediaStore: store,
        mediaEndpoint: Uri.parse('http://localhost:5001/communityMedia'),
        memberToken: () async => user == null
            ? null
            : 'test.${base64UrlEncode(utf8.encode(jsonEncode({
                    'sub': user
                  })))}.test',
        guestIdentity: CommunityGuestIdentity(
          read: () async =>
              base64UrlEncode(List.filled(32, 0)).replaceAll('=', ''),
          write: (_) async {},
        ),
        client: MockClient(request),
      );

  Future<http.Response> request(http.Request request) async {
    if (offline) throw http.ClientException('offline');
    if (request.method == 'GET') {
      downloads++;
      expect(request.url.queryParameters['id'], _id);
      expect(request.url.queryParameters['voice'],
          media == CommunityMedia.voice ? 'gzip' : null);
      expect(request.headers['Authorization'] != null, user == 'owner');
      await pause?.future;
      return http.Response.bytes(bytes,
          removed || missing || (suspended && user != 'owner') ? 404 : status,
          headers: {'content-type': media.mime});
    }
    reads++;
    final body = jsonDecode(request.body);
    final time = created.toIso8601String();
    http.Response result(Object value) =>
        http.Response.bytes(utf8.encode(jsonEncode(value)), 200);
    if (request.url.path.endsWith(':runAggregationQuery')) {
      return result([
        {
          'result': {
            'aggregateFields': {
              'total': {'integerValue': '0'}
            }
          }
        }
      ]);
    }
    final name = body['documents'].single as String;
    if (name.endsWith('/body/post') &&
        (removed || (suspended && user != 'owner'))) {
      return http.Response('{"error":{"status":"PERMISSION_DENIED"}}', 403);
    }
    final fields = name.endsWith('/communityFeed/$_id')
        ? {
            'createdAt': {'timestampValue': time},
            'removed':
                suspended ? {'nullValue': null} : {'booleanValue': removed},
            if (suspended)
              'suspendedUntil': {
                'timestampValue':
                    created.add(const Duration(hours: 1)).toIso8601String()
              },
          }
        : name.endsWith('/body/post') && !missing
            ? {
                'text': {'stringValue': caption},
                'uid': {'stringValue': 'owner'},
                'media': {'stringValue': media.name},
                if (revision != null) 'mediaId': {'stringValue': revision},
              }
            : null;
    return result([
      {
        'readTime': created.add(age).toIso8601String(),
        if (fields == null)
          'missing': name
        else
          'found': {'name': name, 'updateTime': time, 'fields': fields},
      }
    ]);
  }
}

void main() {
  for (final type in CommunityMedia.values) {
    test(
        '$type downloads once across simultaneous opens, replay and caption edit',
        () async {
      final feed = _Feed(type);
      final service = feed.service();
      final post = (await service.get(_id))!;
      expect(feed.downloads, 0);
      final concurrent =
          await Future.wait(List.generate(5, (_) => service.loadMedia(post)));
      for (final media in concurrent) {
        expect(media, orderedEquals(feed.bytes));
      }
      expect(feed.downloads, 1);
      expect(await service.loadMedia(post), orderedEquals(feed.bytes));
      feed.caption = 'Nouvo tèks';
      final updated = (await service.get(_id))!;
      final before = feed.reads;
      expect(await service.loadMedia(updated), orderedEquals(feed.bytes));
      expect(feed.reads, before);
      expect(feed.downloads, 1);
    });

    test('$type survives restart, rejects corruption and separates revisions',
        () async {
      final feed = _Feed(type);
      Future<void> open() async {
        final service = feed.service();
        final post = (await service.get(_id))!;
        expect(await service.loadMedia(post), orderedEquals(feed.bytes));
      }

      await open();
      await feed.store.firstSave.future;
      expect(feed.store.data.length, 1);
      final key = feed.store.data.keys.single;
      expect(key, isNot(contains(feed.revision!)));
      final encrypted = feed.store.data[key]!;
      expect(encrypted, isNot(containsAllInOrder(feed.bytes)));
      await open();
      expect(feed.downloads, 1);
      encrypted.last ^= 1;
      await open();
      expect(feed.downloads, 2);
      feed.revision = 'other-revision';
      await open();
      expect(feed.downloads, 3);
    });
  }

  test('one reader cannot use another reader’s cached or pending media',
      () async {
    final feed = _Feed(CommunityMedia.voice)..user = 'owner';
    final service = feed.service();
    final owner = (await service.get(_id))!;
    await service.loadMedia(owner);
    feed.user = null;
    await expectLater(service.loadMedia(owner), _unavailable);
    final guest = (await service.get(_id))!;
    await service.loadMedia(guest);
    expect(feed.downloads, 2);
    feed.user = 'another';
    await expectLater(service.loadMedia(guest), _unavailable);
    expect(feed.downloads, 2);
    final another = (await service.get(_id))!;
    feed.pause = Completer<void>();
    final pending = service.loadMedia(another);
    await Future<void>.delayed(Duration.zero);
    expect(feed.downloads, 3);
    feed.user = null;
    feed.pause!.complete();
    await expectLater(pending, _unavailable);
  });

  test('first paint and replay do not wait for a slow disk write', () async {
    final feed = _Feed(CommunityMedia.image);
    feed.store.pauseWrites = Completer<void>();
    final service = feed.service();
    final post = (await service.get(_id))!;
    await service.loadMedia(post);
    await service.loadMedia(post);
    expect(feed.store.data, isEmpty);
    expect(feed.downloads, 1);
    feed.store.pauseWrites!.complete();
    await feed.store.firstSave.future;
  });

  test('offline and failed requests are retryable, never a stale replay',
      () async {
    final feed = _Feed(CommunityMedia.voice)..status = 503;
    final service = feed.service();
    final post = (await service.get(_id))!;
    await expectLater(service.loadMedia(post), _unavailable);
    expect(feed.store.data, isEmpty);
    feed.status = 200;
    await service.loadMedia(post);
    feed.offline = true;
    await expectLater(service.loadMedia(post), _unavailable);
    feed.offline = false;
    expect(await service.loadMedia(post), orderedEquals(feed.bytes));
    expect(feed.downloads, 2);
  });

  test('blocked storage falls back to the session without repeat downloads',
      () async {
    final feed = _Feed(CommunityMedia.voice);
    feed.store.blocked = true;
    final service = feed.service();
    final post = (await service.get(_id))!;
    await service.loadMedia(post);
    await service.loadMedia(post);
    expect(feed.downloads, 1);
  });

  test('historical media without a revision retains server GET behavior',
      () async {
    final feed = _Feed(CommunityMedia.image)..revision = null;
    final service = feed.service();
    final post = (await service.get(_id))!;
    expect(await service.loadMedia(post), orderedEquals(feed.bytes));
    expect(feed.store.data, isEmpty);
  });

  for (final event in ['removed', 'suspended', 'missing', 'expired']) {
    test('replay denied when story is $event', () async {
      final feed = _Feed(CommunityMedia.image);
      final service = feed.service();
      final post = (await service.get(_id))!;
      await service.loadMedia(post);
      await feed.store.firstSave.future;
      feed.removed = event == 'removed';
      feed.suspended = event == 'suspended';
      feed.missing = event == 'missing';
      if (event == 'expired') feed.age = const Duration(days: 1);
      await expectLater(service.loadMedia(post), _unavailable);
      expect(feed.store.data, isEmpty);
      expect(feed.downloads, 1);
    });
  }

  test('a late download cannot restore media after deletion', () async {
    final feed = _Feed(CommunityMedia.image)..pause = Completer<void>();
    final service = feed.service();
    final post = (await service.get(_id))!;
    final pending = service.loadMedia(post);
    await Future<void>.delayed(Duration.zero);
    expect(feed.downloads, 1);
    feed.removed = true;
    expect(await service.get(_id), isNull);
    feed.removed = false; // Return HTTP 200 from the already started request.
    feed.pause!.complete();
    await expectLater(pending, _unavailable);
    expect(feed.store.data, isEmpty);
  });

  test('reopening after expiry purges old entries with server time', () async {
    final feed = _Feed(CommunityMedia.voice);
    final service = feed.service();
    await service.loadMedia((await service.get(_id))!);
    await feed.store.firstSave.future;
    expect(feed.store.data, isNotEmpty);
    feed.age = const Duration(days: 1);
    expect(await feed.service().get(_id), isNull);
    expect(feed.store.data, isEmpty);
  });
}
