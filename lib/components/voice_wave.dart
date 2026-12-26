import 'package:flutter/material.dart';

class VoiceWave extends CustomPainter {
  const VoiceWave(this.peaks, this.progress, this.elapsed, this.rest);
  final List<int> peaks;
  final double progress;
  final Color elapsed, rest;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final n = (size.width / 4.6).floor();
    for (int i = 0; i < n; i++) {
      final fraction = (i + .5) / n;
      final x = fraction * size.width;
      final amplitude = .8 +
          peaks[(fraction * peaks.length).floor()] / 255 * size.height * .44;
      paint.color = fraction < progress ? elapsed : rest;
      canvas.drawLine(Offset(x, size.height / 2 - amplitude),
          Offset(x, size.height / 2 + amplitude), paint);
    }
    if (progress > 0 && n > 6) {
      paint.color = elapsed;
      canvas.drawCircle(
          Offset(size.width * progress, size.height / 2), 4.2, paint);
    }
  }

  @override
  bool shouldRepaint(VoiceWave old) =>
      old.progress != progress ||
      old.peaks != peaks ||
      old.elapsed != elapsed ||
      old.rest != rest;
}
