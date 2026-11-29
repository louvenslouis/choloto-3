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
  test('one chime per burst, even when playback is requested twice', () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player)
      ..play()
      ..play();
    await player.loading.future;
    player.prepared.complete();
    await player.played.future;
    await sound.dispose();
    expect(player.starts, 1);
    expect(player.closed, isTrue);
  });

  test('leaving the story before the cue loads cancels playback', () async {
    final player = _Player();
    final sound = BingoConfettiSound(player: player)..play();
    await player.loading.future;
    final closed = sound.dispose();
    player.prepared.complete();
    await closed;
    expect(player.starts, 0);
    expect(player.closed, isTrue);
  });
}
