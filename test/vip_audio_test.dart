import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:choloto/components/vip_audio_bar.dart';
import 'package:choloto/vip/vip_audio.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support_chat_view_test.dart' show localizedApp;
import 'support/vip_clock_fixture.dart';
import 'support/voice_screen_lock_fixture.dart';

class _Player extends Fake implements AudioPlayer {
  final positions = StreamController<Duration>.broadcast();
  final complete = StreamController<void>.broadcast();
  final seeks = <int>[];
  int plays = 0, pauses = 0, disposals = 0;
  bool requireGesture = false;

  @override
  Stream<Duration> get onPositionChanged => positions.stream;
  @override
  Stream<void> get onPlayerComplete => complete.stream;
  @override
  Stream<AudioEvent> get eventStream => const Stream.empty();
  @override
  Future<void> setSource(Source source) async {
    expect((source as BytesSource).mimeType, 'audio/mpeg');
  }

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {
    expect(mode, ReleaseMode.stop);
  }

  @override
  Future<void> seek(Duration position) async {
    seeks.add(position.inMilliseconds);
  }

  @override
  Future<void> resume() async {
    if (requireGesture) {
      throw StateError("gesture");
    }
    plays++;
  }

  @override
  Future<void> pause() async {
    pauses++;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }
}

final _info =
    VipAudioInfo.parse({'id': 'soir', 'duration_ms': 84000, 'wave': 'QUJD'})!;
final _clip = VipAudioClip(
    Uint8List.fromList([1, 2, 3, 4]), {'soutni': 32000, 'favori': 100});
const _meta = {
  'id': 'soir',
  'path': 'vipAudio/pred/soir.mp3',
  'cues': {'soutni': 32000, 'favori': 100, 'chif4': 84000},
};
Future<VipAudioClip> _download(Map<String, dynamic>? meta,
        {String? token = 'demo'}) =>
    _info.download('pred', meta,
        bucket: 'demo-choloto.firebasestorage.app', token: token);

