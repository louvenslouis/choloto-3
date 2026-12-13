import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// Keep playback inside the original gesture and avoid an AudioContext per
/// sound. A browser that blocks audio must not replay the cue on a later tap.
class InterfaceClip {
  InterfaceClip(String asset) {
    _audio.preload = 'auto';
    _audio.src = ui_web.assetManager.getAssetUrl('assets/$asset');
    _audio.load();
  }

  final _audio = web.HTMLAudioElement();
  bool get ready => _audio.readyState >= 3;

  void play() {
    if (!ready || !_audio.paused) return;
    _audio.currentTime = 0;
    _audio.play().toDart.ignore();
  }

  void dispose() {
    _audio.pause();
    _audio.removeAttribute('src');
    _audio.load();
  }
}
