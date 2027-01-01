import 'package:choloto/auth/base_auth_user_provider.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:choloto/community/community_story_viewer.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/flutter_flow/nav/nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _User extends Fake implements BaseAuthUser {
  _User(this.uid);
  @override
  final String? uid;
  @override
  bool get loggedIn => uid != null;
  @override
  bool get isAnonymous => false;
}

class _Stories extends Fake implements CommunityStoryService {
  final createdAt = DateTime.now();
  String? text = 'Bon dimanche !';
  DateTime? suspendedUntil;
  bool automaticSuspension = false;
  CommunityHiddenAuthor? hidden;

  @override
  Future<CommunityPost?> get(String id) async => text == null || hidden != null
      ? null
      : CommunityPost(
          id: id,
          text: text!,
          createdAt: createdAt,
          expiresAt: createdAt.add(const Duration(hours: 24)),
          likeCount: 12,
          commentCount: 5,
          liked: false,
          isMine: AppStateNotifier.instance.user?.uid == 'owner',
          author: (reader: 'reader', key: 'private'),
        );

  @override
  Future<CommunityHiddenAuthor> hideAuthor(CommunityPost post) async =>
      hidden = const CommunityHiddenAuthor(reader: 'reader', key: 'private');
  @override
  Future<List<CommunityHiddenAuthor>> hiddenAuthors() async =>
      [if (hidden != null) hidden!];
  @override
  Future<void> restoreAuthors(List<CommunityHiddenAuthor> authors) async {
    expect(authors.single, same(hidden));
    hidden = null;
  }

  @override
  Future<CommunityPost> edit(CommunityPost original, String edited) async {
    if (suspendedUntil != null) {
      throw CommunityStoryException('permission-denied',
          suspendedUntil: suspendedUntil,
          automaticSuspension: automaticSuspension);
    }
    expect(original.text, text);
    text = edited;
    return (await get(original.id))!;
  }

  @override
  Future<void> deletePost(String id) async => text = null;
}

class _PagedStories extends _Stories {
  final cursors = <String?>[];

  @override
  Future<CommunityPage<CommunityPost>> list({String? cursor}) async {
    cursors.add(cursor);
    if (cursor != null) return const CommunityPage(items: []);
    return CommunityPage(
      items: [for (var i = 0; i < 12; i++) (await get('story-$i'))!],
      nextCursor: 'page-two',
    );
  }
}

