import 'dart:async';

import 'package:flutter/widgets.dart';

import 'interface_clip.dart'
    if (dart.library.js_interop) 'interface_clip_web.dart';

enum InterfaceCue { tab, card, ball, vip }

/// Own one reusable clip per cue for the lifetime of the app. Selection and
/// navigation never wait for a sound to load or for a platform response.
class InterfaceSounds extends StatefulWidget {
  const InterfaceSounds({
    super.key,
    required this.enabled,
    required this.child,
    this.createClip,
  });

  final bool enabled;
  final Widget child;
  final InterfaceClip Function(String asset)? createClip;

  static bool enabledOf(BuildContext context) =>
      context.findAncestorWidgetOfExactType<InterfaceSounds>()?.enabled ?? false;

  static void play(BuildContext context, InterfaceCue cue) {
    if (!TickerMode.valuesOf(context).enabled) return;
    context.findAncestorStateOfType<_InterfaceSoundsState>()?._play(cue);
  }

  @override
  State<InterfaceSounds> createState() => _InterfaceSoundsState();
}

class _InterfaceSoundsState extends State<InterfaceSounds> {
  final _clips = <InterfaceCue, InterfaceClip>{};
  Timer? _cooldown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _prepare();
    });
  }

  void _prepare() {
    for (final cue in InterfaceCue.values) {
      _clips.putIfAbsent(
          cue,
          () => (widget.createClip ??
              InterfaceClip.new)('audios/ui_${cue.name}.wav'));
    }
  }

  @override
  void didUpdateWidget(InterfaceSounds oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled == oldWidget.enabled) return;
    if (widget.enabled) {
      _prepare();
    } else {
      _release();
    }
  }

  void _play(InterfaceCue cue) {
    final binding = WidgetsBinding.instance;
    if (!widget.enabled ||
        (binding.lifecycleState != null &&
            binding.lifecycleState != AppLifecycleState.resumed)) {
      return;
    }
    if (_cooldown?.isActive ?? false) return;
    final clip = _clips[cue];
    if (clip == null || !clip.ready) return;
    _cooldown = Timer(const Duration(milliseconds: 85), () {});
    clip.play();
  }

  void _release() {
    _cooldown?.cancel();
    for (final clip in _clips.values) {
      clip.dispose();
    }
    _clips.clear();
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
