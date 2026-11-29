import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '/autres/bingo/stackbingo/bingo_story_result_ticket.dart';
import '/backend/schema/structs/data_stack_struct.dart';
import '/components/poster_share.dart';
import '/croix/croix_share_platform.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';
import 'bingo_ball_backdrop.dart';
import 'bingo_widget.dart';

class BingoShareableStory extends StatefulWidget {
  const BingoShareableStory({
    super.key,
    required this.result,
    this.active = true,
    this.navigationBehind = false,
    this.onSharingChanged,
  });

  final DataStackStruct? result;
  final bool active;
  final bool navigationBehind;
  final ValueChanged<bool>? onSharingChanged;

  @override
  State<BingoShareableStory> createState() => _BingoShareableStoryState();
}

class _BingoShareableStoryState extends State<BingoShareableStory> {
  final _posterKey = GlobalKey();
  bool _sharing = false;
  ModalRoute<dynamic>? _route;
  Object? _signature;
  int _revision = 0;
  Future<Uint8List?>? _preparation;
  Uint8List? _jpeg;

  late final _warmOnIntent = needsPreparedShareFile;

  void _prepareForShare() {
    if (!_warmOnIntent ||
        !_visible ||
        _sharing ||
        _jpeg != null ||
        _preparation != null) {
      return;
    }
    setState(() {
      unawaited(_prepare());
    });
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
    _jpeg = null;
    _preparation = null;
  }

  Future<Uint8List?> _prepare() => _preparation ??= _capture(_revision);

  Future<Uint8List?> _capture(int revision) async {
    try {
      await Future.wait([
        BingoBallBackdrop.preload(context),
        if (widget.result != null)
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
      return _jpeg = bytes;
    } catch (error) {
      debugPrint('Bingo poster preparation failed: $error');
      return null;
    } finally {
      // Release the hidden export tree after success or failure.
      if (mounted && revision == _revision) setState(() => _preparation = null);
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

  Widget _buildCard(BuildContext context, BoxConstraints bounds) {
    final result = widget.result;
    // Compare values as historical results can be edited in place.
    final signature = (
      bounds.biggest,
      FFLocalizations.of(context).languageCode,
      MediaQuery.textScalerOf(context),
      result?.boul,
      result?.tirage,
      result?.periode,
      result?.valeur,
    );
    _setSignature(_visible ? signature : null);
    return Stack(fit: StackFit.expand, children: [
      if (_visible && _jpeg == null && (_preparation != null || _sharing))
        ExcludeSemantics(
          child: IgnorePointer(
            child: RepaintBoundary(
              key: _posterKey,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                    FlutterFlowTheme.of(context).designToken.radius.lg),
                child: Stack(fit: StackFit.expand, children: [
                  const BingoBallBackdrop(animation: AlwaysStoppedAnimation(0)),
                  if (result != null) BingoStoryResultTicket(entry: result),
                ]),
              ),
            ),
          ),
        ),
      BingoWidget(
        embedded: true,
        result: result,
        active: widget.active && !_sharing,
        navigationBehind: widget.navigationBehind,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400, maxHeight: 400),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(builder: _buildCard),
              ),
            ),
          ),
          SizedBox(height: FlutterFlowTheme.of(context).designToken.spacing.sm),
          Focus(
            canRequestFocus: false,
            onFocusChange: (focused) {
              if (focused) _prepareForShare();
            },
            child: MouseRegion(
              onEnter: (_) => _prepareForShare(),
              child: Listener(
                onPointerDown: (_) => _prepareForShare(),
                child: PosterShareButton(
                  key: const ValueKey('bingo-story-share'),
                  tooltip:
                      FFLocalizations.of(context).getText('bingo_share_title'),
                  onPressed: _share,
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
