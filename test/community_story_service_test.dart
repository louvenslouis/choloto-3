import 'dart:convert';
import 'dart:typed_data';

import 'package:choloto/community/community_media_preparation.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final testEndpoint = Uri.parse(
    'http://localhost:8080/v1/projects/demo-choloto/databases/(default)/documents');
final id = 'a' * 64;

Matcher errorCode(String code) =>
    isA<CommunityStoryException>().having((error) => error.code, 'code', code);

void main() {
  test('a member can still report once under the previous Firestore rules',
      () async {
    final token = base64UrlEncode(utf8
        .encode('{"sub":"reader","firebase":{"sign_in_provider":"password"}}'));
    final attempts = <List<String>>[];
    String? path;
    final service = CommunityStoryService(
        endpoint: testEndpoint,
        memberToken: () async => 'test.$token.test',
        client: MockClient((request) async {
          final body = jsonDecode(request.body);
          if (request.url.path.endsWith(':batchGet')) {
            path ??= body['documents'].single;
            expect(body['documents'].single, path);
            expect(path, contains('/communityFeed/$id/reports/m'));
            return http.Response(
                jsonEncode([
                  {
                    'readTime': '2026-01-01T00:00:00Z',
                    if (attempts.length == 2)
                      'found': {'updateTime': '2026-01-01T00:00:00Z'}
                  }
                ]),
                200);
          }
          final write = body['writes'].single;
          expect(write['update']['name'], path);
          expect(write['currentDocument']['exists'], false);
          attempts.add([
            for (final entry in write['updateTransforms'])
              entry['fieldPath'] as String
          ]);
          if (attempts.length == 1) {
            return http.Response(
                '{"error":{"status":"PERMISSION_DENIED"}}', 403);
          }
          return http.Response('{}', 200);
        }));
    await service.report(id);
    await service.report(id);
    expect(attempts, [
      ['createdAt', 'memberAt'],
      ['createdAt']
    ]);
  });

  test('legacy guest and member lists can be restored without dates', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final prefs = SharedPreferencesAsync();
    final key = 'a' * 64;
    await prefs.setStringList('community_guest_hidden_authors_v1', [key]);
    CommunityStoryService guest() => CommunityStoryService(
        endpoint: testEndpoint, memberToken: () async => null);
    final local = await guest().hiddenAuthors();
    expect(local.single.hiddenAt, isNull);
    await guest().restoreAuthors(local);
    expect(await guest().hiddenAuthors(), isEmpty);

    final token = base64UrlEncode(utf8.encode('{"sub":"reader"}'));
    var removed = false;
    final member = CommunityStoryService(
        endpoint: testEndpoint,
        memberToken: () async => 'test.$token.test',
        client: MockClient((request) async {
          final body = jsonDecode(request.body);
          if (request.url.path.endsWith(':batchGet')) {
            expect(body['documents'].single, endsWith('/user/reader'));
            expect(body['mask']['fieldPaths'],
                ['community_hidden_authors', 'community_hidden_at']);
            return http.Response(
                jsonEncode([
                  {
                    'found': {
                      'updateTime': '2026-01-02T00:00:00Z',
                      'fields': {
                        'community_hidden_authors': {
                          'arrayValue': {
                            'values': [
                              {'stringValue': key}
                            ]
                          }
                        },
                      },
                    },
                    'readTime': '2026-01-02T00:01:00Z'
                  }
                ]),
                200);
          }
          final write = body['writes'].single;
          expect(write['currentDocument']['exists'], true);
          expect(write['update']['name'], endsWith('/user/reader'));
          expect(
              write['updateTransforms']
                  .single['removeAllFromArray']['values']
                  .single['stringValue'],
              key);
          removed = true;
          return http.Response('{}', 200);
        }));
    final old = await member.hiddenAuthors();
    expect(old.single.hiddenAt, isNull);
    await member.restoreAuthors(old);
    expect(removed, isTrue);
  });

  test('voice sends once in a format supported by the media endpoint',
      () async {
    final url = Uri.parse('http://localhost:5001/communityMedia');
    final token = base64UrlEncode(utf8.encode('{"sub":"owner"}'));
    final wav = SupportAudio.fromPcm(Uint8List(16000)).bytes;
    final compressed = compressCommunityVoice(wav)!;
    for (final capability in [204, 405, null]) {
      final requests = <String>[];
      final service = CommunityStoryService(
          endpoint: testEndpoint,
          mediaEndpoint: url,
          memberToken: () async => 'test.$token.test',
          client: MockClient((request) async {
            if (request.url.path.endsWith(':batchGet')) {
              expect(request.body, contains('communityBans/owner'));
              requests.add('ban');
              return http.Response(
                  '[{"readTime":"2026-01-01T00:00:00Z"}]', 200);
            }
            requests.add(request.method);
            if (request.method == 'HEAD') {
              expect(request.url.queryParameters['voice'], 'gzip');
              expect(request.bodyBytes, isEmpty);
              if (capability == null) throw http.ClientException('offline');
              return http.Response('', capability);
            }
            expect(request.url, url);
            final gzip = capability == 204;
            expect(request.headers['Content-Type'],
                gzip ? 'application/gzip' : 'audio/wav');
            expect(request.bodyBytes, orderedEquals(gzip ? compressed : wav));
            return http.Response('{"code":"unavailable"}', 503);
          }));
      await expectLater(
          service.publishMedia('',
              media: CommunityMedia.voice,
              bytes: wav,
              compressedVoice: compressed,
              language: 'fr',
              requestId: CommunityStoryService.newRequestId()),
          throwsA(errorCode('unavailable')));
      expect(requests, ['ban', 'HEAD', 'POST']);
    }
  });

  test(
      'guest identity is canonical, shared between concurrent actions and restored',
      () async {
    var writes = 0;
    String? stored = 'invalid-old-value';
    CommunityGuestIdentity identity() => CommunityGuestIdentity(
          read: () async => stored,
          write: (value) async {
            writes++;
            stored = value;
          },
        );

    final installation = identity();
    final keys = await Future.wait(List.generate(8, (_) => installation.key()));
    expect(keys.toSet(), hasLength(1));
    expect(writes, 1);
    expect(base64Url.decode(base64Url.normalize(keys.first)), hasLength(32));
    expect(keys.first, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
    expect(await identity().key(), stored);
    expect(writes, 1);
  });

  test('guest identity remains usable when storage is blocked', () async {
    final guest = CommunityGuestIdentity(
      read: () async => throw StateError('blocked'),
      write: (_) async => throw StateError('blocked'),
    );
    expect(await guest.key(), await guest.key());
  });

  test('Firestore read time controls the 24-hour boundary on a skewed device',
      () async {
    final serverTime = DateTime.utc(2001, 1, 2);
    var created = serverTime.subtract(const Duration(days: 1));
    final service = CommunityStoryService(
        endpoint: testEndpoint,
        memberToken: () async => null,
        guestIdentity:
            CommunityGuestIdentity(read: () async => null, write: (_) async {}),
        client: MockClient((r) async {
          final body = jsonDecode(r.body);
          expect(r.url.host, 'localhost');
          expect(r.headers['Authorization'], isNull);
          final base = testEndpoint.path.substring(4);
          final path = 'communityFeed/$id';
          final name = body['documents']?.first;
          final found = {
            'name': '$base/$path',
            'updateTime': created.toIso8601String(),
            'fields': {
              'createdAt': {'timestampValue': created.toIso8601String()},
              'removed': {'booleanValue': false}
            }
          };
          final result = r.url.path.endsWith(':runAggregationQuery')
              ? {
                  'result': {
                    'aggregateFields': {
                      'total': {'integerValue': '0'}
                    }
                  }
                }
              : r.url.path.endsWith(':runQuery')
                  ? {'document': found}
                  : name.endsWith('/body/post')
                      ? {
                          'found': {
                            ...found,
                            'fields': {
                              'text': {'stringValue': 'Anonyme'}
                            }
                          }
                        }
                      : name.contains('/likes/')
                          ? {'missing': name}
                          : {'found': found};
          return http.Response(
              jsonEncode([
                {...result, 'readTime': serverTime.toIso8601String()}
              ]),
              200);
        }));
    expect((await service.list()).items, isEmpty);
    expect(await service.get(id), isNull);
    created = created.add(const Duration(seconds: 10));
    final post = (await service.list()).items.single;
    expect(post.text, 'Anonyme');
    expect(post.canHideAuthor, isFalse);
    await expectLater(
        service.hideAuthor(post), throwsA(errorCode('invalid-argument')));
    expect(post.remaining.inMilliseconds, inInclusiveRange(1, 10000));
  });

  test('an expired 13th story stops paging, comments still use 30 plus one',
      () async {
    const now = '2026-05-01T12:00:00Z';
    const expired = '2026-04-30T12:00:00Z';
    final base = '${testEndpoint.path.substring(4)}/communityFeed';
    final limits = <int>[];
    final reads = <String>[];
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      memberToken: () async => null,
      guestIdentity:
          CommunityGuestIdentity(read: () async => null, write: (_) async {}),
      client: MockClient((request) async {
        final body = jsonDecode(request.body);
        http.Response result(List rows) => http.Response(jsonEncode(rows), 200);
        final query = body['structuredQuery'];
        if (query != null) {
          final stories =
              query['from'].single['collectionId'] == 'communityFeed';
          final limit = query['limit'] as int;
          limits.add(limit);
          if (query['startAt'] != null) return result([]);
          return result([
            for (var i = 0; i < limit; i++)
              {
                'readTime': now,
                'document': {
                  'name': '${stories ? base : '$base/$id/comments'}/${99 - i}',
                  'updateTime': now,
                  'fields': {
                    'createdAt': {
                      'timestampValue': i == limit - 1 ? expired : now
                    },
                    if (stories)
                      'removed': {'booleanValue': i != 0}
                    else
                      'text': {'stringValue': 'Comment'},
                  },
                },
              },
          ]);
        }
        final name = body['documents'].single as String;
        reads.add(name);
        return result([
          {
            'readTime': now,
            if (name == '$base/$id')
              'found': {
                'updateTime': now,
                'fields': {
                  'createdAt': {'timestampValue': now},
                  'removed': {'booleanValue': false},
                },
              }
            else
              'missing': name,
          },
        ]);
      }),
    );
    final stories = await service.list();
    expect(stories.items, isEmpty);
    expect(stories.nextCursor, isNull);
    expect(reads, ['$base/99/body/post']);
    expect(limits, [13]);
    final comments = await service.comments(id);
    expect(comments.items, hasLength(30));
    expect(comments.nextCursor, '$now|70');
    expect(limits, [13, 31]);
  });

  test('a fully hidden page advances to the next author without guest writes',
      () async {
    const now = '2026-05-01T12:00:00Z';
    final base = '${testEndpoint.path.substring(4)}/communityFeed';
    final ids = List.generate(31, (i) => i.toRadixString(16).padLeft(64, '0'));
    final cursors = <String?>[];
    var counts = 0;
    var likes = 0;
    Map<String, dynamic> document(String name, Map<String, dynamic> fields) =>
        {'name': name, 'updateTime': now, 'fields': fields};
    Map<String, dynamic> root(String id) => document('$base/$id', {
          'createdAt': {'timestampValue': now},
          'removed': {'booleanValue': false},
        });
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      guestIdentity: CommunityGuestIdentity(
          read: () async => throw StateError('private mode'),
          write: (_) async => throw StateError('private mode')),
      memberToken: () async => null,
      client: MockClient((request) async {
        final body = jsonDecode(request.body);
        final path = request.url.path;
        http.Response result(List rows) => http.Response(jsonEncode(rows), 200);
        if (path.endsWith(':runQuery')) {
          final cursor = body['structuredQuery']['startAt']?['values'][1]
              ['referenceValue'];
          cursors.add(cursor as String?);
          expect(cursors.length, lessThanOrEqualTo(3));
          final limit = body['structuredQuery']['limit'] as int;
          final start =
              cursor == null ? 0 : ids.indexOf(cursor.split('/').last) + 1;
          return result([
            for (final id in ids.skip(start).take(limit))
              {'readTime': now, 'document': root(id)},
          ]);
        }
        if (path.endsWith(':runAggregationQuery')) {
          counts++;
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
        expect(path, endsWith(':batchGet'));
        final name = body['documents'].single as String;
        if (name.contains('/likes/')) likes++;
        expect(name, startsWith('$base/'));
        final id = name.substring(base.length + 1).split('/').first;
        return result([
          {
            'readTime': now,
            if (name.endsWith('/body/post'))
              'found': document(name, {
                'uid': {'stringValue': id == ids.last ? 'other' : 'same'},
                'text': {'stringValue': 'Identical text'},
              })
            else if (name.contains('/likes/'))
              'missing': name
            else
              'found': root(id),
          }
        ]);
      }),
    );
    final visible = await service.list();
    expect(visible.items.map((item) => item.id), ids.take(12));
    expect(visible.nextCursor, '$now|${ids[11]}');
    expect(counts, 24);
    expect(likes, 12);
    final target = visible.items.first;
    counts = likes = 0;
    cursors.clear();
    await service.hideAuthor(target);
    expect(await service.get(ids[2]), isNull);
    final page = await service.list();
    expect(cursors, [null, '$base/${ids[11]}', '$base/${ids[23]}']);
    expect(page.items.single.id, ids.last);
    expect(page.nextCursor, isNull);
    expect(counts, 2);
    expect(likes, 1);
  });

  test('guests cannot publish or comment and storage errors are recoverable',
      () async {
    var calls = 0;
    final service = CommunityStoryService(
        endpoint: testEndpoint,
        memberToken: () async => null,
        client: MockClient((_) async {
          calls++;
          throw http.ClientException('offline');
        }));
    await expectLater(service.publish('Statut', requestId: 'p'),
        throwsA(errorCode('unauthenticated')));
    await expectLater(service.comment(id, 'Texte', requestId: 'c'),
        throwsA(errorCode('unauthenticated')));
    await expectLater(service.publish('🎉' * 501, requestId: 'p'),
        throwsA(errorCode('invalid-argument')));
    await expectLater(service.comment(id, '  ', requestId: 'c'),
        throwsA(errorCode('invalid-argument')));
    expect(calls, 0);
    await expectLater(service.list(), throwsA(errorCode('unavailable')));
  });

  test('missing link differs from denied reads and a missing service',
      () async {
    var response = http.Response(
        jsonEncode([
          {'missing': 'unused', 'readTime': '2026-01-01T00:00:00Z'}
        ]),
        200);
    final service = CommunityStoryService(
        endpoint: testEndpoint,
        memberToken: () async => null,
        client: MockClient((_) async => response));
    expect(await service.get(id), isNull);
    response = http.Response(
        jsonEncode({
          'error': {'status': 'PERMISSION_DENIED'}
        }),
        403);
    await expectLater(service.get(id), throwsA(errorCode('permission-denied')));
    response = http.Response('unavailable', 404);
    await expectLater(service.get(id), throwsA(errorCode('unavailable')));
  });
}
