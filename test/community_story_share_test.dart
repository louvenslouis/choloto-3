import 'package:choloto/community/community_story_link.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/community_story_viewer.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:choloto/services/poster_tracking.dart';
// ignore: depend_on_referenced_packages
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

class _SharedStory extends Fake implements CommunityStoryService {
  _SharedStory(this.post);
  final CommunityPost post;

  @override
  Future<CommunityPost?> get(String id) async => post.id == id ? post : null;
}

class _ShareSheet extends SharePlatform {
  Uri? uri;
  bool supported = true;

  @override
  Future<ShareResult> shareUri(Uri uri, {Rect? sharePositionOrigin}) async {
    expect(sharePositionOrigin?.isEmpty, false);
    this.uri = uri;
    if (!supported) throw UnsupportedError('share');
    return const ShareResult('', ShareResultStatus.success);
  }
}

void main() {
  testWidgets(
      'a shared status opens, shares only its link and expires on screen',
      (tester) async {
    PosterTracking.instance =
        PosterTracking(member: () => 'sender', send: (event, account) async {});
    final sheet = _ShareSheet();
    final previousPlatform = SharePlatform.instance;
    SharePlatform.instance = sheet;
    addTearDown(() => SharePlatform.instance = previousPlatform);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final clock = tester.binding.clock;
    final expiresAt = clock.now().add(const Duration(seconds: 5));
    final post = CommunityPost(
      id: 'a' * 64,
      text: 'Anonymous message',
      createdAt: expiresAt.subtract(const Duration(hours: 24)),
      expiresAt: expiresAt,
      likeCount: 0,
      commentCount: 0,
      liked: false,
      now: clock.now,
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: CommunityStoryViewer(
        initialStoryId: post.id,
        service: _SharedStory(post),
        shareUri: communityStoryShareUri,
        onClose: () {},
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(post.text), findsOneWidget);
    await tester.tap(find.byTooltip('Share'));
    await tester.pump();
    final shared = sheet.uri!;
    expect(shared.queryParameters,
        {'story': post.id, 'ref': 'p1_7adf7e8134eeabdcb56a74a0da0b7838'});
    expect(shared.path, communityStoryShareUri(post.id).path);
    expect(copied, isNull);

    sheet.supported = false;
    await tester.tap(find.byTooltip('Share'));
    await tester.pump();
    expect(copied, shared.toString());
    expect(find.text('Link copied.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('This status is no longer available.'), findsOneWidget);
    expect(find.text(post.text), findsNothing);
    expect(find.byTooltip('Share'), findsNothing);
  });
}
