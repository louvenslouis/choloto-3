import 'package:choloto/services/voice_screen_lock.dart';
import 'package:flutter_test/flutter_test.dart';

List<bool> recordVoiceScreenLock() {
  final calls = <bool>[];
  final previous = VoiceScreenLock.instance;
  VoiceScreenLock.instance = VoiceScreenLock(toggle: (enable) async {
    calls.add(enable);
  });
  addTearDown(() => VoiceScreenLock.instance = previous);
  return calls;
}
