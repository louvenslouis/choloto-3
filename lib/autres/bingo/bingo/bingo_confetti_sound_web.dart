import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

class BingoConfettiSound {
  final _audio = web.HTMLAudioElement()
    ..src = ui_web.assetManager.getAssetUrl('assets/audios/bingo_confetti.wav');
  final _age = Stopwatch()..start();
  bool _mayRetry = true;
  bool _blocked = false;
  bool _closed = false;

  void play() {
    _blocked = false;
    // Call play synchronously so a retry uses the current user gesture.
    unawaited(_audio.play().toDart.then<void>((_) {}, onError: (Object error) {
      _blocked = !_closed && _mayRetry;
    }));
  }

  void retryAfterGesture() {
    if (_blocked && !_closed && _age.elapsedMilliseconds < 2750) {
      _mayRetry = false;
      play();
    }
  }

  Future<void> dispose() async {
    _closed = true;
    _audio.pause();
    _audio.removeAttribute('src');
    _audio.load();
  }
}
