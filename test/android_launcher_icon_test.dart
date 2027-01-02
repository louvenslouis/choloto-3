@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_launcher_icons/utils.dart' show createResizedImage;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:xml/xml.dart';

void main() {
  test('Android launchers use the CHOLOTO artwork at every density', () {
    const main = 'android/app/src/main';
    final manifest =
        XmlDocument.parse(File('$main/AndroidManifest.xml').readAsStringSync());
    expect(
        manifest
            .findAllElements('application')
            .single
            .getAttribute('android:icon'),
        '@mipmap/ic_launcher');
    final adaptive = XmlDocument.parse(
        File('$main/res/mipmap-anydpi-v26/ic_launcher.xml').readAsStringSync());
    expect(
        adaptive
            .findAllElements('inset')
            .single
            .getAttribute('android:drawable'),
        '@drawable/choloto_mark');

    final logo = image.decodePng(
        File('assets/images/app_launcher_icon.png').readAsBytesSync())!;
    void check(String path, int size) {
      final icon =
          image.decodePng(File('$main/res/$path.png').readAsBytesSync())!;
      expect([icon.width, icon.height], [size, size], reason: path);
      expect(icon.getBytes(),
          orderedEquals(createResizedImage(size, logo).getBytes()),
          reason: path);
    }

    for (final density in const {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    }.entries) {
      check('mipmap-${density.key}/ic_launcher', density.value);
    }
    check('drawable-xxxhdpi/choloto_mark', 432);
  });
}
