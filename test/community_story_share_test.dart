import 'dart:async';

import 'package:choloto/app_state.dart';
import 'package:choloto/community/community_story_link.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/community_story_viewer.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/services/poster_tracking.dart';
import 'package:choloto/stories/story_viewer_shell.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support_voice_test.dart' show FakeAudioPlayer;

class _SharedStory extends Fake implements CommunityStoryService {
  _SharedStory(this.post);
  final CommunityPost post;
  int reads = 0;

  @override
  Future<CommunityPost?> get(String id) async => post.id == id ? post : null;

  @override
  Future<Uint8List> loadMedia(CommunityPost post) async {
    reads++;
    return SupportAudio.fromPcm(Uint8List(64000)).bytes;
  }
}

class _ShareSheet extends SharePlatform {
  Uri? uri;
  bool supported = true;
  Completer<ShareResult>? pending;
  VoidCallback? onOpen;

  @override
  Future<ShareResult> shareUri(Uri uri, {Rect? sharePositionOrigin}) async {
    expect(sharePositionOrigin?.isEmpty, false);
    this.uri = uri;
    onOpen?.call();
    if (!supported) throw UnsupportedError('share');
    if (pending != null) return pending!.future;
    return const ShareResult('', ShareResultStatus.success);
  }
}

void main() {
  for (final muted in [false, true]) {
    testWidgets('sharing holds the current voice until return (muted: $muted)',
        (tester) async {
      SharedPreferences.setMockInitialValues({'settings.soundEffects': !muted});
      FFAppState.reset();
      addTearDown(FFAppState.reset);
      await FFAppState().initializePersistedState();
      final tracking = PosterTracking.instance;
      PosterTracking.instance = PosterTracking(
          member: () => 'sender', send: (event, account) async {});
      addTearDown(() => PosterTracking.instance = tracking);
      final previous = SharePlatform.instance;
      final sheet = _ShareSheet();
      SharePlatform.instance = sheet;
      addTearDown(() => SharePlatform.instance = previous);
      final player = FakeAudioPlayer();
      final clock = tester.binding.clock;
      final post = CommunityPost(
        id: 'b' * 64,
        text: '',
        media: CommunityMedia.voice,
        durationMs: 4000,
        createdAt: clock.now(),
        expiresAt: clock.now().add(const Duration(minutes: 1)),
        likeCount: 0,
        commentCount: 0,
        liked: false,
        now: clock.now,
      );
      final service = _SharedStory(post);
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: CommunityStoryViewer(
          initialStoryId: post.id,
          service: service,
          playerFactory: () => player,
          shareUri: communityStoryShareUri,
          onClose: () {},
        ),
      ));
      double progress() => tester
          .widget<StoryViewerShell>(find.byType(StoryViewerShell))
          .progressAnimation
          .value;
      await tester.pump();
      await tester.pump();
      if (!muted) player.positions.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(progress(), .25);
      final share = find.byKey(const ValueKey('community-story-share'));
      int? pausesAtOpen;
      sheet.onOpen = () => pausesAtOpen = player.pauses;
      sheet.pending = Completer<ShareResult>();
      await tester.tap(share);
      expect(pausesAtOpen, muted ? 0 : 1);
      await tester.pump(const Duration(seconds: 6));
      expect(progress(), .25);
      final lifecycle = tester.binding.handleAppLifecycleStateChanged;
      lifecycle(AppLifecycleState.inactive);
      sheet.pending!
          .complete(const ShareResult('', ShareResultStatus.dismissed));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(player.plays, muted ? 0 : 1);
      expect(progress(), .25);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      if (!muted) player.positions.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(progress(), .5);
      expect(player.plays, muted ? 0 : 2);

      sheet.pending = Completer<ShareResult>();
      await tester.tap(share);
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(progress(), .5);
      expect(player.plays, muted ? 0 : 2);
      sheet.pending!.complete(const ShareResult('', ShareResultStatus.success));
      await tester.idle();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(progress(), closeTo(muted ? .6 : .5, .001));
      expect(player.plays, muted ? 0 : 3);

      await tester.tap(find.byKey(const ValueKey('support-audio-play')));
      await tester.pump();
      final paused = progress();
      sheet.pending = null;
      await tester.tap(share);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(progress(), paused);
      expect(player.plays, muted ? 0 : 3);
      expect(player.seeks, isEmpty);
      expect(service.reads, muted ? 0 : 1);
      await tester.pumpWidget(const SizedBox());
    });
  }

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
