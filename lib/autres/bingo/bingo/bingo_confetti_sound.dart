import 'package:audioplayers/audioplayers.dart';

/// One short cue per confetti burst. A late asset load must not play after
/// the reader has dismissed or replaced this story.
class BingoConfettiSound {
  BingoConfettiSound({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  bool _closed = false;
  Future<void>? _starting;

  void play() {
    _starting ??= _start();
  }

  Future<void> _start() async {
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
      await _player.setSource(AssetSource('audios/bingo_confetti.wav'));
      if (!_closed) await _player.resume();
    } on Exception {
      // The visual celebration remains available when audio is unavailable.
    }
  }

  void retryAfterGesture() {} // Only browsers require an activation gesture.

  Future<void> dispose() async {
    _closed = true;
    await _starting;
    try {
      await _player.dispose();
    } on Exception {
      // Audio may already be unavailable when closing the reader.
    }
  }
}
