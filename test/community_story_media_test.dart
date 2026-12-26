import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/community/community_story_composer.dart';
import 'package:choloto/community/community_story_content.dart';
import 'package:choloto/community/community_story_media.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/community_story_viewer.dart';
import 'package:choloto/components/voice_wave.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/flutter_flow_widgets.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:choloto/stories/story_backdrop.dart';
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
import 'support/username_fixture.dart';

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
  Uint8List? voiceUpload;
  Uint8List? photoUpload;
  bool fail = false;
  late final createdAt = now();
  bool liked = false;
  bool textFirst = false;
  int hidden = 0;
  final replies = <CommunityComment>[];
  final writer = TestUsername();
  final commenter = TestUsername();
  CommunityPost post(CommunityMedia? type, String text, {String? id}) =>
      CommunityPost(
        id: id ?? type?.name ?? 'message',
        publicUsername: id == 'long' ? null : writer,
        author: (
          reader: 'member',
          key: type == CommunityMedia.voice
              ? 'b'
              : id == 'long'
                  ? 'c'
                  : 'a'
        ),
        media: type,
        durationMs: type == CommunityMedia.voice ? 1000 : null,
        text: text,
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
        expiresAt: createdAt.add(const Duration(minutes: 1)),
        now: now,
        likeCount: id == 'long' ? 187 : (liked ? 3 : 2),
        commentCount: id == 'long' ? 1024 : (type == null ? replies.length : 3),
        liked: liked,
      );

  @override
  Future<CommunityHiddenAuthor> hideAuthor(CommunityPost post) async {
    expect(post.id, 'message');
    hidden++;
    return entries.first;
  }

  final entries = [
    for (final day in [26, 25, 21])
      CommunityHiddenAuthor(
          reader: 'member',
          key: 'private-key-$day',
          hiddenAt: DateTime(2026, 12, day, day - 9, 32)),
  ];

  @override
  Future<List<CommunityHiddenAuthor>> hiddenAuthors() async => entries.toList();

  @override
  Future<void> restoreAuthors(List<CommunityHiddenAuthor> authors) async {
    entries.removeWhere(authors.contains);
  }

  @override
  Future<CommunityPost> publishMedia(
    String value, {
    required CommunityMedia media,
    required Uint8List bytes,
    Uint8List? compressedVoice,
    required String language,
    required String requestId,
  }) async {
    attempts.add(requestId);
    if (media == CommunityMedia.voice) {
      expect(SupportAudio.fromWav(bytes).durationMs, 1000);
      expect(compressedVoice!.length, lessThan(bytes.length));
      expect(gzip.decode(compressedVoice), orderedEquals(bytes));
      if (voiceUpload != null) expect(compressedVoice, same(voiceUpload));
      voiceUpload = compressedVoice;
    } else {
      photoUpload = bytes;
      expect(bytes.take(2), [255, 216]);
    }
    if (fail) throw const CommunityStoryException('unavailable');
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
      CommunityPage(items: replies.toList());

  @override
  Future<CommunityCommentResult> comment(String id, String value,
      {required String requestId}) async {
    final reply = CommunityComment(
        id: requestId,
        text: value,
        createdAt: now(),
        publicUsername: replies.isEmpty ? commenter : null);
    replies.insert(0, reply);
    return CommunityCommentResult(
        post: post(null, 'Bon chans pou tout moun !', id: id), comment: reply);
  }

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
        ? SupportAudio.fromPcm(Uint8List.fromList(List.generate(
            16000, (i) => i.isOdd ? (i ~/ 250 * 21) % 128 : 0))).bytes
        : photoUpload ?? image;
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
  late Uint8List portrait;
  setUpAll(() async {
    image = Uint8List.sublistView(
        await rootBundle.load('assets/images/bg_bingo_-_Moyenne.jpeg'));
    portrait = Uint8List.sublistView(
        await rootBundle.load('assets/images/choloto_onboarding_hero.png'));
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
    final like = find.byKey(const ValueKey('community-like'));
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(find.text('Like'), findsNothing);
    expect(find.text('Read'), findsNothing);
    await tester.tap(like);
    await tester.pump();
    await tester.pump();
    expect(service.liked, isTrue);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.tap(like);
    await tester.pump();
    await tester.pump();
    expect(service.liked, isFalse);
    expect(find.text('2'), findsOneWidget);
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
        final selected = size.width == 390 ? portrait : image;
        final service = _Stories(tester.binding.clock.now, selected);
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
                              pickImage: () async => selected);
                        }))))));
        await tester.pumpAndSettle();
        Future<void> tap(Finder button) async {
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Both media types are prepared in an isolate before preview.
        Future<void> waitForAttachment() async {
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
        await waitForAttachment();
        expect(recorder.stops, 1);
        expect(find.byType(SupportAudioPlayer), findsOneWidget);
        expect(find.text('0:00 / 0:01'), findsOneWidget);
        await capture(tester, 'preview-$label');
        await tap(remove);
        expect(tester.widget<FFButtonWidget>(send).onPressed, isNull);
        await tap(mic);
        recorder.finishAtLimit!();
        await waitForAttachment();
        service.fail = true;
        await tap(send);
        expect(sent, isNull);
        expect(find.byType(SupportAudioPlayer), findsOneWidget);
        expect(service.voiceUpload, isNotNull);
        service.fail = false;
        await tap(send);
        expect(sent!.media, CommunityMedia.voice);
        expect(sent!.text, isEmpty);
        expect(service.attempts[0], service.attempts[1]);
        expect(recorder.disposals, 1);

        await tap(open);
        await tester.tap(find.byIcon(Icons.add_photo_alternate_outlined));
        await waitForAttachment();
        final preview = tester.widget<Image>(find.descendant(
            of: find.byType(CommunityStoryMedia),
            matching: find.byType(Image)));
        final prepared = (preview.image as MemoryImage).bytes;
        expect(prepared.length, lessThan(selected.length));
        expect(prepared.length, lessThanOrEqualTo(240000));
        expect(service.photoUpload, isNull);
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
        expect(service.photoUpload, same(prepared));
        expect(sent!.text, caption);
        tester.view.resetViewInsets();

        service.fail = true;
        await tester.pumpWidget(app(CommunityStoryViewer(
            service: service,
            shareUri: (id) => Uri(path: id),
            onClose: () {})));
        await tester.pumpAndSettle();
        expect(service.reads, ['image']);
        expect(find.byType(StoryBackdrop), findsNothing);
        service.fail = false;
        await tap(find.byIcon(Icons.refresh_rounded));
        final foreground = find.descendant(
            of: find.byType(CommunityStoryMedia), matching: find.byType(Image));
        final photo = tester.widget<Image>(foreground);
        await tester.runAsync(
            () => precacheImage(photo.image, tester.element(foreground)));
        await tester.pumpAndSettle();
        expect(find.text('Bon chans pou tout moun !'), findsOneWidget);
        expect(photo.fit, BoxFit.contain);
        final backdrop = find.byType(StoryBackdrop);
        final background = tester.widget<Image>(
            find.descendant(of: backdrop, matching: find.byType(Image)));
        expect(background.image, same(photo.image));
        expect(background.fit, BoxFit.cover);
        expect(background.excludeFromSemantics, isTrue);
        expect(
            tester.getSize(backdrop),
            tester
                .getSize(find.byKey(const ValueKey('community-story-viewer'))));
        await capture(tester, 'image-reader-$label');
        await tester.tapAt(tester.getCenter(
            find.byKey(const ValueKey('community-story-next-area'))));
        await tester.pumpAndSettle();
        expect(service.reads, ['image', 'image']);
        expect(backdrop, findsNothing);
        final player =
            tester.widget<SupportAudioPlayer>(find.byType(SupportAudioPlayer));
        expect((await player.load()).durationMs, 1000);
        await tester.pumpAndSettle();
        final wave = tester.widget<CustomPaint>(
            find.descendant(of: backdrop, matching: find.byType(CustomPaint)));
        expect(wave.painter, isA<VoiceWave>());
        expect(service.reads.last, 'voice');
        await capture(tester, 'voice-reader-$label');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        final content = find.byType(CommunityStoryContent);
        expect(find.text('Bon chans pou tout moun !'), findsOneWidget);
        void expectPlainText() {
          expect(
              tester
                  .widget<StoryViewerShell>(find.byType(StoryViewerShell))
                  .background,
              isNull);
          for (final type in [Image, DecoratedBox, ShaderMask]) {
            expect(find.descendant(of: content, matching: find.byType(type)),
                findsNothing);
          }
        }

        expectPlainText();
        await capture(tester, 'text-reader-$label');
        expect(find.text('Marie Jean'), findsNothing);
        service.writer.changes.add('Marie Jean');
        await tester.pumpAndSettle();
        expect(find.text('Marie Jean'), findsOneWidget);
        await capture(tester, 'username-reader-$label');
        final (hideLabel, cancelLabel, confirmLabel) = switch (locale) {
          'fr' => (
              'Ne plus voir les publications de cette personne',
              'Annuler',
              'Masquer'
            ),
          'cr' => ('Pa montre m piblikasyon moun sa a ankò', 'Anile', 'Kache'),
          _ => ('Hide posts from this person', 'Cancel', 'Hide'),
        };
        final menu = find.byIcon(Icons.more_vert_rounded);
        await tap(menu);
        expect(find.text(hideLabel), findsOneWidget);
        await capture(tester, 'menu-$label');
        await tap(find.text(hideLabel));
        await capture(tester, 'confirm-hide-$label');
        await tap(find.text(cancelLabel));
        expect(service.hidden, 0);
        expect(find.text('Bon chans pou tout moun !'), findsOneWidget);
        await tester.tapAt(tester.getCenter(content) + const Offset(55, 0));
        await tester.pumpAndSettle();
        expect(find.textContaining('Bon dimanche !'), findsOneWidget);
        expect(find.text('Marie Jean'), findsNothing);
        expectPlainText();
        expect(find.text('99+'), findsOneWidget);
        expect(find.textContaining('1024 '), findsOneWidget);
        expect(
            tester.getRect(find.text('99+')).overlaps(
                tester.getRect(find.byIcon(Icons.favorite_border_rounded))),
            isFalse);
        await capture(tester, 'long-reader-$label');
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
        final bar = find.byKey(const ValueKey('community-story-comment-open'));
        final like = find.byKey(const ValueKey('community-like'));
        final reply = find.byKey(const ValueKey('community-comment-input'));
        final submit = find.byKey(const ValueKey('community-comment-send'));
        final (empty, one, many) = switch (locale) {
          'fr' => ('Commenter', '1 commentaire', '2 commentaires'),
          'cr' => ('Kòmante', '1 kòmantè', '2 kòmantè'),
          _ => ('Comment', '1 comment', '2 comments')
        };
        expect(find.text(empty), findsOneWidget);
        expect(tester.getCenter(bar).dy, tester.getCenter(like).dy);
        expect(tester.getRect(bar).overlaps(tester.getRect(like)), isFalse);
        expect(tester.getSize(like).shortestSide, greaterThanOrEqualTo(48));
        await tap(bar);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(tester.getSize(reply).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(submit).shortestSide, greaterThanOrEqualTo(48));
        await tester.enterText(reply, 'Mèsi anpil !');
        await tester.pump();
        await tap(submit);
        expect(service.replies.single.text, 'Mèsi anpil !');
        await tap(find.byIcon(Icons.close_rounded));
        expect(find.text(one), findsOneWidget);
        await tap(bar);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(find.text('Mèsi anpil !'), findsOneWidget);
        expect(tester.getTopLeft(reply).dy,
            greaterThan(tester.getBottomLeft(find.text('Mèsi anpil !')).dy));
        await tester.enterText(reply, 'Bon chans !');
        if (size.width == 320) {
          tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        }
        await tester.pumpAndSettle();
        if (size.width == 320) {
          expect(tester.getBottomLeft(reply).dy,
              lessThanOrEqualTo(size.height - 260));
          expect(
              tester.getSize(
                  find.byKey(const ValueKey('community-story-viewer'))),
              size);
        }
        await capture(tester, 'reply-$label');
        await tap(submit);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tap(find.byIcon(Icons.close_rounded));
        expect(find.text(many), findsOneWidget);
        await capture(tester, 'with-comments-$label');
        await tap(bar);
        expect(find.text('Bon chans !'), findsOneWidget);
        expect(find.text('Mèsi anpil !'), findsOneWidget);
        await capture(tester, 'discussion-$label');
        service.commenter.changes.add('Paul Louis');
        await tester.pumpAndSettle();
        expect(find.text('Paul Louis'), findsOneWidget);
        await capture(tester, 'username-discussion-$label');
        service.commenter.changes.add(null);
        await tester.pumpAndSettle();
        expect(find.text('Paul Louis'), findsNothing);
        expect(find.text('Mèsi anpil !'), findsOneWidget);
        await tap(find.byIcon(Icons.close_rounded));
        await tap(menu);
        await tap(find.text(hideLabel));
        await tap(find.text(confirmLabel));
        expect(service.hidden, 1);
        await capture(tester, 'undo-hide-$label');
        expect(find.textContaining('Bon dimanche !'), findsOneWidget);
        expect(find.text('Bon chans pou tout moun !'), findsNothing);
        expect(
            tester
                .widget<StoryViewerShell>(find.byType(StoryViewerShell))
                .storyCount,
            2);
        await tester.flingFrom(
            tester.getCenter(content), const Offset(145, 0), 900);
        await tester.pumpAndSettle();
        expect(find.byType(SupportAudioPlayer), findsOneWidget);
        final (manage, show, all) = switch (locale) {
          'fr' => ('Personnes masquées', 'Réafficher', 'Tout réafficher'),
          'cr' => ('Moun ou kache', 'Montre ankò', 'Montre tout ankò'),
          _ => ('Hidden people', 'Unhide', 'Unhide all'),
        };
        await tap(menu);
        await tap(find.text(manage));
        expect(find.textContaining('private-key'), findsNothing);
        expect(find.byType(TextField), findsNothing);
        expect(find.text(show), findsNWidgets(3));
        await capture(tester, 'hidden-$label');
        final second = service.entries[1];
        await tap(find.text(show).at(1));
        expect(service.entries, hasLength(2));
        expect(service.entries, isNot(contains(second)));
        await tap(find.text(all));
        expect(service.entries, hasLength(2));
        await tap(find.descendant(
            of: find.byType(AlertDialog), matching: find.text(cancelLabel)));
        expect(service.entries, hasLength(2));
        await tap(find.text(all));
        await tap(find.descendant(
            of: find.byType(AlertDialog), matching: find.text(all)));
        expect(service.entries, isEmpty);
        expect(find.text(show), findsNothing);
        await tap(find.byType(CloseButton));
        expect(
            tester
                .widget<StoryViewerShell>(find.byType(StoryViewerShell))
                .storyCount,
            4);
        await tester.pump(const Duration(minutes: 1));
        await tester.pumpAndSettle();
        expect(find.byType(CommunityStoryMedia), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
