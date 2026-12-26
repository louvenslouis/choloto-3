import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/community/community_story_composer.dart';
import 'package:choloto/community/community_story_content.dart';
import 'package:choloto/community/community_story_media.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/community_story_viewer.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/flutter_flow_widgets.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:choloto/stories/story_viewer_shell.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:choloto/support/support_audio_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
// Match the home screen's offline font fixture.
// ignore: implementation_imports
import 'package:google_fonts/src/google_fonts_base.dart' as font_testing;

import 'support_voice_test.dart' show FakeVoiceRecorder;

class _Fonts extends Fake implements AssetManifest {
  @override
  List<String> listAssets() => [
        'Inter-Regular.ttf',
        'Inter-Medium.ttf',
        'Inter-SemiBold.ttf',
        'Inter-Bold.ttf'
      ];
}

class _Member extends Fake implements BaseAuthUser {
  @override
  bool get loggedIn => true;
  @override
  String get uid => 'owner';
  @override
  bool get isAnonymous => false;
}

class _Stories extends Fake implements CommunityStoryService {
  _Stories(this.now, this.image);
  final DateTime Function() now;
  final Uint8List image;
  final attempts = <String>[];
  final reads = <String>[];
  bool fail = false;
  late final createdAt = now();
  bool liked = false;
  bool textFirst = false;
  CommunityPost post(CommunityMedia? type, String text, {String? id}) =>
      CommunityPost(
        id: id ?? type?.name ?? 'message',
        media: type,
        durationMs: type == CommunityMedia.voice ? 1000 : null,
        text: text,
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        expiresAt: createdAt.add(const Duration(minutes: 1)),
        now: now,
        likeCount: liked ? 3 : 2,
        commentCount: 3,
        liked: liked,
      );

  @override
  Future<CommunityPost> publishMedia(
    String value, {
    required CommunityMedia media,
    required Uint8List bytes,
    required String language,
    required String requestId,
  }) async {
    attempts.add(requestId);
    if (fail) throw const CommunityStoryException('unavailable');
    if (media == CommunityMedia.voice) {
      expect(SupportAudio.fromWav(bytes).durationMs, 1000);
    } else {
      expect(bytes.take(2), [255, 216]);
    }
    return post(media, value);
  }

  @override
  Future<CommunityPage<CommunityPost>> list({String? cursor}) async =>
      CommunityPage(items: [
        if (textFirst) post(null, 'Bon dimanche !'),
        post(CommunityMedia.image, 'Bon chans pou tout moun !'),
        post(CommunityMedia.voice, ''),
        if (!textFirst) post(null, 'Bon chans pou tout moun !'),
        post(null, 'Bon dimanche !\n' * 33, id: 'long'),
      ]);

  @override
  Future<CommunityPage<CommunityComment>> comments(String id,
          {String? cursor}) async =>
      const CommunityPage(items: []);

  @override
  Future<CommunityPost> setLiked(String id, bool value) async {
    liked = value;
    return post(null, 'Bon dimanche !');
  }

  @override
  Future<Uint8List> loadMedia(CommunityPost post) async {
    reads.add(post.id);
    if (fail) throw const CommunityStoryException('unavailable');
    return post.media == CommunityMedia.voice
        ? SupportAudio.fromPcm(Uint8List(16000)).bytes
        : image;
  }
}

