import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:choloto/autres/bingo/bingo/bingo_confetti_sound.dart';
import 'package:flutter_test/flutter_test.dart';

class _Player extends Fake implements AudioPlayer {
  final loading = Completer<void>();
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
    expect((source as AssetSource).path, 'audios/bingo_confetti.wav');
    loading.complete();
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
  test('preparing a cue is silent and a ready burst starts only once',
      () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player);
    final ready = sound.prepare();
    expect(sound.prepare(), same(ready));
    await player.loading.future;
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
