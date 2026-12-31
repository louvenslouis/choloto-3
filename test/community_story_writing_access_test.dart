import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/community/community_story_comments.dart';
import 'package:choloto/community/community_story_composer.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:choloto/settings/authentification/authentification_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _User extends Fake implements BaseAuthUser {
  _User(this.uid, {this.isAnonymous = false});

  @override
  final String? uid;
  @override
  final bool isAnonymous;
  @override
  bool get loggedIn => uid != null;
}

class _Comments extends Fake implements CommunityStoryService {
  @override
  Future<CommunityCommentResult> comment(String id, String value,
          {required String requestId}) async =>
      throw CommunityStoryException('permission-denied',
          suspendedUntil: DateTime(2027, 1, 3, 11, 25),
          automaticSuspension: true);

  @override
  Future<CommunityPage<CommunityComment>> comments(String id,
          {String? cursor}) async =>
      CommunityPage(items: [
        CommunityComment(
            id: 'c', text: 'Bon chans !', createdAt: DateTime.now())
      ]);
}

void main() {
  for (final locale in ['fr', 'en', 'cr']) {
    for (final anonymous in [false, true]) {
      testWidgets(
          'guest access and session changes in $locale (anonymous token: $anonymous)',
          (tester) async {
        final session = AppStateNotifier.instance;
        final guest =
            _User(anonymous ? 'anonymous' : null, isAnonymous: anonymous);
        final previous = session.user;
        session.update(guest);
        addTearDown(() => session.user = previous);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize =
            anonymous ? const Size(1280, 800) : const Size(320, 568);
        tester.platformDispatcher.platformBrightnessTestValue =
            anonymous ? Brightness.light : Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final service = _Comments();
        final now = DateTime.now();
        final post = CommunityPost(
            id: 'p',
            text: 'Salut',
            createdAt: now,
            expiresAt: now.add(const Duration(hours: 24)),
            likeCount: 0,
            commentCount: 1,
            liked: false);
        final router = GoRouter(routes: [
          GoRoute(
              path: '/',
              builder: (context, _) => Scaffold(
                      body: Row(children: [
                    IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: () => showCommunityStoryComposer(context,
                            service: service)),
                    IconButton(
                        icon: const Icon(Icons.comment),
                        onPressed: () => showCommunityComments(
                            context: context,
                            service: service,
                            post: post,
                            onPostUpdated: (_) {})),
                  ]))),
          GoRoute(
              name: AuthentificationWidget.routeName,
              path: AuthentificationWidget.routePath,
              builder: (_, __) => const Scaffold(key: ValueKey('login'))),
        ]);
        addTearDown(router.dispose);
        await tester.pumpWidget(MaterialApp.router(
          routerConfig: router,
          locale: Locale(locale),
          supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
          localizationsDelegates: const [
            FFLocalizationsDelegate(),
            ...GlobalMaterialLocalizations.delegates,
            FallbackMaterialLocalizationDelegate(),
            FallbackCupertinoLocalizationDelegate()
          ],
          theme: DarkModeTheme().materialTheme,
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.add));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('login')), findsOneWidget);
        expect(
            find.byKey(const ValueKey('community-post-input')), findsNothing);
        router.pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.comment));
        await tester.pumpAndSettle();
        final input = find.byKey(const ValueKey('community-comment-input'));
        final signIn =
            find.text(FFLocalizations(Locale(locale)).getText('ach_sign_in'));
        expect(find.text('Bon chans !'), findsOneWidget);
        expect(input, findsNothing);
        expect(signIn.hitTestable(), findsOneWidget);
        session.update(_User('member'));
        await tester.pumpAndSettle();
        expect(input.hitTestable(), findsOneWidget);
        expect(signIn, findsNothing);
        await tester.enterText(input, 'Mon commentaire');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('community-comment-send')));
        await tester.pumpAndSettle();
        expect(find.textContaining('11:25'), findsOneWidget);
        expect(find.text('Mon commentaire'), findsOneWidget);
        expect(tester.takeException(), isNull);
        session.update(guest);
        await tester.pumpAndSettle();
        expect(input, findsNothing);
        await tester.tap(signIn);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('login')), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
