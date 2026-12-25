import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import '/vip/vip_audio.dart';

/// Keep one audio session while the same controls move above the viewport.
class VipAudioBar extends StatefulWidget {
  const VipAudioBar(this.audio, {super.key});
  final VipAudioController audio;
  @override
  State<VipAudioBar> createState() => _VipAudioBarState();
}

class _VipAudioBarState extends State<VipAudioBar> {
  final _portal = OverlayPortalController();
  final _anchor = GlobalKey();
  ScrollPosition? _scroll;
  Rect? _pinned;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    widget.audio.addListener(_schedule);
  }

  @override
  void didUpdateWidget(VipAudioBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio) {
      oldWidget.audio.removeListener(_schedule);
      widget.audio.addListener(_schedule);
      _schedule();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(context);
    _scroll?.removeListener(_schedule);
    _scroll = Scrollable.maybeOf(context)?.position;
    _scroll?.addListener(_schedule);
    _schedule();
  }

  void _schedule() {
    if (_pending || (!widget.audio.playing && _pinned == null)) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (!mounted) return;
      final box = _anchor.currentContext?.findRenderObject();
      Rect? next;
      if (box is RenderBox &&
          box.attached &&
          box.hasSize &&
          widget.audio.playing) {
        final RenderObject? viewport = RenderAbstractViewport.maybeOf(box);
        if (viewport is RenderBox && viewport.hasSize) {
          final overlay = Overlay.of(context).context.findRenderObject();
          final top = viewport.localToGlobal(Offset.zero, ancestor: overlay).dy;
          final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
          if (origin.dy < top && origin.dy.isFinite) {
            next =
                Rect.fromLTWH(origin.dx, top, box.size.width, box.size.height);
          }
        }
      }
      if (next == _pinned) return;
      setState(() => _pinned = next);
      if (next == null) {
        _portal.hide();
      } else {
        _portal.show();
      }
    });
  }

  @override
  void dispose() {
    _scroll?.removeListener(_schedule);
    widget.audio.removeListener(_schedule);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Positioned.fromRect(
          rect: _pinned!,
          child: Material(
              type: MaterialType.transparency,
              child: _Controls(widget.audio,
                  key: const ValueKey('vip-audio-pinned'))),
        ),
        child: IgnorePointer(
            ignoring: _pinned != null,
            child: Opacity(
              key: _anchor,
              opacity: _pinned == null ? 1 : 0,
              child: _Controls(widget.audio),
            )),
      );
}

String _time(int ms) =>
    '${ms ~/ 60000}:${(ms ~/ 1000 % 60).toString().padLeft(2, "0")}';

