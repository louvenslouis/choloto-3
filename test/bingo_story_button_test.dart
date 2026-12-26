import 'package:choloto/autres/bingo/bingo/bingo_dialog.dart';
import 'package:choloto/autres/bingo/bingo/bingo_comment_autofocus.dart';
import 'package:choloto/autres/bingo/bingo/bingo_comment_service.dart';
import 'package:choloto/autres/bingo/bingo/bingo_reaction_service.dart';
import 'package:choloto/autres/bingo/bingo/bingo_story_button.dart';
import 'package:choloto/autres/bingo/bingo/bingo_public_comments_sheet.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/flutter_flow_util.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webviewx_plus/webviewx_plus.dart';
import 'support/username_fixture.dart';

Widget _app({
  required Locale locale,
  required ThemeMode themeMode,
  required VoidCallback onTap,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
    localizationsDelegates: const [
      FFLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      FallbackMaterialLocalizationDelegate(),
      FallbackCupertinoLocalizationDelegate(),
    ],
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    themeMode: themeMode,
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: BingoStoryButton(onTap: onTap),
      ),
    ),
  );
}

Widget _localizedTestApp({
  required Locale locale,
  required ThemeMode themeMode,
  required Widget child,
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
    localizationsDelegates: const [
      FFLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      FallbackMaterialLocalizationDelegate(),
      FallbackCupertinoLocalizationDelegate(),
    ],
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    themeMode: themeMode,
    home: Scaffold(body: child),
  );
}

class _BingoReactionStateProbe extends StatelessWidget {
  const _BingoReactionStateProbe({required super.key});

  @override
  Widget build(BuildContext context) {
    final bingo = context.watch<FFAppState>().bingo;
    final reaction = !bingo.hasGagner()
        ? 'none'
        : bingo.gagner
            ? 'positive'
            : 'negative';
    return Text(reaction);
  }
}

