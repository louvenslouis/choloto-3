import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// The screen lock is shared by the whole app, including overlapping routes.
class VoiceScreenLock {
  VoiceScreenLock({Future<void> Function(bool)? toggle})
      : _toggle = toggle ?? _toggleScreen;

  static VoiceScreenLock instance = VoiceScreenLock();
  final Future<void> Function(bool) _toggle;
  final _players = Set<Object>.identity();
  bool _updating = false;

  void setPlaying(Object player, bool playing) {
    final wasActive = _players.isNotEmpty;
    if (playing) {
      _players.add(player);
    } else {
      _players.remove(player);
    }
    if (!_updating && wasActive != _players.isNotEmpty) {
      unawaited(_sync());
    }
  }

  Future<void> _sync() async {
    _updating = true;
    bool enable;
    do {
      enable = _players.isNotEmpty;
      try {
        await _toggle(enable);
      } catch (_) {
        // A denied or unsupported wake lock must never interrupt playback.
      }
      // A pause, dismissal or new voice can arrive during the platform call.
    } while (enable != _players.isNotEmpty);
    _updating = false;
  }

  static Future<void> _toggleScreen(bool enable) async {
    await WakelockPlus.toggle(enable: enable);
    // On Web, toggle starts the request. Wait for it to settle before a
    // possible release so an immediate pause cannot leave the screen awake.
    if (kIsWeb && enable) await WakelockPlus.enabled;
  }
}
