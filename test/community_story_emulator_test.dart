import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:choloto/community/community_media_preparation.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/services/public_username.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  const checkSuspension = bool.fromEnvironment('COMMUNITY_SUSPENSION_EMULATOR');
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
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      Future<Map<String, dynamic>> signUp({bool anonymous = false}) async {
        final auth = await http.post(
          Uri.parse(
              'http://127.0.0.1:$authPort/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            if (!anonymous) ...{
              'email': '${CommunityStoryService.newRequestId()}@community.test',
              'password': 'demo-password',
            },
            'returnSecureToken': true,
          }),
        );
        expect(auth.statusCode, 200);
        return jsonDecode(auth.body) as Map<String, dynamic>;
      }

      CommunityStoryService account(Map<String, dynamic> credentials) =>
          CommunityStoryService(
            endpoint: endpoint,
            mediaEndpoint: mediaEndpoint,
            memberToken: () async => credentials['idToken'] as String,
          );
      final author = await signUp();
      final member = account(author);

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
      final byline = PublicUsername.forUser(author['localId']);
      expect(byline, isNotNull);
      expect((await visitor.get(status.id))!.publicUsername, byline);
      expect((await visitor.comments(status.id)).items.single.publicUsername,
          byline);
      expect(responses.first.comment.publicUsername, byline);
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

      // The reader's choice must never create a partial first-login profile.
      final credentials = await signUp();
      final reader = account(credentials);
      final profile = Uri.parse("$endpoint/user/${credentials['localId']}");
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': "Bearer ${credentials['idToken']}",
      };
      final initial = await http.get(profile, headers: headers);
      expect(initial.statusCode, anyOf(200, 404));
      final foreign = (await reader.get(status.id))!;
      expect(foreign.canHideAuthor, isTrue);
      expect(edited.canHideAuthor, isFalse);
      await expectLater(
          member.hideAuthor(edited), throwsA(isA<CommunityStoryException>()));
      await expectLater(
          member.hideAuthor(foreign), throwsA(isA<CommunityStoryException>()));
      // With Functions running, onAuthUserCreated can win the race between
      // the first read and the write. Exercise absence with Auth + Firestore.
      if (!const bool.fromEnvironment('COMMUNITY_MEDIA_EMULATOR') &&
          !checkSuspension) {
        expect(initial.statusCode, 404);
        await expectLater(reader.hideAuthor(foreign),
            throwsA(isA<CommunityStoryException>()));
        expect((await http.get(profile, headers: headers)).statusCode, 404);
      }
      final created = await http.patch(
          profile.replace(queryParameters: {
            'updateMask.fieldPaths': ['uid', 'device'],
          }),
          headers: headers,
          body: jsonEncode({
            'fields': {
              'uid': {'stringValue': credentials['localId']},
              'device': {'stringValue': 'Android'},
            }
          }));
      expect(created.statusCode, 200);
      final own = await reader.publish('Mon statut',
          requestId: CommunityStoryService.newRequestId());
      await reader.hideAuthor(foreign);
      await reader.hideAuthor(foreign);
      final saved = await http.get(profile, headers: headers);
      final fields = jsonDecode(saved.body)['fields'];
      expect(fields['community_hidden_authors']['arrayValue']['values'],
          hasLength(1));
      expect(fields['device']['stringValue'], 'Android');
      expect(saved.body, isNot(contains(author['localId'])));
      final secondDevice = account(credentials);
      final entries = await secondDevice.hiddenAuthors();
      expect(entries, hasLength(1));
      expect(entries.single.hiddenAt, isNotNull);
      await expectLater(member.restoreAuthors(entries),
          throwsA(isA<CommunityStoryException>()));
      expect(await secondDevice.get(status.id), isNull);
      final futurePost = await member.publish('Encore',
          requestId: CommunityStoryService.newRequestId());
      expect(await secondDevice.get(futurePost.id), isNull);
      final visible = (await secondDevice.list()).items.map((p) => p.id);
      expect(visible, contains(own.id));
      expect(visible, isNot(contains(status.id)));
      expect(visible, isNot(contains(futurePost.id)));
      expect((await visitor.get(futurePost.id))!.text, 'Encore');
      expect((await member.get(status.id))!.isMine, isTrue);
      final otherAuthor = account(await signUp());
      final otherPost = await otherAuthor.publish('Autre',
          requestId: CommunityStoryService.newRequestId());
      await reader.hideAuthor((await reader.get(otherPost.id))!);
      await secondDevice.restoreAuthors(entries);
      expect((await reader.get(status.id))!.text, 'Nouvo tèks');
      expect(await reader.get(otherPost.id), isNull);
      expect((await reader.hiddenAuthors()).single.hiddenAt, isNotNull);
      await reader.hideAuthor(foreign);
      await secondDevice.restoreAuthors(await secondDevice.hiddenAuthors());
      expect(await reader.hiddenAuthors(), isEmpty);
      final after = jsonDecode(
          (await http.get(profile, headers: headers)).body)['fields'];
      expect(after['device']['stringValue'], 'Android');
      expect(
          after['community_hidden_at']?['mapValue']?['fields'] ?? {}, isEmpty);
      expect((await reader.get(otherPost.id))!.text, 'Autre');
      await otherAuthor.deletePost(otherPost.id);
      await reader.hideAuthor(foreign);
      await member.deletePost(futurePost.id);
      await reader.deletePost(own.id);
      await member.deletePost(status.id);
      expect(await visitor.get(status.id), isNull);
      expect((await member.list()).items.map((post) => post.id),
          isNot(contains(status.id)));

      if (const bool.fromEnvironment('COMMUNITY_MEDIA_EMULATOR')) {
        for (final type in CommunityMedia.values) {
          final bytes = type == CommunityMedia.image
              ? prepareCommunityImage(
                  await File('assets/images/Florida.png').readAsBytes())
              : SupportAudio.fromPcm(Uint8List(480000)).bytes;
          final key = CommunityStoryService.newRequestId();
          final caption = type == CommunityMedia.image ? '' : 'Bon chans 🌞';
          final compressed = type == CommunityMedia.voice
              ? compressCommunityVoice(bytes)
              : null;
          Future<CommunityPost> send(CommunityStoryService service,
                  {bool legacy = false}) =>
              service.publishMedia(caption,
                  bytes: bytes,
                  media: type,
                  compressedVoice: legacy ? null : compressed,
                  language: 'fr',
                  requestId: key);
          await expectLater(send(visitor), denied);
          final post = await send(member);
          expect(post.media, type);
          expect(post.durationMs, type == CommunityMedia.voice ? 30000 : null);
          expect(post.text, caption);
          expect((await send(member, legacy: true)).id, post.id);
          final shared = (await visitor.get(post.id))!;
          expect(shared.media, type);
          expect(await secondDevice.get(post.id), isNull);
          expect(await visitor.loadMedia(shared), orderedEquals(bytes));
          expect(await visitor.loadMedia(shared), orderedEquals(bytes));
          expect(await member.loadMedia(post), orderedEquals(bytes));
          expect((await visitor.setLiked(post.id, true)).media, type);
          final changed = await member.edit(post, 'Nouvo tèks');
          final cleared = await member.edit(changed, '');
          expect(cleared.text, isEmpty);
          expect(cleared.expiresAt, post.expiresAt);
          expect((await visitor.get(post.id))!.text, isEmpty);
          await member.deletePost(post.id);
          // An old page still holds its post. Replaying must consult the
          // active() rule even before the feed learns about the deletion.
          await expectLater(visitor.loadMedia(shared),
              throwsA(isA<CommunityStoryException>()));
          expect(await visitor.get(post.id), isNull);
          await expectLater(visitor.loadMedia(shared),
              throwsA(isA<CommunityStoryException>()));
        }
      }

      final first = await member.publish('Bonjour',
          requestId: CommunityStoryService.newRequestId());
      await visitor.hideAuthor((await visitor.get(first.id))!);
      expect(await guest().get(first.id), isNull);
      final second = await member.publish('Salut',
          requestId: CommunityStoryService.newRequestId());
      expect(await guest().get(second.id), isNull);
      expect((await member.get(first.id))!.text, 'Bonjour');
      final otherGuest = CommunityStoryService(
          endpoint: endpoint, memberToken: () async => null);
      expect((await otherGuest.get(second.id))!.text, 'Salut');
      expect(await otherGuest.hiddenAuthors(), isEmpty);
      final guestEntries = await guest().hiddenAuthors();
      expect(guestEntries.single.hiddenAt, isNotNull);
      await expectLater(otherGuest.restoreAuthors(guestEntries),
          throwsA(isA<CommunityStoryException>()));
      await visitor.restoreAuthors(guestEntries);
      expect(await guest().hiddenAuthors(), isEmpty);
      expect((await visitor.get(first.id))!.text, 'Bonjour');

      if (checkSuspension) {
        await reader.restoreAuthors(await reader.hiddenAuthors());
        final anonymous = account(await signUp(anonymous: true));
        final thirdReporter = account(await signUp());
        Future<http.Response> readBan() => http.get(
              Uri.parse("$endpoint/communityBans/${author['localId']}"),
              headers: {'Authorization': "Bearer ${author['idToken']}"},
            );

        // Only two distinct members other than the author have reported.
        await visitor.report(first.id);
        await anonymous.report(first.id);
        await member.report(first.id);
        await reader.report(first.id);
        await secondDevice.report(first.id);
        await otherAuthor.report(first.id);
        await Future<void>.delayed(const Duration(seconds: 1));
        expect((await readBan()).statusCode, 404);
        final beforeThird = await member.publish('Toujours actif',
            requestId: CommunityStoryService.newRequestId());
        final independent = await otherAuthor.publish('Autre auteur',
            requestId: CommunityStoryService.newRequestId());

        await thirdReporter.report(first.id);
        final wait = Stopwatch()..start();
        var ban = await readBan();
        while (ban.statusCode == 404 &&
            wait.elapsed < const Duration(seconds: 15)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          ban = await readBan();
        }
        expect(ban.statusCode, 200, reason: 'Missing automatic suspension');
        final dates = jsonDecode(ban.body)['fields'];
        final started = DateTime.parse(dates['startedAt']['timestampValue']);
        final until = DateTime.parse(dates['until']['timestampValue']);
        expect(started.isBefore(beforeThird.createdAt), isFalse);
        expect(until.difference(started), const Duration(hours: 24));

        final suspended = throwsA(isA<CommunityStoryException>()
            .having((error) => error.code, 'code', 'permission-denied')
            .having((error) => error.automaticSuspension, 'automatic', isTrue)
            .having((error) => error.suspendedUntil, 'suspendedUntil', until));
        await expectLater(member.checkWritingAccess(), suspended);
        await expectLater(
            member.publish('Bloqué',
                requestId: CommunityStoryService.newRequestId()),
            suspended);
        await expectLater(member.edit(first, 'Modification'), suspended);
        await expectLater(
            member.comment(independent.id, 'Réponse',
                requestId: CommunityStoryService.newRequestId()),
            suspended);
        // The trigger updates all of the author's feed entries asynchronously.
        wait.reset();
        while (await visitor.get(first.id) != null &&
            wait.elapsed < const Duration(seconds: 15)) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
        for (final user in [visitor, anonymous, reader]) {
          final feed = (await user.list()).items.map((entry) => entry.id);
          expect(feed, contains(independent.id));
          for (final hidden in [first, second, beforeThird]) {
            expect(feed, isNot(contains(hidden.id)));
            expect(await user.get(hidden.id), isNull);
          }
        }
        expect((await member.setLiked(independent.id, true)).liked, isTrue);
        await member.report(independent.id);
        expect((await member.get(first.id))!.text, first.text);
        expect((await member.setLiked(first.id, true)).liked, isTrue);
        await member.deletePost(beforeThird.id);
        expect(await visitor.get(beforeThird.id), isNull);
        await otherAuthor.deletePost(independent.id);
      }
      await member.deletePost(first.id);
      await member.deletePost(second.id);
    },
    skip: !const bool.fromEnvironment('COMMUNITY_EMULATOR') && !checkSuspension,
    timeout: checkSuspension ? const Timeout(Duration(minutes: 2)) : null,
  );
}