void main() {
  testWidgets('advance once at the end if the next page is no longer visible',
      (tester) async {
    final stories = _PagedStories();
    var closed = 0;
    await tester.pumpWidget(MaterialApp(
      theme: DarkModeTheme().materialTheme,
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: CommunityStoryViewer(
        service: stories,
        shareUri: Uri.parse,
        onClose: () => closed++,
      ),
    ));
    await tester.pump();
    final next = find.byKey(const ValueKey('community-story-next-area'));
    for (var i = 0; i < 11; i++) {
      await tester.tapAt(tester.getCenter(next));
      await tester.pump();
    }
    expect(stories.cursors, [null]);
    expect(closed, 0);
    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    expect(stories.cursors, [null, 'page-two']);
    expect(closed, 1);
  });

  testWidgets('undo and manage a hidden story even when no story is left',
      (tester) async {
    final stories = _Stories();
    final session = AppStateNotifier.instance;
    final previous = session.user;
    session.update(_User(null));
    addTearDown(() => session.user = previous);
    await tester.pumpWidget(MaterialApp(
      theme: DarkModeTheme().materialTheme,
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: CommunityStoryViewer(
        initialStoryId: 'only',
        service: stories,
        shareUri: Uri.parse,
        onClose: () {},
      ),
    ));
    await tester.pumpAndSettle();
    Future<void> tap(Finder item) async {
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    final menu = find.byIcon(Icons.more_vert_rounded);
    Future<void> hide() async {
      await tap(menu);
      await tap(find.text('Hide posts from this person'));
      await tap(find.text('Hide'));
      expect(find.text(stories.text!), findsNothing);
      expect(find.text('Undo'), findsOneWidget);
    }

    await hide();
    await tap(find.text('Undo'));
    expect(find.text(stories.text!), findsOneWidget);
    await hide();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tap(menu);
    await tap(find.text('Hidden people'));
    expect(find.text('Unknown date'), findsOneWidget);
    expect(find.text('private'), findsNothing);
    expect(find.text('Unhide all'), findsNothing);
    await tap(find.text('Unhide'));
    expect(find.text('No one hidden'), findsOneWidget);
    await tap(find.byType(CloseButton));
    expect(find.text(stories.text!), findsOneWidget);
  });

  for (final (language, manage, edit, remove, cancel) in [
    (
      'fr',
      'Gérer mon statut',
      'Modifier le statut',
      'Supprimer le statut',
      'Annuler'
    ),
    ('en', 'Manage my status', 'Edit status', 'Delete status', 'Cancel'),
    ('cr', 'Jere estati mwen', 'Modifye estati a', 'Efase estati a', 'Anile'),
  ]) {
    for (final small in [true, false]) {
      testWidgets(
          'owner edits and removes a status in $language (mobile: $small)',
          (tester) async {
        final session = AppStateNotifier.instance;
        final previous = session.user;
        final owner = _User('owner');
        session.update(owner);
        addTearDown(() => session.user = previous);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize =
            small ? const Size(320, 568) : const Size(1280, 800);
        tester.platformDispatcher.platformBrightnessTestValue =
            small ? Brightness.light : Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final stories = _Stories();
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
          home: CommunityStoryViewer(
              initialStoryId: 'story',
              service: stories,
              shareUri: (id) => Uri(path: id),
              onClose: () {}),
        ));
        await tester.pumpAndSettle();
        Future<void> select(String label) async {
          await tester.tap(find.byTooltip(manage));
          await tester.pumpAndSettle();
          expect(
              find.byWidgetPredicate(
                  (w) => w is PopupMenuItem<String> && w.value == 'hide'),
              findsNothing);
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
        }

        await select(edit);
        final input = find.byKey(const ValueKey('community-post-input'));
        expect(tester.widget<TextField>(input).controller!.text, stories.text);
        await tester.enterText(input, 'Bon dimanche à tous !');
        await tester.pump();
        for (final automatic in [true, false]) {
          stories.automaticSuspension = automatic;
          stories.suspendedUntil = DateTime(2027, 1, 3, 11, 25);
          await tester.tap(find.byKey(const ValueKey('community-publish')));
          await tester.pumpAndSettle();
          final reason = switch (language) {
            'fr' => automatic ? '3 signalements' : 'La modération',
            'cr' => automatic ? '3 moun' : 'Ekip moderasyon',
            _ => automatic ? '3 reports' : 'A moderator',
          };
          final label = tester.widget<Text>(find.textContaining(reason)).data!;
          expect(label, contains('11:25'));
          expect(
              label,
              contains(switch (language) {
                'fr' => 'commenter dans l’app',
                'cr' => 'kòmantè nan aplikasyon an',
                _ => 'comment anywhere in the app',
              }));
          expect(tester.takeException(), isNull);
          expect(stories.text, 'Bon dimanche !');
          stories.suspendedUntil = null;
        }
        await tester.tap(find.byKey(const ValueKey('community-publish')));
        await tester.pumpAndSettle();
        expect(find.text('Bon dimanche à tous !'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        await select(remove);
        await tester.tap(find.text(cancel));
        await tester.pumpAndSettle();
        expect(stories.text, isNotNull);
        for (final other in [_User(null), _User('other')]) {
          session.update(other);
          await tester.pumpAndSettle();
          expect(find.byTooltip(manage), findsNothing);
          expect(find.text(stories.text!), findsOneWidget);
        }
        session.update(owner);
        await tester.pumpAndSettle();
        await select(remove);
        await tester.tap(find.text(remove));
        await tester.pumpAndSettle();
        expect(stories.text, isNull);
        expect(find.text('Bon dimanche à tous !'), findsNothing);
        expect(find.byTooltip(manage), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
