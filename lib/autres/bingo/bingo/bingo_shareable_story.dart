import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '/app_state.dart';
import '/autres/bingo/stackbingo/stackbingo_widget.dart';
import '/backend/schema/structs/data_stack_struct.dart';
import '/components/poster_share.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'bingo_ball_backdrop.dart';
import 'bingo_widget.dart';

class BingoShareableStory extends StatefulWidget {
  const BingoShareableStory({
    super.key,
    this.dataStack,
    this.active = true,
    this.navigationBehind = false,
    this.onSharingChanged,
  });

  final List<DataStackStruct>? dataStack;
  final bool active;
  final bool navigationBehind;
  final ValueChanged<bool>? onSharingChanged;

  @override
  State<BingoShareableStory> createState() => _BingoShareableStoryState();
}

class _BingoShareableStoryState extends State<BingoShareableStory> {
  final _posterKey = GlobalKey();
  int _front = 0;
  int _count = 0;
  bool _sharing = false;
  ModalRoute<dynamic>? _route;
  Object? _signature;
  int _revision = 0;
  Future<Uint8List?>? _preparation;
  Uint8List? _jpeg;
  final _recentWebPosters = <Object, Uint8List>{};

  Timer? _exportDelay;
  bool _canPrepareExport = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      // Let the live ticket enter before painting a second card for JPEG export.
      _exportDelay = Timer(const Duration(milliseconds: 500),
          () => setState(() => _canPrepareExport = true));
    }
  }

  @override
  void dispose() {
    _exportDelay?.cancel();
    super.dispose();
  }

  bool get _visible => mounted && widget.active && _route?.isCurrent != false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    if (!_visible) _setSignature(null);
  }

  void _setSignature(Object? signature) {
    if (_signature == signature) return;
    _signature = signature;
    _revision++;
    _jpeg = _recentWebPosters[signature];
    _preparation = null;
  }

  Future<Uint8List?> _prepare() => _preparation ??= _capture(_revision);

  Future<Uint8List?> _capture(int revision) async {
    try {
      await Future.wait([
        BingoBallBackdrop.preload(context),
        if (_count > 0)
          precacheImage(
              const AssetImage('assets/images/bingo/story_ticket.webp'),
              context),
      ]);
      if (!_visible || revision != _revision) return null;
      final binding = WidgetsBinding.instance;
      final painted = binding.endOfFrame;
      binding.scheduleFrame();
      await painted;
      if (!_visible || revision != _revision) return null;
      final boundary = _posterKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null || !mounted) return null;
      final strings = FFLocalizations.of(context);
      final bytes =
          await captureSignedPosterJpeg(context, boundary, footerMessage: (
        title: strings.getText('bingo_poster_slogan'),
        subtitle: strings.getText('bingo_poster_invitation'),
      ));
      if (!_visible || revision != _revision) return null;
      if (kIsWeb) {
        // Auto-rotation revisits these same tickets every few seconds.
        _recentWebPosters[_signature!] = bytes;
        if (_recentWebPosters.length > 4) {
          _recentWebPosters.remove(_recentWebPosters.keys.first);
        }
      }
      return _jpeg = bytes;
    } catch (error) {
      debugPrint('Bingo poster preparation failed: $error');
      return null;
    } finally {
      if (revision == _revision) _preparation = null;
    }
  }

  Future<void> _share(BuildContext anchor) async {
    if (_sharing || !_visible || _signature == null) return;
    final revision = _revision;
    final strings = FFLocalizations.of(context);
    bool current() => _visible && anchor.mounted && revision == _revision;
    setState(() => _sharing = true);
    widget.onSharingChanged?.call(true);
    try {
      // A warm Web JPEG can open the sheet within the original tap.
      final bytes = _jpeg ?? await _prepare();
      if (!current() || !anchor.mounted) return;
      if (bytes == null) throw StateError('Bingo poster unavailable');
      final downloaded = await sharePosterJpeg(anchor, bytes,
          fileName: 'bingo.jpg',
          subject: strings.getText('bingo_share_title'),
          isCurrent: current);
      if (downloaded && current() && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(strings.getText('croixsharedownload'))));
      }
    } catch (error) {
      if (current() && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(strings.getText('bingo_share_error'))));
      }
    } finally {
      if (mounted) {
        setState(() => _sharing = false);
        widget.onSharingChanged?.call(false);
      }
    }
  }

  Widget _buildCard(
      BuildContext context, BoxConstraints bounds, List<DataStackStruct> data) {
    final depthCount = math.min(3, data.length);
    Object signature = (
      bounds.biggest,
      _front,
      _count,
      FFLocalizations.of(context).languageCode,
      MediaQuery.textScalerOf(context),
    );
    // Keep an immutable snapshot; historical entries can be edited in place.
    for (var depth = 0; depth < depthCount; depth++) {
      final d = data[(_front + depth) % _count];
      signature = (signature, d.boul, d.tirage, d.periode, d.valeur);
    }
    _setSignature(_visible ? signature : null);
    if (_canPrepareExport && _visible && _jpeg == null) {
      unawaited(_prepare());
    }
    return Stack(fit: StackFit.expand, children: [
      if (_visible && _jpeg == null && (_canPrepareExport || _sharing))
        ExcludeSemantics(
          child: IgnorePointer(
            child: RepaintBoundary(
              key: _posterKey,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                    FlutterFlowTheme.of(context).designToken.radius.lg),
                child: Stack(fit: StackFit.expand, children: [
                  const BingoBallBackdrop(animation: AlwaysStoppedAnimation(0)),
                  for (var depth = depthCount - 1; depth >= 0; depth--)
                    BingoTicketLayer(
                      entry: data[(_front + depth) % _count],
                      depth: depth,
                      total: _count,
                    ),
                ]),
              ),
            ),
          ),
        ),
      BingoWidget(
        embedded: true,
        dataStack: data,
        active: widget.active && !_sharing,
        navigationBehind: widget.navigationBehind,
        onResultChanged: (index) {
          _setSignature(null);
          setState(() => _front = index);
        },
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final data =
        widget.dataStack ?? context.watch<FFAppState>().bingo.dataStack;
    if (data.length != _count) {
      _front = 0;
      _count = data.length;
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400, maxHeight: 400),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                    builder: (context, bounds) =>
                        _buildCard(context, bounds, data)),
              ),
            ),
          ),
          SizedBox(height: FlutterFlowTheme.of(context).designToken.spacing.sm),
          PosterShareButton(
            key: const ValueKey('bingo-story-share'),
            tooltip: FFLocalizations.of(context).getText('bingo_share_title'),
            onPressed: _share,
          ),
        ]),
      ),
    );
  }
}
