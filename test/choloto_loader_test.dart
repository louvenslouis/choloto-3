import 'package:choloto/components/choloto_loader.dart';
import 'package:choloto/flutter_flow/flutter_flow_theme.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _preview({
  String language = 'fr',
  bool reduced = false,
  Widget loader = const CholotoLoader(),
}) =>
    MaterialApp(
      supportedLocales: const [Locale('fr'), Locale('en'), Locale('cr')],
      locale: Locale(language),
      localizationsDelegates: const [
        FFLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FallbackMaterialLocalizationDelegate(),
        FallbackCupertinoLocalizationDelegate(),
      ],
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Center(child: loader),
      ),
    );

void main() {
  final artwork = find.descendant(
      of: find.byType(CholotoLoader), matching: find.byType(CustomPaint));

  void expectPyramid(WidgetTester tester, {bool dots = false}) {
    final theme = DarkModeTheme();
    final drawing = paints..translate(); // origin at the centre of the canvas
    for (final row in [3, 4]) {
      for (var i = 0; i < row; i++) {
        // CHO's centres bisect the three gaps between the LOTO centres.
        drawing.translate(x: (i - (row - 1) / 2) * 180, y: row == 3 ? -78 : 78);
        if (dots) {
          drawing.circle(color: theme.onPrimary);
        } else {
          drawing.path(color: theme.primary);
        }
      }
    }
    expect(tester.renderObject(artwork), drawing);
  }

  for (final (language, label) in const [
    ('fr', 'Chargement'),
    ('en', 'Loading'),
    ('cr', 'Ap chaje'),
  ]) {
    testWidgets('seven gold balls with one accessible label in $language',
        (tester) async {
      await tester.pumpWidget(_preview(language: language));
      await tester.pump();
      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expectPyramid(tester);
      await tester.pump(CholotoLoader.period ~/ 2);
      await tester.pump(CholotoLoader.period ~/ 2);
      expectPyramid(tester);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox());
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('reduced motion freezes and can resume without resizing',
      (tester) async {
    await tester.pumpWidget(_preview());
    await tester.pump(const Duration(milliseconds: 2400));
    final bounds = tester.getRect(artwork);
    await tester.pumpWidget(_preview(reduced: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expectPyramid(tester);
    expect(tester.getRect(artwork), bounds);
    await tester.pumpWidget(_preview());
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.getRect(artwork), bounds);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('compact controls use a seven-dot pyramid on gold',
      (tester) async {
    await tester.pumpWidget(_preview(
        reduced: true,
        loader: const CholotoLoader(width: 32, onPrimary: true)));
    await tester.pumpAndSettle();
    expect(tester.getSize(artwork).width, 32);
    expectPyramid(tester, dots: true);
  });
}
