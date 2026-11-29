import 'dart:convert';

import 'package:choloto/community/community_story_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final testEndpoint = Uri.parse('http://localhost:5001/communityStories');
const testPost = {
  'id': 'p',
  'text': 'Bon chans !',
  'createdAt': 1000,
  'expiresAt': 86401000,
  'likeCount': 1,
  'commentCount': 0,
  'liked': false,
};
const testComment = {'id': 'c', 'text': 'Merci !', 'createdAt': 5000};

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

  test('guest and member use independent credentials on every action',
      () async {
    final key = base64UrlEncode(List.filled(32, 1)).replaceAll('=', '');
    String? token;
    final payloads = <Map<String, dynamic>>[];
    final authHeaders = <String?>[];
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      memberToken: () async => token,
      guestIdentity: CommunityGuestIdentity(read: () async => key),
      client: MockClient((request) async {
        expect(request.url, testEndpoint);
        expect(request.method, 'POST');
        final data = jsonDecode(request.body)['data'] as Map<String, dynamic>;
        payloads.add(data);
        authHeaders.add(request.headers['authorization']);
        final result = switch (data['action']) {
          'list' => {
              'posts': [testPost],
              'nextCursor': 'after'
            },
          'comments' => {
              'comments': [testComment],
              'nextCursor': null
            },
          'comment' => {
              'post': {...testPost, 'commentCount': 1},
              'comment': testComment
            },
          'like' => {
              'post': {...testPost, 'liked': data['liked']}
            },
          'report' => {'reported': true},
          _ => {'post': testPost},
        };
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'result': {...result, 'serverTime': 5000},
            })),
            200);
      }),
    );

    final posts = await service.list();
    expect(posts.items.single.text, 'Bon chans !');
    expect((await service.list(cursor: posts.nextCursor)).nextCursor, 'after');
    final id = posts.items.single.id;
    await expectLater(service.publish('Bon chans !', requestId: 'guest-post'),
        throwsA(errorCode('unauthenticated')));
    await expectLater(
        service.comment(id, 'Merci !', requestId: 'guest-comment'),
        throwsA(errorCode('unauthenticated')));
    expect(payloads.map((payload) => payload['action']), ['list', 'list']);
    expect((await service.get(id))!.isExpired, isFalse);
    expect((await service.setLiked(id, true)).liked, isTrue);
    expect((await service.comments(id, cursor: 'older')).items.single.text,
        'Merci !');
    await service.report(id);
    expect(authHeaders, everyElement(isNull));
    expect(payloads.every((payload) => payload['guestKey'] == key), isTrue);
    expect(payloads[1]['cursor'], 'after');
    expect(payloads[3]['liked'], true);
    expect(payloads[4]['cursor'], 'older');

    token = 'member-test-token';
    expect(
        (await service.publish('  Bon chans ! ', requestId: 'publish-retry'))
            .id,
        id);
    expect(payloads.last, {
      'action': 'publish',
      'text': 'Bon chans !',
      'requestId': 'publish-retry'
    });
    final result =
        await service.comment(id, ' Merci ! ', requestId: 'comment-retry');
    expect(result.post.commentCount, 1);
    expect(result.comment.id, 'c');
    expect(payloads.last, {
      'action': 'comment',
      'id': id,
      'text': 'Merci !',
      'requestId': 'comment-retry'
    });
    await service.setLiked(id, false);
    expect(payloads.last, {'action': 'like', 'id': id, 'liked': false});
    expect(authHeaders.last, 'Bearer member-test-token');
    token = null;
    await service.get(id);
    expect(payloads.last['guestKey'], key);
    expect(authHeaders.last, isNull);
  });

  test(
      'server clock controls visibility at exactly 24 hours on a skewed device',
      () async {
    var serverTime = testPost['expiresAt']! as int;
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      memberToken: () async => 'token',
      client: MockClient((_) async => http.Response(
          jsonEncode({
            'result': {
              'posts': [testPost],
              'post': testPost,
              'nextCursor': null,
              'serverTime': serverTime,
            }
          }),
          200)),
    );
    expect((await service.list()).items, isEmpty);
    expect(await service.get('p'), isNull);
    serverTime -= 10000;
    final post = (await service.list()).items.single;
    expect(post.remaining.inMilliseconds, inInclusiveRange(1, 10000));
  });

  test('only a callable not-found resolves a shared post as missing', () async {
    var response = http.Response(
        jsonEncode({
          'error': {'status': 'NOT_FOUND'}
        }),
        404);
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      memberToken: () async => 'token',
      client: MockClient((_) async => response),
    );
    expect(await service.get('missing'), isNull);
    response = http.Response('Missing endpoint', 404);
    await expectLater(
        service.get('missing'), throwsA(errorCode('unavailable')));
    response = http.Response(
        jsonEncode({
          'error': {'status': 'RESOURCE_EXHAUSTED'}
        }),
        429);
    await expectLater(
        service.get('p'), throwsA(errorCode('resource-exhausted')));
  });

  test('a transport failure is exposed as a recoverable offline state',
      () async {
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      memberToken: () async => 'token',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(service.list(), throwsA(errorCode('unavailable')));
  });

  test('validates trimmed Unicode text before calling the API', () async {
    var calls = 0;
    final service = CommunityStoryService(
      endpoint: testEndpoint,
      memberToken: () async => 'token',
      client: MockClient((_) async {
        calls++;
        return http.Response(
            jsonEncode({
              'result': {'post': testPost, 'serverTime': 1000}
            }),
            200);
      }),
    );
    final request = CommunityStoryService.newRequestId();
    expect(request, matches(RegExp(r'^[A-Za-z0-9_-]{16,80}$')));
    await expectLater(service.publish('   ', requestId: request),
        throwsA(errorCode('invalid-argument')));
    await expectLater(service.publish('🎉' * 501, requestId: request),
        throwsA(errorCode('invalid-argument')));
    await expectLater(service.comment('p', '🎉' * 301, requestId: request),
        throwsA(errorCode('invalid-argument')));
    expect(calls, 0);
    await service.publish('🎉' * 500, requestId: request);
    expect(calls, 1);
  });
}
