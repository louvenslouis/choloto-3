import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

class BingoConfettiSound {
  final _audio = web.HTMLAudioElement();
  final _prepared = Completer<void>();
  final _age = Stopwatch();
  bool _started = false;
  bool _blocked = false;
  bool _closed = false;

  Future<void> prepare() {
    if (!_started && !_closed) {
      _started = true;
      _audio.oncanplay = ((web.Event _) => _finishPreparation()).toJS;
      _audio.onerror = ((web.Event _) => _finishPreparation()).toJS;
      _audio.preload = 'auto';
      _audio.src =
          ui_web.assetManager.getAssetUrl('assets/audios/bingo_fanfare.mp3');
      _audio.load();
    }
    return _prepared.future;
  }

  void _finishPreparation() {
    _audio.oncanplay = null;
    _audio.onerror = null;
    if (!_prepared.isCompleted) _prepared.complete();
  }

  void playPrepared() {
    if (_closed || _audio.readyState < 3 || _age.isRunning) return;
    _play();
  }

  void playFromGesture() {
    if (_closed || _age.isRunning) return;
    unawaited(prepare());
    _play();
  }

  void _play() {
    _age.start();
    unawaited(_audio.play().toDart.then<void>((_) {}, onError: (Object error) {
      _blocked = !_closed && _audio.error == null;
    }));
  }

  bool retryAfterGesture() {
    if (_closed || !_blocked || _age.elapsedMilliseconds >= 2750) return false;
    _blocked = false;
    // Issue play inside the original gesture. The caller replays the picture
    // and impact together with this cue.
    unawaited(_audio.play().toDart.then<void>((_) {}, onError: (Object _) {}));
    return true;
  }

  Future<void> dispose() async {
    _closed = true;
    _finishPreparation();
    _audio.pause();
    _audio.removeAttribute('src');
    _audio.load();
  }
}
