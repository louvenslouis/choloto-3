import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/payments/proof_image.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'members write while guests can read, like and report',
    () async {
      const firestorePort =
          int.fromEnvironment('COMMUNITY_FIRESTORE_PORT', defaultValue: 8080);
      const authPort =
          int.fromEnvironment('COMMUNITY_AUTH_PORT', defaultValue: 9099);
      final endpoint = Uri.parse(
        'http://127.0.0.1:$firestorePort/v1/projects/demo-choloto/databases/(default)/documents',
      );
      final mediaEndpoint = Uri.parse(
        'http://127.0.0.1:5001/demo-choloto/northamerica-northeast1/communityMedia',
      );
      String? storage;
      CommunityStoryService guest() => CommunityStoryService(
            endpoint: endpoint,
            mediaEndpoint: mediaEndpoint,
            memberToken: () async => null,
            guestIdentity: CommunityGuestIdentity(
              read: () async => storage,
              write: (key) async {
                storage = key;
              },
            ),
          );
      final auth = await http.post(
        Uri.parse(
            'http://127.0.0.1:$authPort/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': '${CommunityStoryService.newRequestId()}@community.test',
          'password': 'demo-password',
          'returnSecureToken': true,
        }),
      );
      expect(auth.statusCode, 200);
      final member = CommunityStoryService(
        endpoint: endpoint,
        mediaEndpoint: mediaEndpoint,
        memberToken: () async => jsonDecode(auth.body)['idToken'] as String,
      );

      final fullText = '🎉' * CommunityStoryService.maxPostLength;
      final fullComment = '🎉' * CommunityStoryService.maxCommentLength;
      final unicodeStatus = await member.publish(fullText,
          requestId: CommunityStoryService.newRequestId());
      final unicodeReply = await member.comment(unicodeStatus.id, fullComment,
          requestId: CommunityStoryService.newRequestId());
      expect(unicodeReply.comment.text, fullComment);
      await member.deletePost(unicodeStatus.id);

      final visitor = guest();
      final requestId = CommunityStoryService.newRequestId();
      final denied = throwsA(isA<CommunityStoryException>()
          .having((error) => error.code, 'code', 'unauthenticated'));
      await expectLater(
          visitor.publish('Guest status', requestId: requestId), denied);
      final status =
          await member.publish(' Bon chans ! ', requestId: requestId);
      expect(status.expiresAt.difference(status.createdAt),
          const Duration(hours: 24));
      expect((await member.publish('Bon chans !', requestId: requestId)).id,
          status.id);
      expect((await member.list()).items.map((post) => post.id),
          contains(status.id));
      expect((await member.get(status.id))!.text, 'Bon chans !');
      expect((await visitor.setLiked(status.id, true)).likeCount, 1);
      expect((await guest().get(status.id))!.liked, isTrue);
      expect((await member.get(status.id))!.liked, isFalse);
      expect((await member.setLiked(status.id, true)).likeCount, 2);
      expect((await member.setLiked(status.id, false)).likeCount, 1);
      final commentId = CommunityStoryService.newRequestId();
      await expectLater(
          visitor.comment(status.id, 'Guest comment', requestId: commentId),
          denied);
      final responses = await Future.wait([
        member.comment(status.id, 'Mèsi !', requestId: commentId),
        member.comment(status.id, 'Mèsi !', requestId: commentId),
      ]);
      expect(responses.first.comment.id, responses.last.comment.id);
      expect((await visitor.comments(status.id)).items.single.text, 'Mèsi !');
      expect((await visitor.get(status.id))!.commentCount, 1);
      await visitor.report(status.id);
      await visitor.report(status.id);
      expect(await guest().get('f' * 64), isNull);
      expect(status.isMine, isTrue);
      expect((await visitor.get(status.id))!.isMine, isFalse);
      await expectLater(visitor.edit(status, 'Unauthorized'), denied);
      await expectLater(visitor.deletePost(status.id), denied);
      final edited = await member.edit(status, 'Nouvo tèks');
      expect(edited.expiresAt, status.expiresAt);
      expect(edited.commentCount, 1);
      expect((await visitor.get(status.id))!.text, edited.text);
      await member.deletePost(status.id);
      expect(await visitor.get(status.id), isNull);
      expect((await member.list()).items.map((post) => post.id),
          isNot(contains(status.id)));

      if (const bool.fromEnvironment('COMMUNITY_MEDIA_EMULATOR')) {
        for (final type in CommunityMedia.values) {
          final bytes = type == CommunityMedia.image
              ? preparePaymentProof(
                  await File('assets/images/Florida.png').readAsBytes())
              : SupportAudio.fromPcm(Uint8List(480000)).bytes;
          final key = CommunityStoryService.newRequestId();
          final caption = type == CommunityMedia.image ? '' : 'Bon chans 🌞';
          Future<CommunityPost> send(CommunityStoryService service) =>
              service.publishMedia(caption,
                  bytes: bytes, media: type, language: 'fr', requestId: key);
          await expectLater(send(visitor), denied);
          final post = await send(member);
          expect(post.media, type);
          expect(post.durationMs, type == CommunityMedia.voice ? 30000 : null);
          expect(post.text, caption);
          expect((await send(member)).id, post.id);
          final shared = (await visitor.get(post.id))!;
          expect(shared.media, type);
          expect(await visitor.loadMedia(shared), orderedEquals(bytes));
          expect((await visitor.setLiked(post.id, true)).media, type);
          final changed = await member.edit(post, 'Nouvo tèks');
          final cleared = await member.edit(changed, '');
          expect(cleared.text, isEmpty);
          expect(cleared.expiresAt, post.expiresAt);
          expect((await visitor.get(post.id))!.text, isEmpty);
          await member.deletePost(post.id);
          expect(await visitor.get(post.id), isNull);
          await expectLater(visitor.loadMedia(shared),
              throwsA(isA<CommunityStoryException>()));
        }
      }
    },
    skip: !const bool.fromEnvironment('COMMUNITY_EMULATOR'),
  );
}
