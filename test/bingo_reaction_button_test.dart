import 'dart:async';

import 'package:choloto/autres/bingo/bingo/bingo_reaction_button.dart';
import 'package:choloto/autres/bingo/bingo/bingo_reaction_service.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _Total extends Fake implements AggregateQuerySnapshot {
  _Total(this.count);
  @override
  final int count;
}

class _Query extends Fake implements AggregateQuery {
  int winFilters = 0;
  Future<AggregateQuerySnapshot> result = Future.value(_Total(42));
  @override
  Future<AggregateQuerySnapshot> get(
          {AggregateSource source = AggregateSource.server}) =>
      result;
}

// Test doubles isolate aggregation responses without a Firebase connection.
// ignore: subtype_of_sealed_class
class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.query);
  final _Query query;
  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    expect(field, 'gain');
    expect(isEqualTo, isTrue);
    query.winFilters++;
    return this;
  }

  @override
  AggregateQuery count() => query;
}

// ignore: subtype_of_sealed_class
class _Bingo extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Bingo(this.query);
  final _Query query;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    expect(path, 'bingostats');
    return _Collection(query);
  }
}

void main() {
  testWidgets('story shows only confirmed wins next to the winning label',
      (tester) async {
    final query = _Query();
    final bingo = _Bingo(query);
    final won = find.byKey(const ValueKey('bingo-story-like'));
    final missed = find.byKey(const ValueKey('bingo-story-dislike'));
    final badge = find.byKey(const ValueKey('bingo-story-win-count'));
    BingoReaction? chosen;
    Future<void> show(_Bingo? publication, {BingoReaction? selected}) async {
      await tester.pumpWidget(MaterialApp(
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: Scaffold(
            body: SizedBox(
          width: 288,
          child: BingoReactionButton(
            inline: true,
            reference: publication,
            selectedReaction: selected,
            onReaction: (value) => chosen = value,
          ),
        )),
      ));
      await tester.pumpAndSettle();
    }

    await show(bingo);
    expect(query.winFilters, 1);
    expect(find.descendant(of: won, matching: find.text('42')), findsOneWidget);
    expect(tester.getRect(badge).left,
        greaterThan(tester.getRect(find.text('I won')).right));
    expect(find.descendant(of: missed, matching: find.byType(Text)),
        findsOneWidget);
    expect(
        find.descendant(
            of: missed,
            matching: find.byKey(const ValueKey('bingo-story-crying-face'))),
        findsOneWidget);
    expect(find.byIcon(Icons.remove_circle_outline), findsNothing);
    expect(find.textContaining('Reactions'), findsNothing);
    await tester.tap(won);
    expect(chosen, BingoReaction.positive);
    query.result = Future.value(_Total(43));
    await show(bingo, selected: chosen);
    expect(find.descendant(of: won, matching: find.text('43')), findsOneWidget);
    await tester.tap(missed);
    expect(chosen, BingoReaction.negative);
    query.result = Future.value(_Total(42));
    await show(bingo, selected: chosen);
    expect(find.descendant(of: won, matching: find.text('42')), findsOneWidget);
    expect(find.descendant(of: missed, matching: badge), findsNothing);

    final pending = Completer<AggregateQuerySnapshot>();
    final next = _Bingo(_Query()..result = pending.future);
    await show(next);
    expect(find.text('42'), findsNothing);
    pending.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsNothing);
    await show(_Bingo(_Query()..result = Future.value(_Total(0))));
    expect(find.descendant(of: won, matching: find.text('0')), findsOneWidget);
    await show(null);
    expect(badge, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a large story count fits both actions at 320px with enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const locales = [Locale('fr'), Locale('en'), Locale('cr')];
    for (final locale in locales) {
      final query = _Query()..result = Future.value(_Total(12345));
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: locales,
        localizationsDelegates: const [
          FFLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          FallbackMaterialLocalizationDelegate(),
          FallbackCupertinoLocalizationDelegate(),
        ],
        home: Scaffold(
            body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: SizedBox(
              width: 288,
              child: BingoReactionButton(
                reference: _Bingo(query),
                inline: true,
                onReaction: (_) {},
              ),
            ),
          ),
        )),
      ));
      await tester.pumpAndSettle();
      final won = find.byKey(const ValueKey('bingo-story-like'));
      final missed = find.byKey(const ValueKey('bingo-story-dislike'));
      expect(tester.getRect(won).contains(tester.getCenter(find.text('12345'))),
          isTrue);
      expect(find.descendant(of: missed, matching: find.byType(Text)),
          findsOneWidget);
      expect(won.hitTestable(), findsOneWidget);
      expect(missed.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
      'total refreshes on selection, removal and Bingo change; menu pauses and resumes',
      (tester) async {
    final query = _Query();
    final reference = _Bingo(query);
    var opened = 0;
    var closed = 0;
    BingoReaction? chosen;
    Future<void> show(
        {BingoReaction? selected, bool enabled = true, _Bingo? bingo}) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: Scaffold(
            body: BingoReactionButton(
          reference: bingo ?? reference,
          selectedReaction: selected,
          enabled: enabled,
          onReaction: (value) => chosen = value,
          onMenuOpened: () => opened++,
          onMenuClosed: () => closed++,
        )),
      ));
      await tester.pumpAndSettle();
    }

    await show();
    expect(find.text('42'), findsOneWidget);
    expect(query.winFilters, 0);
    await tester.tap(find.byType(BingoReactionButton));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(chosen, isNull);
    await tester.tap(find.byKey(const ValueKey('bingo-story-like')));
    await tester.pumpAndSettle();
    expect(chosen, BingoReaction.positive);
    expect(closed, 1);
    query.result = Future.value(_Total(43));
    await show(selected: BingoReaction.positive);
    expect(find.text('43'), findsOneWidget);
    query.result = Future.value(_Total(42));
    await show();
    expect(find.text('42'), findsOneWidget);
    await show(enabled: false);
    await tester.tap(find.byType(BingoReactionButton));
    await tester.pumpAndSettle();
    expect(opened, 1);
    final nextQuery = _Query()..result = Future.value(_Total(7));
    await show(bingo: _Bingo(nextQuery));
    expect(find.text('7'), findsOneWidget);
    expect(find.text('42'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'loading and offline totals never claim zero; opening menu retries',
      (tester) async {
    final query = _Query();
    final pending = Completer<AggregateQuerySnapshot>();
    query.result = pending.future;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: Scaffold(
          body: BingoReactionButton(
              reference: _Bingo(query), onReaction: (_) {})),
    ));
    expect(find.text('…'), findsOneWidget);
    pending.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text('—'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    query.result = Future.value(_Total(0));
    await tester.tap(find.byType(BingoReactionButton));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bingo-story-like')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
