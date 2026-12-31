import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

class BingoConfettiSound {
  BingoConfettiSound({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  Future<void>? _preparation;
  Future<void>? _playback;
  bool _ready = false;
  bool _closed = false;

  Future<void> prepare() => _preparation ??= _prepare();

  Future<void> _prepare() async {
    try {
      await _player.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ));
      if (_closed) return;
      await _player.setSource(AssetSource('audios/bingo_fanfare.mp3'));
      _ready = true;
    } on Exception {
      // Devices without audio still show the celebration.
    }
  }

  void playPrepared() {
    if (_ready && !_closed) _playback ??= _resume();
  }

  void playFromGesture() {
    unawaited(prepare().then((_) => playPrepared()));
  }

  Future<void> _resume() async {
    try {
      await _player.resume();
    } on Exception {
      // The audio output can become unavailable between prepare and resume.
    }
  }

  bool retryAfterGesture() => false;

  Future<void> dispose() async {
    _closed = true;
    await _preparation;
    await _playback;
    try {
      await _player.dispose();
    } on Exception {
      // The player can already be unavailable.
    }
  }
}