const captures = String.fromEnvironment('COMMUNITY_VISUAL_DIR');
const frame = ValueKey('community-capture');
Future<void> capture(WidgetTester tester, String name) async {
  if (captures.isEmpty) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$captures/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List image;
  setUpAll(() async {
    image = Uint8List.sublistView(
        await rootBundle.load('assets/images/bg_bingo_-_Moyenne.jpeg'));
    final title = await rootBundle.load(
        'assets/fonts/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf');
    const interFont = String.fromEnvironment('HOME_INTER_FONT');
    final inter = interFont.isEmpty
        ? title
        : ByteData.sublistView(await File(interFont).readAsBytes());
    await (FontLoader('Google sans flex')..addFont(Future.value(title))).load();
    await (FontLoader('Inter')..addFont(Future.value(inter))).load();
    await (FontLoader('Roboto')..addFont(Future.value(inter))).load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    font_testing.assetManifest = _Fonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path.startsWith('Inter-')) return inter;
      return ByteData.sublistView(
          File('build/unit_test_assets/$path').readAsBytesSync());
    });
    await GoogleFonts.pendingFonts([
      GoogleFonts.inter(),
      GoogleFonts.inter(fontWeight: FontWeight.w600),
    ]);
  });
  testWidgets('progress waits for touch, menus, comments, photos and voice',
      (tester) async {
    final old = AppStateNotifier.instance.user;
    AppStateNotifier.instance.user = _Member();
    addTearDown(() => AppStateNotifier.instance.user = old);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final service = _Stories(tester.binding.clock.now, image)..textFirst = true;
    var closed = 0;
    await tester.pumpWidget(MaterialApp(
      theme: DarkModeTheme().materialTheme,
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: CommunityStoryViewer(
          service: service, shareUri: Uri.parse, onClose: () => closed++),
    ));
    final content = find.byType(CommunityStoryContent);
    double progress() => tester
        .widget<StoryViewerShell>(find.byType(StoryViewerShell))
        .progressAnimation
        .value;
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(progress(), inExclusiveRange(0, 1));
    final held = await tester.startGesture(tester.getCenter(content));
    final before = progress();
    await tester.pump(const Duration(seconds: 9));
    expect(progress(), before);
    await held.up();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('community-like')));
    await tester.pump();
    await tester.pump();
    expect(service.liked, isTrue);
    expect(progress(), before);
    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsOneWidget);
    expect(progress(), before);
    await tester.tapAt(const Offset(24, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.flingFrom(
        tester.getCenter(content), const Offset(0, -155), 900);
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('community-comment-input'));
    expect(input, findsOneWidget);
    final reading = progress();
    await tester.pump(const Duration(seconds: 8));
    expect(progress(), reading);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    service.fail = true;
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(service.reads, ['image']);
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    expect(progress(), 0);
    service.fail = false;
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pump();
    await tester.pump();
    await tester.runAsync(() async {
      final photo = tester
          .widgetList<Image>(find.byType(Image))
          .firstWhere((img) => img.image is MemoryImage);
      await precacheImage(photo.image, tester.element(content));
    });
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(find.byType(SupportAudioPlayer), findsOneWidget);
    expect(service.reads, ['image', 'image']);
    await tester.pump(const Duration(seconds: 8));
    expect(progress(), 0);
    expect(closed, 0);
    await tester.flingFrom(
        tester.getCenter(content), const Offset(0, 155), 900);
    expect(closed, 1);
  });

  for (final locale in ['fr', 'en', 'cr']) {
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(1440, 900)
    ]) {
      final label = '$locale-${size.width.toInt()}';
      testWidgets('media composer and reader $label', (tester) async {
        final old = AppStateNotifier.instance.user;
        AppStateNotifier.instance.user = _Member();
        addTearDown(() => AppStateNotifier.instance.user = old);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.platformBrightnessTestValue =
            size.width == 320 ? Brightness.light : Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewInsets);
        final service = _Stories(tester.binding.clock.now, image);
        final recorder = FakeVoiceRecorder();
        CommunityPost? sent;
        Widget app(Widget screen) => MaterialApp(
              theme: DarkModeTheme().materialTheme,
              locale: Locale(locale),
              supportedLocales: const [
                Locale('fr'),
                Locale('en'),
                Locale('cr')
              ],
              localizationsDelegates: const [
                FFLocalizationsDelegate(),
                ...GlobalMaterialLocalizations.delegates,
                FallbackMaterialLocalizationDelegate(),
                FallbackCupertinoLocalizationDelegate(),
              ],
              builder: (context, child) => RepaintBoundary(
                  key: frame,
                  child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                          disableAnimations: true,
                          textScaler:
                              TextScaler.linear(locale == 'cr' ? 1.3 : 1)),
                      child: child!)),
              home: screen,
            );
        await tester.pumpWidget(app(Builder(
            builder: (context) => Scaffold(
                body: Center(
                    child: IconButton(
                        icon: const Icon(Icons.add_rounded),
                        onPressed: () async {
                          sent = await showCommunityStoryEditor(context,
                              service: service,
                              recorderFactory: () => recorder,
                              pickImage: () async => image);
                        }))))));
        await tester.pumpAndSettle();
        Future<void> tap(Finder button) async {
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        final open = find.byIcon(Icons.add_rounded);
        final send = find.byKey(const ValueKey('community-publish'));
        final mic = find.byIcon(Icons.mic_rounded);
        final remove = find.byIcon(Icons.delete_outline_rounded);
        final input = find.byKey(const ValueKey('community-post-input'));
        await tap(open);
        expect(tester.widget<FFButtonWidget>(send).onPressed, isNull);
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pumpAndSettle();
        await capture(tester, 'composer-$label');
        recorder.denied = true;
        await tap(mic);
        expect(find.byIcon(Icons.stop_rounded), findsNothing);
        recorder.denied = false;
        await tap(mic);
        expect(send, findsNothing);
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('0:03 / 0:30'), findsOneWidget);
        await capture(tester, 'record-$label');
        await tap(remove);
        expect(recorder.stops, 0);
        await tap(mic);
        if (locale == 'fr') {
          await tester.pump(const Duration(seconds: 30));
          await tester.pumpAndSettle();
        } else {
          await tap(find.byIcon(Icons.stop_rounded));
        }
        expect(recorder.stops, 1);
        expect(find.byType(SupportAudioPlayer), findsOneWidget);
        expect(find.text('0:00 / 0:01'), findsOneWidget);
        await capture(tester, 'preview-$label');
        await tap(remove);
        expect(tester.widget<FFButtonWidget>(send).onPressed, isNull);
        await tap(mic);
        recorder.finishAtLimit!();
        await tester.pumpAndSettle();
        service.fail = true;
        await tap(send);
        expect(sent, isNull);
        expect(find.byType(SupportAudioPlayer), findsOneWidget);
        service.fail = false;
        await tap(send);
        expect(sent!.media, CommunityMedia.voice);
        expect(sent!.text, isEmpty);
        expect(service.attempts[0], service.attempts[1]);
        expect(recorder.disposals, 1);

        await tap(open);
        await tester.tap(find.byIcon(Icons.add_photo_alternate_outlined));
        await tester.pump();
        for (int i = 0;
            i < 100 && find.byType(CommunityStoryMedia).evaluate().isEmpty;
            i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.byType(CommunityStoryMedia), findsOneWidget);
        expect(tester.widget<FFButtonWidget>(send).onPressed, isNotNull);
        final caption = locale == 'en' ? '' : 'Bon chans !';
        await tester.enterText(input, caption);
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pumpAndSettle();
        await capture(tester, 'picture-$label');
        if (size.width == 320) {
          tester.view.viewInsets = const FakeViewPadding(bottom: 260);
          await tester.pumpAndSettle();
          await tester.ensureVisible(send);
          await tester.pumpAndSettle();
        }
        await tap(send);
        expect(sent!.media, CommunityMedia.image);
        expect(sent!.text, caption);
        tester.view.resetViewInsets();

        service.fail = true;
        await tester.pumpWidget(app(CommunityStoryViewer(
            service: service,
            shareUri: (id) => Uri(path: id),
            onClose: () {})));
        await tester.pumpAndSettle();
        expect(service.reads, ['image']);
        service.fail = false;
        await tap(find.byIcon(Icons.refresh_rounded));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pumpAndSettle();
        expect(find.text('Bon chans pou tout moun !'), findsOneWidget);
        await capture(tester, 'image-reader-$label');
        await tester.tapAt(tester.getCenter(
            find.byKey(const ValueKey('community-story-next-area'))));
        await tester.pumpAndSettle();
        expect(service.reads, ['image', 'image']);
        final player =
            tester.widget<SupportAudioPlayer>(find.byType(SupportAudioPlayer));
        expect((await player.load()).durationMs, 1000);
        expect(service.reads.last, 'voice');
        await capture(tester, 'voice-reader-$label');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        final content = find.byType(CommunityStoryContent);
        expect(find.text('Bon chans pou tout moun !'), findsOneWidget);
        await tester.runAsync(() async {
          await precacheImage(
              const AssetImage('assets/images/bingo/story_ticket.webp'),
              tester.element(content));
        });
        await tester.pump();
        await capture(tester, 'text-reader-$label');
        if (size.width == 390 && locale == 'fr') {
          expect(find.byKey(const ValueKey('community-story-ticket')),
              findsOneWidget);
        }
        await tester.tapAt(tester.getCenter(content) + const Offset(55, 0));
        await tester.pumpAndSettle();
        expect(find.textContaining('Bon dimanche !'), findsOneWidget);
        final longMessage = find.textContaining('Bon dimanche !');
        final initialTop = tester.getTopLeft(longMessage).dy;
        await tester.flingFrom(
            tester.getCenter(content), const Offset(0, -130), 700);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(longMessage).dy, lessThan(initialTop));
        expect(find.byKey(const ValueKey('community-comment-input')),
            findsNothing);
        await tester.tapAt(tester.getCenter(content) - const Offset(55, 0));
        await tester.pumpAndSettle();
        expect(find.text('Bon chans pou tout moun !'), findsOneWidget);
        await tap(find.byKey(const ValueKey('community-story-comment-open')));
        expect(tester.testTextInput.isVisible, isTrue);
        await tap(find.byIcon(Icons.close_rounded));
        await tester.flingFrom(
            tester.getCenter(content), const Offset(145, 0), 900);
        await tester.pumpAndSettle();
        expect(find.byType(SupportAudioPlayer), findsOneWidget);
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
        expect(find.byType(CommunityStoryMedia), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
