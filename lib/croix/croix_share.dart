import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as image_codec;

Uint8List pngToJpeg(Uint8List pngBytes, {int quality = 95}) {
  image_codec.Image? decodedImage;
  try {
    decodedImage = image_codec.decodeImage(pngBytes);
  } catch (_) {
    throw const FormatException('Unable to decode the cross image.');
  }
  if (decodedImage == null) {
    throw const FormatException('Unable to decode the cross image.');
  }

  return Uint8List.fromList(
    image_codec.encodeJpg(decodedImage, quality: quality),
  );
}

Future<Uint8List> encodePosterJpeg(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('The poster could not be captured.');
  return pngToJpeg(Uint8List.sublistView(data));
}
