@TestOn('browser')
library;

import 'dart:ui_web' as ui_web;

import 'package:choloto/autres/home/android_test_browser_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only Android browsers can present the Play test invitation', () {
    final original = ui_web.browser.debugOperatingSystemOverride;
    addTearDown(() => ui_web.browser.debugOperatingSystemOverride = original);
    for (final os in ui_web.OperatingSystem.values) {
      ui_web.browser.debugOperatingSystemOverride = os;
      expect(canOfferPlayTest, os == ui_web.OperatingSystem.android,
          reason: os.name);
    }
  });
}
