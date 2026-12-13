import 'package:audioplayers/audioplayers.dart';

/// Ambient audio respects the iOS silent switch and does not claim Android
/// audio focus. Short effects do not need per-frame position updates.
class InterfaceClip {
  InterfaceClip(String asset, {AudioPlayer? player})
      : _player = player ?? AudioPlayer() {
    _preparation = _prepare(asset);
  }

  final AudioPlayer _player;
  late final Future<void> _preparation;
  bool _ready = false;
  bool _closed = false;
  bool get ready => _ready && !_closed;

  Future<void> _prepare(String asset) async {
    try {
      _player.positionUpdater = null;
      await _player.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ));
      if (_closed) return;
      await _player.setReleaseMode(ReleaseMode.stop);
      if (_closed) return;
      await _player.setSource(AssetSource(asset));
      _ready = true;
    } on Exception {
      // Missing audio hardware or an unavailable asset leaves this cue silent.
    }
  }

  void play() {
    if (ready && _player.state != PlayerState.playing) {
      _player.resume().ignore();
    }
  }

  void dispose() {
    _closed = true;
    _preparation.then((_) => _player.dispose()).ignore();
  }
}