class _Controls extends StatelessWidget {
  const _Controls(this.audio, {super.key});
  final VipAudioController audio;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final t = theme.designToken;
    final vip = t.vip;
    final sp = t.spacing;
    final tr = FFLocalizations.of(context).getVariableText;
    final listen = tr(frText: 'Écouter', enText: 'Listen', crText: 'Koute');
    final pause = tr(frText: 'Pause', enText: 'Pause', crText: 'Poz');
    final retry =
        tr(frText: 'Réessayer', enText: 'Retry', crText: 'Eseye ankò');
    final back = tr(
        frText: 'Reculer de 10 secondes',
        enText: 'Back 10 seconds',
        crText: 'Fè bak 10 segonn');
    final seek = tr(
        frText: 'Position de lecture',
        enText: 'Playback position',
        crText: 'Pozisyon lekti a');
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    return ListenableBuilder(
        listenable: audio,
        builder: (context, _) {
          if (audio.expired) return const SizedBox.shrink();
          final label = audio.error
              ? retry
              : audio.playing || audio.loading
                  ? pause
                  : listen;
          final active =
              !audio.error && (audio.playing || audio.positionMs > 0);
          final duration = audio.info.lengthMs;
          final progress = audio.positionMs / duration;
          final time = _time(duration);
          final position = _time(audio.positionMs);
          final button = SizedBox.square(
              dimension: kMinInteractiveDimension,
              child: Center(
                  child: Container(
                      height: sp.xl + sp.sm,
                      width: sp.xl + sp.sm,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle, gradient: vip.medallion),
                      child: audio.loading
                          ? Padding(
                              padding: EdgeInsets.all(sp.sm),
                              child: CircularProgressIndicator(
                                  color: theme.onPrimary, strokeWidth: 2))
                          : Icon(
                              audio.error
                                  ? Icons.refresh_rounded
                                  : audio.playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                              size: 29,
                              color: theme.onPrimary))));
          return DecoratedBox(
              key: const ValueKey('vip-audio-bar'),
              decoration: BoxDecoration(
                gradient: vip.posterVelvet(FFVipJewel.amethyst),
                border: Border.all(color: vip.illustrationBorder),
                borderRadius: BorderRadius.circular(t.radius.md),
              ),
              child: Padding(
                  padding: EdgeInsets.fromLTRB(sp.xs, sp.xs, sp.md, sp.xs),
                  child: LayoutBuilder(builder: (context, bounds) {
                    final compact = bounds.maxWidth / scale < 248;
                    final wave = SizedBox(
                        height: kMinInteractiveDimension,
                        child: Center(
                            child: SizedBox(
                                height: sp.lg,
                                width: double.infinity,
                                child: CustomPaint(
                                    painter: _VoiceWave(
                                        audio.info.peaks,
                                        progress,
                                        vip.champagne,
                                        t.home.amethystGlow
                                            .withValues(alpha: .78))))));
                    final stamp = Text(
                        active && !compact ? '$position / $time' : time,
                        style: vip.typography.supporting.copyWith(
                            color: vip.goldLight,
                            fontFeatures: const [
                              FontFeature.tabularFigures()
                            ]));
                    Widget tappable(Widget child) => Semantics(
                        button: true,
                        label: label,
                        excludeSemantics: true,
                        onTap: audio.toggle,
                        child: GestureDetector(
                            key: const ValueKey('vip-audio-toggle'),
                            behavior: HitTestBehavior.opaque,
                            onTap: audio.toggle,
                            child: FocusableActionDetector(actions: {
                              ActivateIntent:
                                  CallbackAction<ActivateIntent>(onInvoke: (_) {
                                audio.toggle();
                                return null;
                              })
                            }, child: child)));
                    if (!active) {
                      return tappable(Row(children: [
                        button,
                        SizedBox(width: sp.sm),
                        if (compact || audio.error)
                          Expanded(
                              child: Text(label,
                                  style: vip.typography.action.copyWith(
                                      fontSize: 15, color: theme.primaryText)))
                        else ...[
                          Text(label,
                              style: vip.typography.action.copyWith(
                                  fontSize: 15, color: theme.primaryText)),
                          SizedBox(width: sp.md),
                          Expanded(child: wave),
                        ],
                        SizedBox(width: sp.md),
                        stamp,
                      ]));
                    }
                    return Row(children: [
                      tappable(button),
                      IconButton(
                          onPressed: () => audio.seek(audio.positionMs - 10000),
                          tooltip: back,
                          icon: Icon(Icons.replay_10_rounded,
                              color: theme.primaryText, size: 25)),
                      SizedBox(width: sp.xs),
                      Expanded(
                          child: Semantics(
                              label: seek,
                              value: '$position / $time',
                              increasedValue:
                                  '${_time((audio.positionMs + 10000).clamp(0, duration - 1))} / $time',
                              decreasedValue:
                                  '${_time((audio.positionMs - 10000).clamp(0, duration - 1))} / $time',
                              onIncrease: () =>
                                  audio.seek(audio.positionMs + 10000),
                              onDecrease: () =>
                                  audio.seek(audio.positionMs - 10000),
                              child: LayoutBuilder(builder: (context, size) {
                                void jump(Offset point) => audio.seek(
                                    (duration * point.dx / size.maxWidth)
                                        .round());
                                return GestureDetector(
                                    key: const ValueKey('vip-audio-seek'),
                                    behavior: HitTestBehavior.opaque,
                                    onTapUp: (event) =>
                                        jump(event.localPosition),
                                    onHorizontalDragEnd: (event) =>
                                        jump(event.localPosition),
                                    child: wave);
                              }))),
                      SizedBox(width: sp.md),
                      stamp,
                    ]);
                  })));
        });
  }
}

class _VoiceWave extends CustomPainter {
  const _VoiceWave(this.peaks, this.progress, this.elapsed, this.rest);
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
  bool shouldRepaint(_VoiceWave old) =>
      old.progress != progress ||
      old.peaks != peaks ||
      old.elapsed != elapsed ||
      old.rest != rest;
}

/// Keep the card mounted as a cue changes, including the historical animations.
Widget vipAudioHighlight(VipAudioController? audio, String section, Widget card,
    {bool icon = false}) {
  if (audio == null) return card;
  return ValueListenableBuilder<String?>(
      valueListenable: audio.section,
      child: card,
      builder: (context, current, child) {
        final t = FlutterFlowTheme.of(context).designToken;
        return Stack(fit: StackFit.passthrough, children: [
          child!,
          if (current == section)
            Positioned.fill(
                child: IgnorePointer(
                    child: DecoratedBox(
              key: ValueKey('vip-speaking-$section'),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(t.radius.md),
                  border: Border.all(width: 2, color: t.vip.champagne)),
              child: icon
                  ? Padding(
                      padding: EdgeInsets.all(t.spacing.sm + t.spacing.xs),
                      child: Align(
                          alignment: Alignment.topRight,
                          child: Icon(Icons.graphic_eq_rounded,
                              color: t.vip.goldLight, size: 20)))
                  : null,
            ))),
        ]);
      });
}
