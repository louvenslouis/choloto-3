import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:choloto/autres/bingo/bingo/bingo_confetti_sound.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Player extends Fake implements AudioPlayer {
  final loading = Completer<Source>();
  final prepared = Completer<void>();
  final played = Completer<void>();
  int starts = 0;
  bool closed = false;

  @override
  Future<void> setAudioContext(AudioContext context) async {
    expect(context.iOS.category, AVAudioSessionCategory.ambient);
    expect(context.android.audioFocus, AndroidAudioFocus.none);
  }

  @override
  Future<void> setSource(Source source) {
    loading.complete(source);
    return prepared.future;
  }

  @override
  Future<void> resume() async {
    starts++;
    played.complete();
  }

  @override
  Future<void> dispose() async => closed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('preparing a cue is silent and a ready burst starts only once',
      () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player);
    final ready = sound.prepare();
    expect(sound.prepare(), same(ready));
    final source = await player.loading.future as AssetSource;
    expect(source.path, 'audios/bingo_fanfare.mp3');
    final data = await rootBundle.load('assets/${source.path}');
    expect(data.lengthInBytes, greaterThan(0));
    sound.playPrepared();
    player.prepared.complete();
    await ready;
    expect(player.starts, 0, reason: 'A missed cue must not play late');
    sound.playPrepared();
    sound.playPrepared();
    expect(player.starts, 1);
    await sound.dispose();
    expect(player.closed, isTrue);
  });

  test('unmuting plays immediately once ready and muting releases the player',
      () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player);
    sound.playFromGesture();
    await player.loading.future;
    expect(player.starts, 0);
    player.prepared.complete();
    await player.played.future;
    sound.playPrepared();
    expect(player.starts, 1);
    await sound.dispose();
    expect(player.closed, isTrue);
  });

  test('muting while the fanfare loads cancels an explicit unmute', () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player);
    sound.playFromGesture();
    await player.loading.future;
    final closed = sound.dispose();
    player.prepared.complete();
    await closed;
    expect(player.starts, 0);
    expect(player.closed, isTrue);
  });

  test('leaving the story during preparation cancels the cue', () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player);
    final ready = sound.prepare();
    await player.loading.future;
    final closed = sound.dispose();
    player.prepared.complete();
    await ready;
    sound.playPrepared();
    await closed;
    expect(player.starts, 0);
    expect(player.closed, isTrue);
  });
}
