import 'dart:async';

import 'package:choloto/services/voice_screen_lock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the last voice releases the screen even during a pending lock',
      () async {
    final calls = <bool>[];
    final pending = Completer<void>();
    final lock = VoiceScreenLock(toggle: (value) async {
      calls.add(value);
      if (value) await pending.future;
    });
    final first = Object(), second = Object();
    lock.setPlaying(first, true);
    lock.setPlaying(first, true);
    lock.setPlaying(second, true);
    lock.setPlaying(first, false);
    lock.setPlaying(first, false);
    expect(calls, [true]);
    lock.setPlaying(second, false);
    expect(calls, [true]);
    pending.complete();
    await Future<void>.delayed(Duration.zero);
    expect(calls, [true, false]);
  });

  test('denied requests do not block the next playback', () async {
    final calls = <bool>[];
    final lock = VoiceScreenLock(toggle: (value) async {
      calls.add(value);
      if (calls.length == 1) throw StateError('denied');
    });
    final player = Object();
    for (final playing in [true, false, true, false]) {
      lock.setPlaying(player, playing);
      await Future<void>.delayed(Duration.zero);
    }
    expect(calls, [true, false, true, false]);
  });
}
