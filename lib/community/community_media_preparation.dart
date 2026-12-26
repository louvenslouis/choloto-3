import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart' show GZipEncoder;
import 'package:image/image.dart' as img;

import '/payments/proof_image.dart';

// Keep the story preview and every publish attempt on the same small JPEG.
Uint8List prepareCommunityImage(Uint8List bytes) {
  const budget = 240000;
  var picture = decodePrivateImage(bytes,
      maxSide: 1280, interpolation: img.Interpolation.average);
  for (final quality in [80, 70, 60]) {
    final jpeg =
        img.encodeJpg(picture, quality: quality, chroma: img.JpegChroma.yuv420);
    if (jpeg.length <= budget) return jpeg;
    // Reduce the pixel count of detailed photos without re-decoding a JPEG.
    final scale = .95 * math.sqrt(budget / jpeg.length);
    picture = img.copyResize(picture,
        width: math.max(1, (picture.width * scale).round()),
        height: math.max(1, (picture.height * scale).round()),
        interpolation: img.Interpolation.average);
  }
  throw const FormatException('image-size');
}

/// The original WAV remains playable offline and on older servers.
Uint8List? compressCommunityVoice(Uint8List wav) {
  final compressed = GZipEncoder().encode(wav, level: 1);
  if (compressed == null || compressed.length >= wav.length) return null;
  return Uint8List.fromList(compressed);
}