void main() {
  test('Bingo comment like updates can stay local between paged reads', () {
    const comment = BingoPublicComment(
      id: 'comment-1',
      userId: 'member',
      text: 'Bravo',
      createdAt: null,
      updatedAt: null,
      adminLiked: false,
      adminReply: '',
      adminReplyAt: null,
      likeCount: 2,
      likedByCurrentUser: false,
    );

    final liked = comment.copyWithLike(
      likeCount: 3,
      likedByCurrentUser: true,
    );
    expect(liked.id, comment.id);
    expect(liked.text, comment.text);
    expect(liked.likeCount, 3);
    expect(liked.likedByCurrentUser, isTrue);
  });

  test('Bingo comment autofocus waits until the input is attached', () {
    final scheduledCallbacks = <VoidCallback>[];
    var inputIsAttached = false;
    var focusRequests = 0;

    scheduleBingoCommentAutofocus(
      shouldFocus: () => true,
      isReady: () => inputIsAttached,
      requestFocus: () => focusRequests += 1,
      scheduleFrame: scheduledCallbacks.add,
    );

    expect(scheduledCallbacks, hasLength(1));
    scheduledCallbacks.removeAt(0)();
    expect(focusRequests, 0);
    expect(scheduledCallbacks, hasLength(1));

    inputIsAttached = true;
    scheduledCallbacks.removeAt(0)();
    expect(focusRequests, 1);
    expect(scheduledCallbacks, isEmpty);
  });

  test('Bingo visibility follows active content without hiding unviewed items',
      () {
    final now = DateTime(2026, 8, 21, 12);
    final activeExpiration = now.add(const Duration(hours: 1));

    expect(
      isBingoStoryAvailable(
        viewed: false,
        bingoDate: now,
        expiration: activeExpiration,
        now: now,
      ),
      isFalse,
    );
    expect(
      isBingoStoryCollectionAvailable(
        activeStoryCount: 3,
      ),
      isTrue,
      reason: 'an unviewed active story must stay discoverable',
    );
    expect(
      isBingoStoryCollectionAvailable(
        activeStoryCount: 0,
      ),
      isFalse,
    );
    expect(
      isBingoStoryAvailable(
        viewed: true,
        bingoDate: now,
        expiration: activeExpiration,
        now: now,
      ),
      isTrue,
    );
    expect(
      isBingoStoryAvailable(
        viewed: true,
        bingoDate: now,
        expiration: now.subtract(const Duration(seconds: 1)),
        now: now,
      ),
      isFalse,
    );
    expect(
      isBingoStoryAvailable(
        viewed: true,
        bingoDate: null,
        expiration: activeExpiration,
        now: now,
      ),
      isFalse,
    );
  });

  test('Bingo story copy is available in every supported language', () {
    for (final language in FFLocalizations.languages()) {
      final localizations = FFLocalizations(Locale(language));
      expect(localizations.getText('bingo_story_label').trim(), isNotEmpty);
      expect(localizations.getText('bingo_story_open').trim(), isNotEmpty);
      expect(
        localizations.getText('bingo_story_previous').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_next').trim(),
        isNotEmpty,
      );
      expect(localizations.getText('bingo_story_like').trim(), isNotEmpty);
      expect(localizations.getText('bingo_story_dislike').trim(), isNotEmpty);
      expect(
        localizations.getText('bingo_story_reaction_error').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_comment_hint').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_comment_send').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_comment_success').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_comment_error').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_comment_liked').trim(),
        isNotEmpty,
      );
      expect(
        localizations.getText('bingo_story_comment_reply_label').trim(),
        isNotEmpty,
      );
      for (final key in const [
        'story_close',
        'story_retry',
        'home_stories_title',
        'bingo_story_comments',
        'bingo_comments_view_all',
        'bingo_story_admin_replied',
        'bingo_comments_title',
        'bingo_comments_load_error',
        'bingo_comments_empty',
        'bingo_comment_sign_in_required',
        'bingo_comment_you',
        'bingo_comment_member',
        'bingo_comment_like',
        'bingo_comment_liked',
        'bingo_comment_options',
        'bingo_comment_sending',
        'bingo_comment_send_failed',
        'bingo_story_comment_delete',
        'bingo_story_comment_delete_title',
        'bingo_story_comment_delete_message',
        'bingo_story_comment_delete_cancel',
        'bingo_story_comment_delete_success',
        'bingo_story_comment_delete_error',
      ]) {
        expect(localizations.getText(key).trim(), isNotEmpty);
      }
    }
  });

  test('Bingo comment status maps the CHOLOTO like and reply', () {
    final repliedAt = DateTime(2026, 8, 24, 10, 30);
    final status = parseBingoCommentStatus({
      'adminLiked': true,
      'adminLikedAt': repliedAt,
      'adminReply': '  Merci pour votre message !  ',
      'adminReplyAt': repliedAt,
    });

    expect(status.adminLiked, isTrue);
    expect(status.adminLikedAt, repliedAt);
    expect(status.adminReply, 'Merci pour votre message !');
    expect(status.adminReplyAt, repliedAt);
    expect(status.hasAdminReply, isTrue);
    expect(status.hasAdminInteraction, isTrue);
  });

  test('multiple Bingo comments receive distinct document identifiers', () {
    final firstId = createBingoCommentDocumentId();
    final secondId = createBingoCommentDocumentId();
    final commentIdPattern = RegExp(
      r'^comment_[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    expect(firstId, matches(commentIdPattern));
    expect(secondId, matches(commentIdPattern));
    expect(secondId, isNot(firstId));
  });

  test('the latest activity is selected across a user’s Bingo comments', () {
    final status = latestBingoCommentStatus([
      {
        'updatedAt': DateTime(2026, 8, 24, 12),
        'adminReply': 'Réponse la plus récente',
        'adminReplyAt': DateTime(2026, 8, 24, 12, 10),
      },
      {
        'updatedAt': DateTime(2026, 8, 24, 12, 5),
      },
    ]);

    expect(status, isNotNull);
    expect(status!.adminReply, 'Réponse la plus récente');
  });

  test('public Bingo comments expose content without an author profile', () {
    final comment = parseBingoPublicComment(
      id: 'private-user-id',
      data: {
        'user': 'private-user-id',
        'text': '  Bravo CHOLOTO !  ',
        'adminReply': 'Merci !',
      },
      likeCount: 4,
      likedByCurrentUser: true,
    );

    expect(comment, isNotNull);
    expect(comment!.id, 'private-user-id');
    expect(comment.userId, 'private-user-id');
    expect(comment.publicUsername, isNotNull);
    expect(
        comment
            .copyWithLike(likeCount: 5, likedByCurrentUser: true)
            .publicUsername,
        same(comment.publicUsername));
    expect(comment.isOwnedBy('private-user-id'), isTrue);
    expect(comment.isOwnedBy('another-user-id'), isFalse);
    expect(comment.text, 'Bravo CHOLOTO !');
    expect(comment.adminReply, 'Merci !');
    expect(comment.likeCount, 4);
    expect(comment.likedByCurrentUser, isTrue);
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    for (final variant in const [
      ('mobile dark', Size(360, 800), ThemeMode.dark),
      ('Web light', Size(1024, 768), ThemeMode.light),
    ]) {
      testWidgets(
        'an owned Bingo comment exposes delete in ${locale.languageCode} on ${variant.$1}',
        (tester) async {
          tester.view.physicalSize = variant.$2;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var deletePressed = false;
          final comment = parseBingoPublicComment(
            id: 'comment-owned',
            data: {
              'user': 'viewer-user',
              'text': 'Mon commentaire CHOLOTO',
            },
          )!;

          await tester.pumpWidget(
            _localizedTestApp(
              locale: locale,
              themeMode: variant.$3,
              child: Center(
                child: SizedBox(
                  width: 340.0,
                  child: BingoPublicCommentCard(
                    comment: comment,
                    likePending: false,
                    canDelete: comment.isOwnedBy('viewer-user'),
                    deletePending: false,
                    onLike: () {},
                    onDelete: () async {
                      deletePressed = true;
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final deleteFinder = find.byKey(
            const ValueKey('bingo-comment-delete-comment-owned'),
          );
          expect(deleteFinder, findsOneWidget);
          expect(tester.getSize(deleteFinder), const Size.square(48.0));
          await tester.tap(deleteFinder);
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(
              FFLocalizations(locale).getText('bingo_story_comment_delete'),
            ),
          );
          await tester.pumpAndSettle();
          expect(deletePressed, isTrue);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Bingo bubble keeps its size and exposes the story count',
      (tester) async {
    await tester.pumpWidget(
      _localizedTestApp(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: Align(
          alignment: Alignment.topLeft,
          child: BingoStoryButton(
            viewed: true,
            storyCount: 3,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      tester.getSize(find.byKey(const ValueKey('bingo-story-circle'))),
      const Size.square(72.0),
    );
    final coverGradient = DarkModeTheme().designToken.home.vipAmethyst;
    for (final letter in 'bingo'.split('')) {
      final ball =
          find.image(AssetImage('assets/images/bingo/story_ball_$letter.webp'));
      final position = tester.getCenter(ball);
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getCenter(ball), position);
    }
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('bingo-story-circle')),
        matching: find.byWidgetPredicate((widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient == coverGradient),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('bingo-story-count')), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byKey(const ValueKey('bingo-story-label')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a foreign Bingo comment does not expose delete', (tester) async {
    final comment = parseBingoPublicComment(
      id: 'comment-foreign',
      data: {'user': 'comment-owner', 'text': 'Commentaire public'},
    )!;

    await tester.pumpWidget(
      _localizedTestApp(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: BingoPublicCommentCard(
          comment: comment,
          likePending: false,
          canDelete: comment.isOwnedBy('viewer-user'),
          deletePending: false,
          onLike: () {},
          onDelete: () async {},
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('bingo-comment-delete-comment-foreign')),
      findsNothing,
    );
    expect(
      find.text(
        FFLocalizations(const Locale('fr')).getText('bingo_comment_member'),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('bingo-comment-avatar-comment-foreign')),
      findsOneWidget,
    );
  });

  testWidgets('Bingo comment deletion requires confirmation', (tester) async {
    bool? confirmed;

    await tester.pumpWidget(
      _localizedTestApp(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              confirmed = await showBingoCommentDeleteConfirmation(context);
            },
            child: const Text('Ouvrir la confirmation'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir la confirmation'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('bingo-comment-delete-dialog')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-delete-cancel')),
    );
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);

    await tester.tap(find.text('Ouvrir la confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-delete-confirm')),
    );
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });

  test('Bingo comments are trimmed and constrained before upload', () {
    expect(normalizeBingoComment('  Bravo CHOLOTO !  '), 'Bravo CHOLOTO !');
    expect(
      () => normalizeBingoComment('   '),
      throwsA(isA<BingoCommentValidationException>()),
    );
    expect(
      () => normalizeBingoComment(
        List.filled(bingoCommentMaxLength + 1, 'x').join(),
      ),
      throwsA(isA<BingoCommentValidationException>()),
    );
  });

  test('Bingo reaction counter changes preserve the existing fields', () {
    expect(
      bingoReactionCounterDeltas(
        previous: null,
        next: BingoReaction.positive,
      ),
      {'bingoGain': 1},
    );
    expect(
      bingoReactionCounterDeltas(
        previous: BingoReaction.positive,
        next: BingoReaction.negative,
      ),
      {'bingoGain': -1, 'bingoRater': 1},
    );
    expect(
      bingoReactionCounterDeltas(
        previous: BingoReaction.negative,
        next: null,
      ),
      {'bingoRater': -1},
    );
  });

  testWidgets('Bingo reaction state refreshes every listening surface',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FFAppState.reset();
    final appState = FFAppState();
    await appState.initializePersistedState();
    addTearDown(FFAppState.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: const MaterialApp(
          home: Row(
            children: [
              _BingoReactionStateProbe(key: ValueKey('story-reaction-state')),
              _BingoReactionStateProbe(key: ValueKey('vip-reaction-state')),
            ],
          ),
        ),
      ),
    );

    expect(find.text('none'), findsNWidgets(2));

    appState.updateBingoStruct((bingo) => bingo.gagner = true);
    await tester.pump();

    expect(find.text('positive'), findsNWidgets(2));

    appState.updateBingoStruct((bingo) => bingo.gagner = false);
    await tester.pump();

    expect(find.text('negative'), findsNWidgets(2));

    appState.updateBingoStruct((bingo) => bingo.gagner = null);
    await tester.pump();

    expect(find.text('none'), findsNWidgets(2));
  });

  test('relative publication time is localized in Haitian Creole', () {
    final now = DateTime.now();
    final label = dateTimeFormat(
      'relative',
      now.subtract(const Duration(hours: 2)),
      locale: 'cr',
    );

    expect(label, startsWith('sa gen'));
    expect(label, contains('èdtan'));
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    for (final themeMode in const [ThemeMode.dark, ThemeMode.light]) {
      testWidgets(
        'Bingo story renders ${locale.languageCode} on mobile in ${themeMode.name} mode',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _app(locale: locale, themeMode: themeMode, onTap: () {}),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('bingo-story-button')),
            findsOneWidget,
          );
          expect(
            find.text(
              FFLocalizations(locale).getText('bingo_story_label'),
            ),
            findsNothing,
          );
          final circleRect = tester.getRect(
            find.byKey(const ValueKey('bingo-story-circle')),
          );
          expect(
              find.byKey(const ValueKey('bingo-story-caption')), findsNothing);
          expect(circleRect.size, const Size.square(72));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  group('Bingo story comment previews', () {
    final messages = [
      for (final (index, text)
          in ['Mwen pran l tou!', 'Bravo!', 'Men nimewo pa m!'].indexed)
        parseBingoPublicComment(id: 'preview-$index', data: {'text': text})!,
    ];
    final open =
        find.byKey(const ValueKey('bingo-story-comments-preview-open'));
    final front =
        find.byKey(const ValueKey('bingo-story-comment-preview-text'));

    Future<void> show(
      WidgetTester tester, {
      required int count,
      required VoidCallback onOpen,
      List<BingoPublicComment> previews = const [],
      Animation<double> progress = const AlwaysStoppedAnimation(.1),
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_localizedTestApp(
        locale: const Locale('fr'),
        themeMode: ThemeMode.dark,
        child: BingoStatusFrame(
          commentCount: count,
          commentPreviews: previews,
          progressAnimation: progress,
          onViewComments: onOpen,
          child: const SizedBox.shrink(),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'old previews follow opt-in, renames and withdrawal without reload',
        (tester) async {
      final author = TestUsername();
      addTearDown(author.changes.close);
      final comment = BingoPublicComment(
        id: 'old',
        userId: 'private-id',
        publicUsername: author,
        text: 'Bravo',
        createdAt: DateTime(2025),
        updatedAt: null,
        adminLiked: false,
        adminReply: '',
        adminReplyAt: null,
        likeCount: 2,
        likedByCurrentUser: false,
      );
      await show(tester, count: 1, onOpen: () {}, previews: [comment]);
      String preview() => tester.widget<Text>(front).textSpan!.toPlainText();
      expect(preview(), 'Bravo');
      for (final name in ['Marie Jean', 'Marie J', null, 'Marie']) {
        author.changes.add(name);
        await tester.pumpAndSettle();
        expect(preview(), name == null ? 'Bravo' : '$name  Bravo');
      }
      author.changes.addError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(preview(), 'Bravo');
    });

    testWidgets('no previews only show the discussion link for a known total',
        (tester) async {
      var opened = false;
      await show(tester, count: 0, onOpen: () => opened = true);
      expect(open, findsNothing);
      expect(front, findsNothing);
      await show(tester, count: 7, onOpen: () => opened = true);
      expect(front, findsNothing);
      final strings = FFLocalizations(const Locale('fr'));
      expect(find.text('${strings.getText('bingo_comments_view_all')} · 7'),
          findsOneWidget);
      await tester.tap(open);
      expect(opened, isTrue);
    });

    for (final count in [1, 2, 3]) {
      testWidgets('shows $count previews with a shared discussion target',
          (tester) async {
        final previews = messages.take(count).toList();
        var opens = 0;
        await show(tester,
            count: count, previews: previews, onOpen: () => opens++);
        expect(find.byType(BingoCommentAvatar), findsNWidgets(count));
        final text = tester.widget<Text>(front);
        expect(text.textSpan?.toPlainText(), messages.first.text);
        expect(text.maxLines, 2);
        final centers = previews
            .map((comment) => tester.getCenter(find.text(comment.text)))
            .toList();
        for (var i = 1; i < centers.length; i++) {
          expect(centers[i].dy, lessThan(centers[i - 1].dy));
        }
        for (final center in centers) {
          await tester.tapAt(center);
          await tester.pump();
        }
        expect(opens, count);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'foreground follows playback, pauses and respects reduced motion',
        (tester) async {
      final progress = AnimationController(vsync: tester, value: .1);
      addTearDown(progress.dispose);
      await show(tester,
          count: 12,
          previews: [
            ...messages,
            parseBingoPublicComment(
                id: 'older', data: {'text': 'Plus ancien'})!,
          ],
          progress: progress,
          onOpen: () {});
      expect(find.byType(BingoCommentAvatar), findsNWidgets(3));
      expect(find.text('Plus ancien'), findsNothing);
      final bounds = tester.getRect(open);
      String? current() => tester.widget<Text>(front).textSpan?.toPlainText();
      expect(current(), messages.first.text);
      progress.value = .184;
      await tester.pump();
      final moving = tester.getRect(find.text(messages[1].text));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(find.text(messages[1].text)), moving);
      expect(tester.getRect(open), bounds);
      progress.value = .28;
      await tester.pumpAndSettle();
      expect(current(), messages[1].text);
      await tester.pump(const Duration(seconds: 4));
      expect(current(), messages[1].text);
      progress.value = .49;
      await tester.pumpAndSettle();
      expect(current(), messages[2].text);
      expect(tester.getRect(open), bounds);
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester
          .binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpAndSettle();
      expect(current(), messages.first.text);
      progress.value = .28;
      await tester.pumpAndSettle();
      expect(current(), messages.first.text);
      expect(tester.takeException(), isNull);
    });
  });

  for (final locale in const [Locale('fr'), Locale('en'), Locale('cr')]) {
    for (final themeMode in const [ThemeMode.dark, ThemeMode.light]) {
      for (final viewport in const [
        ('mobile', Size(320, 568)),
        ('Web', Size(1280, 800)),
      ]) {
        testWidgets(
          'Bingo status chrome renders ${locale.languageCode} on ${viewport.$1} in ${themeMode.name} mode',
          (tester) async {
            tester.view.physicalSize = viewport.$2;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            BingoReaction? tappedReaction;
            var commentPressed = false;
            var viewCommentsPressed = false;

            await tester.pumpWidget(
              MaterialApp(
                locale: locale,
                supportedLocales: const [
                  Locale('fr'),
                  Locale('en'),
                  Locale('cr'),
                ],
                localizationsDelegates: const [
                  FFLocalizationsDelegate(),
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                  FallbackMaterialLocalizationDelegate(),
                  FallbackCupertinoLocalizationDelegate(),
                ],
                theme: ThemeData(brightness: Brightness.light),
                darkTheme: ThemeData(brightness: Brightness.dark),
                themeMode: themeMode,
                home: Scaffold(
                  body: BingoStatusFrame(
                    publishedAt:
                        DateTime.now().subtract(const Duration(hours: 2)),
                    selectedReaction: BingoReaction.positive,
                    onReaction: (reaction) => tappedReaction = reaction,
                    onViewComments: () => viewCommentsPressed = true,
                    onCommentPressed: () => commentPressed = true,
                    commentCount: 12,
                    commentPreviews: [
                      parseBingoPublicComment(
                        id: 'preview-comment',
                        data: {
                          'user': 'anonymous-member',
                          'text': 'Une combinaison vraiment gagnante !',
                        },
                      )!,
                    ],
                    commentFeedback: FFLocalizations(locale)
                        .getText('bingo_story_comment_success'),
                    commentStatus: const BingoCommentStatus(
                      adminLiked: true,
                      adminLikedAt: null,
                      adminReply: 'Merci pour votre message !',
                      adminReplyAt: null,
                    ),
                    storyCount: 3,
                    currentStoryIndex: 1,
                    progressAnimation:
                        const AlwaysStoppedAnimation<double>(0.5),
                    onPreviousStory: () {},
                    onNextStory: () {},
                    child: const SizedBox(
                      key: ValueKey('status-chrome-bingo-content'),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(
              find.byKey(const ValueKey('bingo-story-header')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-progress')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-previous-area')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-next-area')),
              findsOneWidget,
            );
            expect(
              find.text(
                FFLocalizations(locale).getText('bingo_story_label'),
              ),
              findsOneWidget,
            );
            final publicationAge = tester.widget<Text>(
              find.byKey(const ValueKey('bingo-story-published-age')),
            );
            expect(publicationAge.data, isNotEmpty);
            expect(
              find.byKey(const ValueKey('bingo-story-like')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-dislike')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-comment-open')),
              findsOneWidget,
            );
            expect(
              find.text(
                FFLocalizations(locale).getText('bingo_comment_short'),
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-comment-preview')),
              findsOneWidget,
            );
            final previewText = tester.widget<Text>(
              find.byKey(
                const ValueKey('bingo-story-comment-preview-text'),
              ),
            );
            expect(
              previewText.textSpan?.toPlainText(),
              contains('Une combinaison vraiment gagnante !'),
            );
            expect(
              previewText.textSpan?.toPlainText(),
              isNot(contains(
                FFLocalizations(locale).getText('bingo_comment_member'),
              )),
            );
            expect(
              find.byKey(
                const ValueKey('bingo-story-comment-preview-avatar'),
              ),
              findsOneWidget,
            );
            expect(find.text('12'), findsOneWidget);
            expect(
              find.text(
                '${FFLocalizations(locale).getText('bingo_comments_view_all')} · 12',
              ),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-comment-field')),
              findsNothing,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-comment-success')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('bingo-story-admin-interaction')),
              findsOneWidget,
            );
            expect(
              find.text(
                FFLocalizations(locale).getText('bingo_story_admin_replied'),
              ),
              findsOneWidget,
            );
            expect(
              find.text(
                FFLocalizations(locale)
                    .getText('bingo_story_comment_reply_label'),
              ),
              findsNothing,
            );

            final reactionRect = tester.getRect(
              find.byKey(const ValueKey('bingo-story-reactions')),
            );
            final commentActionRect = tester.getRect(
              find.byKey(const ValueKey('bingo-story-comment-open')),
            );
            expect(reactionRect.bottom, lessThan(commentActionRect.top));
            final like = find.byKey(const ValueKey('bingo-story-like'));
            final dislike = find.byKey(const ValueKey('bingo-story-dislike'));
            expect(tester.getSize(like), tester.getSize(dislike));
            expect(tester.getSize(like).height,
                greaterThanOrEqualTo(kMinInteractiveDimension));
            expect(tester.getRect(like).right,
                lessThan(tester.getRect(dislike).left));
            expect(
                find.descendant(
                    of: like, matching: find.byIcon(Icons.check_rounded)),
                findsOneWidget);
            expect(
                find.text(FFLocalizations(locale).getText('bingo_won_short')),
                findsOneWidget);
            expect(
                find.text(
                    FFLocalizations(locale).getText('bingo_missed_short')),
                findsOneWidget);
            expect(tappedReaction, isNull);
            expect(tester.takeException(), isNull);

            await tester.tap(
              find.byKey(const ValueKey('bingo-story-dislike')),
            );
            await tester.pump();
            expect(tappedReaction, BingoReaction.negative);
            await tester.pumpAndSettle();

            await tester.tap(
              find.byKey(const ValueKey('bingo-story-comments-preview-open')),
            );
            await tester.pump();
            expect(viewCommentsPressed, isTrue);

            await tester.tap(
              find.byKey(const ValueKey('bingo-story-comment-open')),
            );
            await tester.pump();
            expect(commentPressed, isTrue);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('tapping the story can reopen the Bingo dialog on web',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: BingoStoryButton(
              onTap: () {
                showBingoDialog<void>(
                  context: context,
                  content: const SizedBox(
                    key: ValueKey('reopened-bingo-content'),
                    height: 200.0,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('bingo-story-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const ValueKey('reopened-bingo-content')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bingo-story-comment-open')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('bingo-story-reactions')),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('bingo-status-dialog'))),
      const Size(1280.0, 800.0),
    );
    final statusFrameSize =
        tester.getSize(find.byKey(const ValueKey('bingo-status-frame')));
    expect(statusFrameSize.height, 800.0);
    expect(
      statusFrameSize.width / statusFrameSize.height,
      closeTo(bingoStatusAspectRatio, 0.001),
    );
    final contentArea = tester.widget<SizedBox>(
      find.byKey(const ValueKey('bingo-status-content-area')),
    );
    expect(contentArea.width, bingoCardPresentationSize.width);
    expect(contentArea.height, bingoCardPresentationSize.height);

    expect(
      find.byKey(const ValueKey('bingo-story-close-button')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('bingo-story-close-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bingo-status-dialog')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Bingo status fills a portrait 9:16 mobile viewport',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBingoDialog<void>(
                context: context,
                content: const SizedBox(
                  key: ValueKey('mobile-bingo-status-content'),
                ),
              ),
              child: const Text('Bingo'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Bingo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final dialogSize =
        tester.getSize(find.byKey(const ValueKey('bingo-status-dialog')));
    final statusFrameSize =
        tester.getSize(find.byKey(const ValueKey('bingo-status-frame')));
    expect(dialogSize, const Size(320.0, 568.0));
    expect(statusFrameSize.height, 568.0);
    expect(
      statusFrameSize.width / statusFrameSize.height,
      closeTo(bingoStatusAspectRatio, 0.001),
    );
    expect(
      find.byKey(const ValueKey('mobile-bingo-status-content')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Bingo statuses expose progress and navigate right, left, and after 15 seconds',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBingoDialog<void>(
                context: context,
                stories: const [
                  BingoStatusItem(
                    content: Text(
                      'Premier Bingo',
                      key: ValueKey('first-bingo-status'),
                    ),
                  ),
                  BingoStatusItem(
                    content: Text(
                      'Deuxième Bingo',
                      key: ValueKey('second-bingo-status'),
                    ),
                  ),
                  BingoStatusItem(
                    content: Text(
                      'Troisième Bingo',
                      key: ValueKey('third-bingo-status'),
                    ),
                  ),
                ],
              ),
              child: const Text('Ouvrir les statuts'),
            ),
          ),
        ),
      ),
    );

    expect(bingoStatusDuration, const Duration(seconds: 15));

    await tester.tap(find.text('Ouvrir les statuts'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('first-bingo-status')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('bingo-story-progress')),
      findsOneWidget,
    );
    for (var index = 0; index < 3; index++) {
      expect(
        find.byKey(ValueKey('bingo-story-progress-track-$index')),
        findsOneWidget,
      );
    }

    await tester.tap(
      find.byKey(const ValueKey('bingo-story-next-area')),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('second-bingo-status')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('bingo-story-previous-area')),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('first-bingo-status')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('bingo-story-next-area')),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 14));
    expect(find.byKey(const ValueKey('second-bingo-status')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(find.byKey(const ValueKey('third-bingo-status')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Bingo status also fills a taller modern phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BingoStatusFrame(
            child: SizedBox(key: ValueKey('tall-mobile-bingo-content')),
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byKey(const ValueKey('bingo-status-frame'))),
      const Size(360.0, 800.0),
    );
    expect(
      find.byKey(const ValueKey('tall-mobile-bingo-content')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a successful Story comment is confirmed inline and clears the field',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? submittedComment;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBingoDialog<void>(
                context: context,
                content: const SizedBox(
                  key: ValueKey('comment-feedback-bingo-content'),
                ),
                storyDuration: const Duration(minutes: 1),
                commentSubmitter: (comment, _) async {
                  submittedComment = comment;
                },
              ),
              child: const Text('Commenter le Bingo'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Commenter le Bingo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('bingo-story-comments-open')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('bingo-story-comment-open')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      'Mwen te genyen avèk nou',
    );
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-sheet-submit')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(submittedComment, 'Mwen te genyen avèk nou');
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('bingo-story-comment-field')),
          )
          .controller
          ?.text,
      isEmpty,
    );
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet-success')),
      findsOneWidget,
    );
    expect(
      find.text(
        FFLocalizations(const Locale('fr'))
            .getText('bingo_story_comment_success'),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-sheet-close')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('bingo-story-comment-success')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('bingo-story-close-button')));
    await tester.pumpAndSettle();
  });

  testWidgets('a failed Story comment remains editable and shows its error',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBingoDialog<void>(
                context: context,
                content: const SizedBox(),
                storyDuration: const Duration(minutes: 1),
                commentSubmitter: (_, __) async {
                  throw StateError('Firebase unavailable');
                },
              ),
              child: const Text('Ouvrir le commentaire'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir le commentaire'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(
      find.byKey(const ValueKey('bingo-story-comment-open')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      List.filled(450, 'x').join(),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('bingo-comment-character-count')),
      findsOneWidget,
    );
    expect(find.text('450 / $bingoCommentMaxLength'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      'Gardez mon commentaire',
    );
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-sheet-submit')),
    );
    await tester.pump();
    await tester.pump();

    final commentField = tester.widget<TextField>(
      find.byKey(const ValueKey('bingo-story-comment-field')),
    );
    expect(commentField.controller?.text, 'Gardez mon commentaire');
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet-error')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-sheet-close')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('bingo-story-close-button')));
    await tester.pumpAndSettle();
  });

  testWidgets('Web desktop opens the comment input inside a bottom sheet',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBingoDialog<void>(
                context: context,
                content: const SizedBox(),
                storyDuration: const Duration(minutes: 1),
                commentSubmitter: (_, __) async {},
              ),
              child: const Text('Commentaire Web ordinateur'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Commentaire Web ordinateur'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey('bingo-story-comment-open')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final commentFieldFinder =
        find.byKey(const ValueKey('bingo-story-comment-field'));
    expect(commentFieldFinder, findsOneWidget);
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet')),
      findsOneWidget,
    );

    if (kIsWeb) {
      expect(find.byType(HtmlElementView), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    } else {
      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<TextField>(commentFieldFinder).focusNode?.hasFocus,
        isTrue,
      );
    }
    expect(tester.getSize(commentFieldFinder).height, 48.0);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-sheet-close')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('bingo-story-close-button')));
    await tester.pumpAndSettle();
  });

  testWidgets('Web mobile pauses the Story while the comment sheet is open',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBingoDialog<void>(
                context: context,
                content: const SizedBox(),
                storyDuration: const Duration(seconds: 1),
                commentSubmitter: (_, __) async {},
              ),
              child: const Text('Saisir un commentaire'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Saisir un commentaire'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('bingo-story-comment-open')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bingo-story-comment-field')),
      findsNothing,
    );
    if (kIsWeb) expect(find.byType(HtmlElementView), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('bingo-story-comment-open')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final commentFieldFinder =
        find.byKey(const ValueKey('bingo-story-comment-field'));
    expect(commentFieldFinder, findsOneWidget);
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet')),
      findsOneWidget,
    );

    if (kIsWeb) {
      expect(find.byType(HtmlElementView), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    } else {
      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<TextField>(commentFieldFinder).focusNode?.hasFocus,
        isTrue,
      );
    }
    expect(tester.getSize(commentFieldFinder).height, 48.0);

    await tester.pump(const Duration(seconds: 2));
    expect(
      find.byKey(const ValueKey('bingo-status-dialog')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('bingo-comment-sheet')),
      findsOneWidget,
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 300.0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester
          .getRect(find.byKey(const ValueKey('bingo-story-comment-field')))
          .bottom,
      lessThanOrEqualTo(500.0),
    );

    expect(tester.takeException(), isNull);

    await tester.tap(
      find.byKey(const ValueKey('bingo-comment-sheet-close')),
    );
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('bingo-status-dialog')),
      findsNothing,
    );
  });

  testWidgets('Web mobile comment has no hidden WebView interceptor',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Scaffold(
          body: BingoStatusFrame(
            onCommentPressed: () {},
            child: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WebViewAware), findsNothing);
  });
}
