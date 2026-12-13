import 'dart:async';
import 'dart:typed_data' show Endian;

import 'package:audioplayers/audioplayers.dart';
import 'package:choloto/components/draw_result_chip.dart';
import 'package:choloto/components/eclat_entrance.dart';
import 'package:choloto/components/home_feature_section.dart';
import 'package:choloto/flutter_flow/internationalization.dart';
import 'package:choloto/services/interface_clip.dart';
import 'package:choloto/services/interface_sounds.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Player extends Fake implements AudioPlayer {
  final loaded = Completer<void>();
  final disposed = Completer<void>();
  int starts = 0;
  @override
  set positionUpdater(PositionUpdater? value) => expect(value, isNull);
  @override
  PlayerState state = PlayerState.stopped;
  @override
  Future<void> setAudioContext(AudioContext audio) async {
    expect(audio.android.audioFocus, AndroidAudioFocus.none);
    expect(audio.iOS.category, AVAudioSessionCategory.ambient);
  }

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {
    expect(mode, ReleaseMode.stop);
  }

  @override
  Future<void> setSource(Source source) {
    expect((source as AssetSource).path, 'audios/ui_ball.wav');
    return loaded.future;
  }

  @override
  Future<void> resume() async {
    starts++;
    state = PlayerState.playing;
  }

  @override
  Future<void> dispose() async => disposed.complete();
}

class _Clip extends Fake implements InterfaceClip {
  _Clip(this.name, this.log);
  final String name;
  final List<String> log;
  @override
  bool ready = true;
  @override
  void play() => log.add(name);
  @override
  void dispose() => ready = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'the four local cues are distinct, short PCM clips with no clipped peaks',
      () async {
    final lengths = <int>{};
    for (final cue in InterfaceCue.values) {
      final data = await rootBundle.load('assets/audios/ui_${cue.name}.wav');
      lengths.add(data.lengthInBytes);
      expect(data.getUint32(0), 0x52494646);
      expect(data.getUint16(20, Endian.little), 1);
      expect(data.getUint16(22, Endian.little), 1);
      expect(data.getUint16(34, Endian.little), 16);
      final rate = data.getUint32(24, Endian.little);
      final samples = data.getUint32(40, Endian.little) ~/ 2;
      expect(samples / rate, inInclusiveRange(.05, .35));
      var peak = 0;
      for (int i = 0; i < samples; i++) {
        final sample = data.getInt16(44 + 2 * i, Endian.little).abs();
        if (sample > peak) peak = sample;
      }
      expect(peak, inInclusiveRange(2000, 6000));
    }
    expect(lengths, hasLength(4));
  });
  test('native clips drop early taps, reuse the player and release it',
      () async {
    final player = _Player();
    final clip = InterfaceClip('audios/ui_ball.wav', player: player);
    clip.play();
    player.loaded.complete();
    await Future<void>.delayed(Duration.zero);
    expect(player.starts, 0);
    clip.play();
    clip.play();
    expect(player.starts, 1);
    player.state = PlayerState.completed;
    clip.play();
    expect(player.starts, 2);
    clip.dispose();
    await player.disposed.future;
    expect(clip.ready, isFalse);
  });
  test('muting while a cue loads discards it', () async {
    final player = _Player();
    final clip = InterfaceClip('audios/ui_ball.wav', player: player);
    await Future<void>.delayed(Duration.zero);
    clip.dispose();
    player.loaded.complete();
    await player.disposed.future;
    clip.play();
    expect(player.starts, 0);
  });
  testWidgets(
      'only an accepted action sounds and muting never blocks navigation',
      (tester) async {
    final log = <String>[];
    final actions = <String>[];
    final clips = <_Clip>[];
    Widget scene(bool enabled) => MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [FFLocalizationsDelegate()],
        home: InterfaceSounds(
          enabled: enabled,
          createClip: (name) {
            final clip = _Clip(name, log);
            clips.add(clip);
            return clip;
          },
          child: Scaffold(
              body: SingleChildScrollView(
                  child: SizedBox(
                      width: 358,
                      child: HomeFeatureSection(
                        onViewResults: () => actions.add('draws'),
                        onVip: () => actions.add('vip'),
                        onChance: () {},
                        onVideo: () {},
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
    expect(clips, hasLength(4));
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
    expect(log, ['audios/ui_vip.wav']);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(ticket);
    await tester.pumpAndSettle();
    final ball = find.text('09');
    await tester.ensureVisible(ball);
    await tester.tap(find.text('-'));
    await tester.tap(ball);
    await tester.pumpAndSettle();
    expect(
        log, ['audios/ui_vip.wav', 'audios/ui_card.wav', 'audios/ui_ball.wav']);
    await tester.pumpWidget(scene(false));
    expect(clips.every((clip) => !clip.ready), isTrue);
    await tester.tap(ticket);
    await tester.pumpAndSettle();
    expect(actions.last, 'draws');
    expect(log, hasLength(3));
    await tester.pumpWidget(scene(true));
    await tester.ensureVisible(vip);
    await tester.tap(vip);
    await tester.pumpAndSettle();
    expect(log.last, 'audios/ui_vip.wav');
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