void main() {
  test(
      'ignore missing and malformed descriptors, never play a different revision',
      () async {
    for (final bad in [
      null,
      {},
      false,
      {'id': 'a', 'wave': '?', 'duration_ms': 1},
      {'id': 'a', 'wave': 'QUJD', 'duration_ms': 180001}
    ]) {
      expect(VipAudioInfo.parse(bad), isNull);
    }
    for (final data in <Map<String, dynamic>?>[
      null,
      {..._meta, 'id': 'midi'},
      {..._meta, 'path': 'vipAudio/other/soir.mp3'},
      {..._meta, 'path': 'https://example.test/audio.mp3'},
    ]) {
      await expectLater(_download(data), throwsFormatException);
    }
    await expectLater(_download(_meta, token: null), throwsFormatException);
  });

  test('authenticated Storage request loads bytes and valid cues only',
      () async {
    final clip = await http.runWithClient(
        () => _download(_meta),
        () => MockClient((req) async {
              expect(req.url.toString(),
                  'https://firebasestorage.googleapis.com/v0/b/demo-choloto.firebasestorage.app/o/vipAudio%2Fpred%2Fsoir.mp3?alt=media');
              expect(req.headers['Authorization'], 'Firebase demo');
              return http.Response.bytes(_clip.bytes, 200,
                  headers: {'content-type': 'audio/mpeg'});
            }));
    expect(clip.bytes, _clip.bytes);
    expect(clip.sectionAt(0), isNull);
    expect(clip.sectionAt(31999), 'favori');
    expect(clip.sectionAt(32000), 'soutni');
    expect(clip.cues.containsKey('chif4'), isFalse);
  });

  test('denied, missing, invalid and oversized Storage objects never play',
      () async {
    for (final (status, type, length) in [
      (403, 'audio/mpeg', 3),
      (404, 'audio/mpeg', 3),
      (200, 'text/plain', 3),
      (200, 'audio/mpeg', 0),
      (200, 'audio/mpeg', 950001)
    ]) {
      await http.runWithClient(
          () => expectLater(_download(_meta), throwsFormatException),
          () => MockClient((req) async => http.Response.bytes(
              Uint8List(length), status,
              headers: {'content-type': type})));
    }
  });

  test(
      'access expires before playback and stale loads cannot start after replacement',
      () async {
    final player = _Player();
    final pending = Completer<VipAudioClip>();
    final expired = VipAudioController(
        info: _info,
        load: () => fail('no fetch after expiry'),
        expires: DateTime(2000));
    await expired.toggle();
    expired.dispose();
    final audio = VipAudioController(
        info: _info, load: () => pending.future, playerFactory: () => player);
    final work = audio.toggle();
    audio.dispose();
    pending.complete(_clip);
    await work;
    expect(player.plays, 0);
  });

  testWidgets('server expiry stops playback and discards the prepared clip',
      (tester) async {
    final screen = recordVoiceScreenLock();
    final server = DateTime.utc(2050);
    var ticks = Duration.zero;
    final recheck = Completer<DateTime>();
    final clock = installVipClock(
        fetch: (_) =>
            ticks == Duration.zero ? Future.value(server) : recheck.future,
        elapsed: () => ticks);
    final player = _Player();
    var reads = 0;
    final control = VipAudioController(
        info: _info,
        expires: server.add(const Duration(seconds: 12)),
        playerFactory: () => player,
        load: () async {
          reads++;
          return _clip;
        });
    await control.toggle();
    expect(reads, 0);
    await clock.onSession('member');
    await control.toggle();
    expect(control.playing, isTrue);
    ticks = const Duration(seconds: 1);
    final pending = clock.refresh();
    await tester.pump();
    expect(control.playing, isFalse);
    recheck.complete(server.add(ticks));
    await pending;
    await tester.pump();
    await control.toggle();
    expect(control.playing, isTrue);
    expect(reads, 1);
    ticks = const Duration(seconds: 12);
    await tester.pump(ticks);
    expect(control.expired, isTrue);
    expect(control.playing, isFalse);
    expect(screen, [true, false, true, false]);
    expect(player.disposals, 1);
    await control.toggle();
    expect(reads, 1);
    control.dispose();
  });

  test('a blocked first play retries on tap without a second download',
      () async {
    final screen = recordVoiceScreenLock();
    final player = _Player()..requireGesture = true;
    var reads = 0;
    final audio = VipAudioController(
        info: _info,
        playerFactory: () => player,
        load: () async {
          reads++;
          return _clip;
        });
    await audio.toggle();
    expect(audio.error, isTrue);
    expect(screen, isEmpty);
    player.requireGesture = false;
    await audio.toggle();
    expect(reads, 1);
    expect(audio.playing, isTrue);
    expect(screen, [true]);
    audio.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(screen, [true, false]);
  });

  test('VIP keeps the screen awake only while the clip plays', () async {
    final screen = recordVoiceScreenLock();
    final player = _Player();
    final pending = Completer<VipAudioClip>();
    final audio = VipAudioController(
        info: _info, load: () => pending.future, playerFactory: () => player);
    addTearDown(audio.dispose);
    final start = audio.toggle();
    expect(screen, isEmpty);
    pending.complete(_clip);
    await start;
    player.positions.add(const Duration(seconds: 4));
    await audio.seek(12000);
    expect(screen, [true]);
    audio.pause();
    expect(screen, [true, false]);
    await audio.toggle();
    player.complete.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(screen, [true, false, true, false]);
  });

  test('one clip at a time, retry on error, resume, seek and replay', () async {
    final player = _Player();
    var reads = 0;
    final audio = VipAudioController(
        info: _info,
        load: () async {
          if (++reads == 1) throw StateError('offline');
          return _clip;
        },
        playerFactory: () => player);
    final second = VipAudioController(
        info: _info, load: () async => _clip, playerFactory: () => _Player());
    expect(reads, 0);
    await audio.toggle();
    expect(audio.error, isTrue);
    await audio.toggle();
    await audio.seek(34500);
    expect(audio.section.value, 'soutni');
    await audio.seek(-10);
    expect(player.seeks, [34500, 0]);
    await second.toggle();
    expect(audio.playing, isFalse);
    expect(player.pauses, 1);
    await audio.toggle();
    expect(second.playing, isFalse);
    player.complete.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(audio.positionMs, 0);
    expect(audio.playing, isFalse);
    await audio.toggle();
    expect(reads, 2);
    expect(player.plays, 3);
    second.dispose();
    audio.dispose();
    expect(player.disposals, 1);
  });

  testWidgets(
      'sticky controls, cue changes, seek, rewind and pause while scrolling',
      (tester) async {
    final player = _Player();
    final audio = VipAudioController(
        info: _info, load: () async => _clip, playerFactory: () => player);
    addTearDown(audio.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(localizedApp(
        locale: const Locale('fr'),
        brightness: Brightness.dark,
        child: SingleChildScrollView(
            child: Column(children: [
          const SizedBox(height: 120),
          VipAudioBar(audio),
          vipAudioHighlight(
              audio, 'soutni', const SizedBox(width: 180, height: 180)),
          const SizedBox(height: 900),
        ]))));
    await tester.pumpAndSettle();
    expect(player.plays, 0);
    await tester.tap(find.text('Écouter'));
    await tester.pumpAndSettle();
    player.positions.add(const Duration(seconds: 32));
    await tester.pumpAndSettle();
    final highlight = find.byKey(const ValueKey('vip-speaking-soutni'));
    expect(highlight, findsOneWidget);
    expect(find.text('0:32 / 1:24'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.replay_10_rounded));
    await tester.pumpAndSettle();
    expect(player.seeks.last, 22000);
    expect(highlight, findsNothing);
    await tester.tap(find.byKey(const ValueKey('vip-audio-seek')));
    await tester.pumpAndSettle();
    expect(player.seeks.last, closeTo(42000, 2));
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();
    final pinned = find.byKey(const ValueKey('vip-audio-pinned'));
    expect(pinned, findsOneWidget);
    expect(tester.getTopLeft(pinned).dy, 0);
    await tester.tap(find.descendant(
        of: pinned, matching: find.byIcon(Icons.pause_rounded)));
    await tester.pumpAndSettle();
    expect(player.pauses, 1);
    expect(pinned, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
