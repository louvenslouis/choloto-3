import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:choloto/community/community_media_preparation.dart';
import 'package:choloto/support/support_audio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('story JPEG preserves aspect ratio without upscaling or metadata', () {
    final source = img.Image(width: 1600, height: 800);
    source.exif.imageIfd.orientation = 6;
    final encoded = prepareCommunityImage(img.encodeJpg(source));
    final photo = img.decodeJpg(encoded)!;
    expect((photo.width, photo.height), (640, 1280));
    expect(photo.exif.imageIfd.hasOrientation, isFalse);
    final small = img.Image(width: 128, height: 96);
    final preview = img.decodeJpg(prepareCommunityImage(img.encodePng(small)))!;
    expect((preview.width, preview.height), (128, 96));
    expect(() => prepareCommunityImage(Uint8List(4)), throwsFormatException);
  });

  test('detailed photos stay within the story budget', () {
    final random = Random(42);
    final pixels = Uint8List(1024 * 1024 * 3);
    for (var i = 0; i < pixels.length; i++) {
      pixels[i] = random.nextInt(256);
    }
    final original = img.encodePng(img.Image.fromBytes(
        width: 1024, height: 1024, bytes: pixels.buffer, numChannels: 3));
    final jpeg = prepareCommunityImage(original);
    final photo = img.decodeJpg(jpeg)!;
    expect(photo.width, photo.height);
    expect(photo.width, lessThan(1024));
    expect(jpeg.length, lessThanOrEqualTo(240000));
  });

  test('voice compression is lossless through the full thirty seconds', () {
    final pcm = Uint8List(maxSupportAudioBytes - 44);
    for (var i = 0; i < pcm.length; i += 2) {
      pcm[i] = i % 251;
      pcm[i + 1] = (i ~/ 500) % 32;
    }
    final wav = SupportAudio.fromPcm(pcm).bytes;
    final upload = compressCommunityVoice(wav)!;
    expect(upload.length, lessThan(wav.length));
    expect(GZipDecoder().decodeBytes(upload, verify: true), orderedEquals(wav));
    expect(compressCommunityVoice(Uint8List(8)), isNull);
  });
}
