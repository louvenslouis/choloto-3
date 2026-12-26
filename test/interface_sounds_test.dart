import 'package:choloto/components/draw_result_chip.dart';
import 'package:choloto/components/eclat_entrance.dart';
import 'package:choloto/components/home_feature_section.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/services/interface_sounds.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/navigation_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('navigation sounds are absent from the app bundle', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(
        manifest
            .listAssets()
            .where((path) => path.startsWith('assets/audios/ui_')),
        isEmpty);
  });

  testWidgets(
      'cards, shortcuts and draw balls stay silent with effects on or off',
      (tester) async {
    final log = recordNavigationAudio(tester);
    final actions = <String>[];
    Widget scene(bool enabled) => MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: InterfaceSounds(
          enabled: enabled,
          child: Scaffold(
              body: SingleChildScrollView(
                  child: SizedBox(
                      width: 358,
                      child: HomeFeatureSection(
                        onViewResults: () => actions.add('draws'),
                        onVip: () => actions.add('vip'),
                        onChance: () {},
                        onVideo: () => actions.add('video'),
                        onSaints: () {},
                        onTchala: () {},
                        onHistory: () {},
                        draws: const Row(children: [
                          ElasticDrawBall(value: '09', size: 42),
                          ElasticDrawBall(value: '-', size: 42)
                        ]),
                      )))),
        ));
    await tester.pumpWidget(scene(true));
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    final vip = find.byKey(const ValueKey('home-open-vip'));
    final ticket = find.byKey(const ValueKey('home-feature-card-draws'));
    final finger = await tester.startGesture(tester.getCenter(vip));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    await tester.tap(vip);
    await tester.tap(ticket);
    expect(actions, ['vip', 'draws']);
    expect(log, isEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(ticket);
    await tester.pumpAndSettle();
    final video = find.byKey(const ValueKey('home-shortcut-video'));
    await tester.ensureVisible(video);
    await tester.tap(video);
    await tester.pumpAndSettle();
    expect(actions.last, 'video');
    final ball = find.text('09');
    await tester.ensureVisible(ball);
    await tester.tap(find.text('-'));
    await tester.tap(ball);
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    await tester.pumpWidget(scene(false));
    await tester.ensureVisible(ticket);
    await tester.tap(ticket);
    await tester.pumpAndSettle();
    expect(actions.last, 'draws');
    expect(log, isEmpty);
    await tester.pumpWidget(scene(true));
    await tester.ensureVisible(vip);
    await tester.tap(vip);
    await tester.pumpAndSettle();
    expect(actions.last, 'vip');
    expect(log, isEmpty);
  });
  testWidgets(
      'artwork settles once, keeps its hit target and honors reduced motion',
      (tester) async {
    Widget scene(bool reduced) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: const Center(
            child: EclatEntrance(
                delayMs: 100, child: SizedBox.square(dimension: 52))));
    final transform = find.descendant(
        of: find.byType(EclatEntrance), matching: find.byType(Transform));
    Transform frame() => tester.widget<Transform>(transform);
    await tester.pumpWidget(scene(false));
    final initial = frame().transform;
    expect(initial.isIdentity(), isFalse);
    expect(frame().transformHitTests, isFalse);
    await tester.pump(const Duration(milliseconds: 80));
    expect(frame().transform, initial);
    await tester.pump(const Duration(milliseconds: 160));
    expect(frame().transform, isNot(initial));
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(false));
    expect(frame().transform.isIdentity(), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(scene(true));
    expect(frame().transform.isIdentity(), isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
