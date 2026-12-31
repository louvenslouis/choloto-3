import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:choloto/community/community_story_composer.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/community_visibility.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/flutter_flow_widgets.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Member extends Fake implements BaseAuthUser {
  @override
  bool get loggedIn => true;
  @override
  bool get isAnonymous => false;
}

class _RetryPublication extends Fake implements CommunityStoryService {
  final attempts = <String>[];

  @override
  Future<CommunityPost> publish(String text,
      {required String requestId}) async {
    attempts.add(requestId);
    if (attempts.length == 1) {
      throw const CommunityStoryException('unavailable');
    }
    final now = DateTime.now();
    return CommunityPost(
      id: 'published',
      text: text,
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
      likeCount: 0,
      commentCount: 0,
      liked: false,
    );
  }
}

void main() {
  testWidgets('turning Community off dismisses the composer without publishing',
      (tester) async {
    final previous = AppStateNotifier.instance.user;
    AppStateNotifier.instance.user = _Member();
    addTearDown(() => AppStateNotifier.instance.user = previous);
    final service = _RetryPublication();
    final visibility = ValueNotifier(CommunityVisibility.enabled);
    addTearDown(visibility.dispose);
    await tester.pumpWidget(ValueListenableBuilder(
      valueListenable: visibility,
      builder: (_, value, child) => Provider.value(value: value, child: child),
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () =>
                        showCommunityStoryComposer(context, service: service),
                    child: const Text('Open'),
                  ),
                )),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('community-post-input'));
    await tester.enterText(input, 'Draft');
    visibility.value = CommunityVisibility.disabled;
    await tester.pumpAndSettle();
    expect(input, findsNothing);
    expect(find.text('Open').hitTestable(), findsOneWidget);
    expect(service.attempts, isEmpty);
  });

  testWidgets('the open editor discards the status at its original expiry',
      (tester) async {
    final previous = AppStateNotifier.instance.user;
    AppStateNotifier.instance.user = _Member();
    addTearDown(() => AppStateNotifier.instance.user = previous);
    final clock = tester.binding.clock;
    final expiresAt = clock.now().add(const Duration(seconds: 5));
    final original = CommunityPost(
        id: 'p',
        text: 'Statut éphémère',
        createdAt: expiresAt.subtract(const Duration(hours: 24)),
        expiresAt: expiresAt,
        likeCount: 0,
        commentCount: 0,
        liked: false,
        isMine: true,
        now: clock.now);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: Builder(
          builder: (context) => Scaffold(
                  body: TextButton(
                onPressed: () => showCommunityStoryEditor(context,
                    original: original, service: _RetryPublication()),
                child: const Text('Open'),
              ))),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(original.text), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(original.text), findsNothing);
    expect(find.byKey(const ValueKey('community-post-input')), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  for (final language in ['fr', 'en', 'cr']) {
    for (final size in [const Size(320, 568), const Size(1280, 800)]) {
      testWidgets('posting and retrying at ${size.width} in $language',
          (tester) async {
        final session = AppStateNotifier.instance;
        final previous = session.user;
        session.user = _Member();
        addTearDown(() => session.user = previous);
        final service = _RetryPublication();
        String? published;
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
          localizationsDelegates: const [
            FFLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
            FallbackMaterialLocalizationDelegate(),
            FallbackCupertinoLocalizationDelegate(),
          ],
          theme: DarkModeTheme().materialTheme,
          home: Builder(
              builder: (context) => Scaffold(
                      body: Center(
                    child: IconButton(
                        icon: const Icon(Icons.add_rounded),
                        onPressed: () async {
                          published = await showCommunityStoryComposer(context,
                              service: service);
                        }),
                  ))),
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.add_rounded));
        await tester.pumpAndSettle();
        final input = find.byKey(const ValueKey('community-post-input'));
        final send = find.byKey(const ValueKey('community-publish'));
        expect(tester.widget<FFButtonWidget>(send).onPressed, isNull);
        await tester.enterText(input, '👨‍👩‍👧‍👦' * 75);
        await tester.pump();
        expect(tester.widget<FFButtonWidget>(send).onPressed, isNull);
        await tester.enterText(input, 'Bon chans !');
        await tester.pump();
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(input).controller!.text, 'Bon chans !');
        expect(service.attempts, hasLength(1));
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(
            service.attempts, [service.attempts.first, service.attempts.first]);
        expect(published, 'published');
        expect(input, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
