import 'dart:convert';

import 'package:choloto/community/community_story_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final testEndpoint = Uri.parse(
    'http://localhost:8080/v1/projects/demo-choloto/databases/(default)/documents');
final id = 'a' * 64;

Matcher errorCode(String code) =>
    isA<CommunityStoryException>().having((error) => error.code, 'code', code);

void main() {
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
    expect(post.remaining.inMilliseconds, inInclusiveRange(1, 10000));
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
