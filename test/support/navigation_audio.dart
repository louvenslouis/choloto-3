import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Record both platform clicks and attempts to start a custom sound.
List<String> recordNavigationAudio(WidgetTester tester) {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemSound.play') calls.add(call.method);
    return null;
  });
  messenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers'), (call) async {
    calls.add(call.method);
    return null;
  });
  return calls;
}
