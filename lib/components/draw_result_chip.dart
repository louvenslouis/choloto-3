import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/services/interface_sounds.dart';

/// Numbered artwork shared by the draw results and the gold-chip surfaces.
class DrawResultChip extends StatelessWidget {
  const DrawResultChip({super.key, required this.value, required this.size})
      : _ball = false;

  const DrawResultChip.ball(
      {super.key, required this.value, required this.size})
      : _ball = true;

  static const ballImage =
      AssetImage('assets/images/home/draw_result_ball.webp');
  static final _ballDigits = RegExp(r'^[0-9]{2,3}$');

  final String value;
  final double size;
  final bool _ball;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final text = Text(value,
        style: theme.titleLarge.override(
          color: theme.onPrimary,
          fontSize: size * (_ball ? .47 : .43),
          letterSpacing: -.45,
          fontWeight: FontWeight.w900,
          lineHeight: 1,
        ));
    final number = Padding(
      padding: _ball
          ? EdgeInsets.symmetric(horizontal: size * .14, vertical: size * .16)
          : EdgeInsets.fromLTRB(
              size * .095, size * .10, size * .095, size * .14),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: _ball && _ballDigits.hasMatch(value)
              ? _SphericalPrint(child: text)
              : text,
        ),
      ),
    );
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: _ball
            ? Stack(fit: StackFit.expand, children: [
                DecoratedBox(
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [theme.designToken.shadow.ball(size)]),
                    child: const Image(
                        image: ballImage, excludeFromSemantics: true)),
                number,
              ])
            : CustomPaint(
                painter: _ResultChipPainter(
                    theme.designToken.vip.goldLight,
                    theme.warning,
                    theme.designToken.home.membership.colors.first,
                    theme.onPrimary),
                child: number,
              ),
      ),
    );
  }
}

class ElasticDrawBall extends StatefulWidget {
  const ElasticDrawBall({super.key, required this.value, required this.size});

  final String value;
  final double size;

  @override
  State<ElasticDrawBall> createState() => _ElasticDrawBallState();
}

class _ElasticDrawBallState extends State<ElasticDrawBall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hop;

  @override
  void initState() {
    super.initState();
    _hop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  bool get _motionEnabled =>
      !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_motionEnabled && _hop.isAnimating) _hop.reset();
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ball = DrawResultChip.ball(value: widget.value, size: widget.size);
    if (widget.value == '-' || !_motionEnabled) return ball;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {
        if (_hop.isAnimating) return;
        InterfaceSounds.play(context, InterfaceCue.ball);
        _hop.forward(from: 0);
      },
      child: AnimatedBuilder(
        animation: _hop,
        child: ball,
        builder: (context, child) {
          final t = _hop.value;
          final spring = math.sin(5 * math.pi * t) * (1 - t) * (1 - t);
          final stretch = 1 - .32 * spring;
          final lift = widget.size * .32 * math.max(0.0, -spring);
          return Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1 / stretch, stretch, 1)
                ..setTranslationRaw(0, -lift, 0),
              transformHitTests: false,
              child: child);
        },
      ),
    );
  }
}

/// Keeps the number in a single accessible text run. At paint time each digit
/// follows the tangent of the sphere at its actual position in that run.
class _SphericalPrint extends SingleChildRenderObjectWidget {
  const _SphericalPrint({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSphericalPrint();
}

class _RenderSphericalPrint extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {
    final text = child;
    if (text is! RenderParagraph || text.needsCompositing || size.isEmpty) {
      super.paint(context, offset);
      return;
    }
    final length = text.text.toPlainText().length;
    for (var i = 0; i < length; i++) {
      final boxes = text.getBoxesForSelection(
          TextSelection(baseOffset: i, extentOffset: i + 1));
      if (boxes.isEmpty) continue;
      final glyph = boxes.first.toRect();
      final x = 2 * glyph.center.dx / size.width - 1;
      final recede = x * x;
      final center = glyph.center;
      final canvas = context.canvas;
      canvas.save();
      canvas.translate(offset.dx + center.dx - x * size.width * .024,
          offset.dy + center.dy + (recede - .2) * size.height * .18);
      canvas.rotate(.16 * x);
      canvas.scale(1 - .22 * recede, 1 - .09 * recede);
      canvas.translate(-center.dx, -center.dy);
      canvas.clipRect(Rect.fromLTRB(glyph.left, 0, glyph.right, size.height),
          doAntiAlias: false);
      context.paintChild(text, Offset.zero);
      canvas.restore();
    }
  }
}

/// The chip's edge inserts continue onto its visible lower bevel.
class _ResultChipPainter extends CustomPainter {
  const _ResultChipPainter(this.light, this.gold, this.brass, this.ink);

  final Color light;
  final Color gold;
  final Color brass;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final paint = Paint();
    const rim = Rect.fromLTWH(2, 1.5, 96, 92);
    const hub = Rect.fromLTWH(13, 11.5, 74, 72);
    final bronze = Color.lerp(brass, ink, .52)!;
    final edge = rim.shift(const Offset(0, 3.5));
    canvas.drawOval(
        edge.shift(const Offset(0, 2)),
        paint
          ..color = ink.withValues(alpha: .48)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8));
    paint.maskFilter = null;
    canvas.drawOval(
        edge,
        paint
          ..color = light
          ..shader = LinearGradient(
            colors: [bronze, brass, bronze, brass, bronze],
          ).createShader(edge));
    canvas.drawOval(
        rim,
        paint
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [light, gold, brass, gold],
            stops: const [0, .28, .76, 1],
          ).createShader(rim));
    // The darker inserts are cut broad, like the wedges in the home artwork.
    paint.shader = null;
    for (var i = 0; i < 10; i++) {
      final angle = (i + .27) * math.pi / 5;
      final wedge = Path()
        ..arcTo(rim, angle, .25, true)
        ..arcTo(hub, angle + .25, -.25, false)
        ..close();
      canvas.drawPath(
          wedge,
          paint
            ..color = Color.lerp(
                brass, bronze, .15 + .27 * (1 + math.sin(angle)) / 2)!);
    }
    canvas.drawOval(hub.inflate(.65), paint..color = bronze);
    canvas.drawOval(
        hub,
        paint
          ..shader = RadialGradient(
            center: const Alignment(-.44, -.65),
            radius: 1.25,
            colors: [light, gold, brass],
            stops: const [0, .57, 1],
          ).createShader(hub));
    canvas.drawArc(
        rim.deflate(.7),
        3.25,
        2.75,
        false,
        paint
          ..shader = null
          ..color = light
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ResultChipPainter old) =>
      old.light != light ||
      old.gold != gold ||
      old.brass != brass ||
      old.ink != ink;
}
