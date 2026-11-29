import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:web/web.dart' as web;

/// Use the browser's asynchronous JPEG encoder. Decoding a PNG and encoding
/// the entire poster in Dart would block input and animation on the Web.
Future<Uint8List> encodePosterJpeg(ui.Image image) async {
  final data =
      await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  if (data == null) throw StateError('The poster could not be captured.');
  final canvas = web.HTMLCanvasElement()
    ..width = image.width
    ..height = image.height;
  try {
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    final pixels =
        data.buffer.asUint8ClampedList(data.offsetInBytes, data.lengthInBytes);
    ctx.putImageData(web.ImageData(pixels.toJS, image.width), 0, 0);
    final result = Completer<web.Blob?>();
    canvas.toBlob(((web.Blob? blob) => result.complete(blob)).toJS,
        'image/jpeg', .95.toJS);
    final jpeg = await result.future;
    if (jpeg == null || jpeg.type != 'image/jpeg') {
      throw StateError('The poster could not be encoded.');
    }
    return (await jpeg.arrayBuffer().toDart).toDart.asUint8List();
  } finally {
    canvas.width = 0;
    canvas.height = 0;
  }
}
