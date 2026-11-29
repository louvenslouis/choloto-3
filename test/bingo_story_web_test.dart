@TestOn('browser')
library;

import 'package:choloto/autres/bingo/bingo/bingo_ball_backdrop.dart';
import 'package:choloto/autres/bingo/bingo/bingo_shareable_story.dart';
import 'package:choloto/autres/bingo/stackbingo/bingo_story_result_ticket.dart';
import 'package:choloto/backend/schema/structs/data_stack_struct.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opening and reading a Bingo status never mounts an export copy',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      localizationsDelegates: const [FFLocalizationsDelegate()],
      home: Scaffold(
        body: BingoShareableStory(result: DataStackStruct(boul: '11')),
      ),
    ));
    final artwork = find.byType(BingoBallBackdrop);
    final tickets = find.byType(BingoStoryResultTicket);
    String front() =>
        tester.widget<BingoStoryResultTicket>(tickets.last).entry.boul;
    expect(front(), '11');
    await tester.pump(const Duration(milliseconds: 600));
    expect(artwork, findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(front(), '11');
    expect(artwork, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
