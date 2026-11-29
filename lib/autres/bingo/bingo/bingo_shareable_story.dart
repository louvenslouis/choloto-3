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
import 'bingo_story_action.dart';
import 'bingo_widget.dart';

class BingoShareableStory extends StatefulWidget {
  const BingoShareableStory({
    super.key,
    required this.result,
    this.active = true,
    this.showWinBanner = false,
    this.navigationBehind = false,
    this.onSharingChanged,
    this.layoutBuilder,
  });

  final DataStackStruct? result;
  final bool active;
  final bool showWinBanner;
  final bool navigationBehind;
  final ValueChanged<bool>? onSharingChanged;

  final Widget Function(Widget poster, Widget shareButton)? layoutBuilder;

  BingoShareableStory withLayout(Widget Function(Widget, Widget) builder) =>
      BingoShareableStory(
        key: key,
        result: result,
        active: active,
        showWinBanner: showWinBanner,
        navigationBehind: navigationBehind,
        onSharingChanged: onSharingChanged,
        layoutBuilder: builder,
      );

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
      widget.showWinBanner,
      FFLocalizations.of(context).languageCode,
      MediaQuery.textScalerOf(context),
      result?.boul,
      result?.tirage,
      result?.periode,
      result?.valeur,
    );
    _setSignature(_visible ? signature : null);
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final artwork = Stack(fit: StackFit.expand, children: [
      const BingoBallBackdrop(animation: AlwaysStoppedAnimation(0)),
      if (result != null) BingoStoryResultTicket(entry: result),
    ]);
    final corners = BorderRadius.circular(tokens.radius.lg);
    if (widget.showWinBanner) {
      // Share the same static banner and ticket that the winner previews.
      return RepaintBoundary(
        key: _posterKey,
        child: ClipRRect(
            borderRadius: corners,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(gradient: tokens.home.membership),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacing.md,
                        vertical: tokens.spacing.sm),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.emoji_events_rounded,
                              color: theme.onPrimary, size: 22),
                          SizedBox(width: tokens.spacing.sm),
                          Flexible(
                              child: Text(
                                  FFLocalizations.of(context)
                                      .getText('bingo_poster_won'),
                                  textAlign: TextAlign.center,
                                  style: tokens.vip.typography
                                      .heading(18)
                                      .copyWith(color: theme.onPrimary))),
                        ]),
                  ),
                ),
                AspectRatio(aspectRatio: 1, child: artwork),
              ],
            )),
      );
    }
    return Stack(fit: StackFit.expand, children: [
      if (_visible && _jpeg == null && (_preparation != null || _sharing))
        ExcludeSemantics(
          child: IgnorePointer(
            child: RepaintBoundary(
              key: _posterKey,
              child: ClipRRect(borderRadius: corners, child: artwork),
            ),
          ),
        ),
      BingoWidget(
        embedded: true,
        result: result,
        active: _visible && !_sharing,
        navigationBehind: widget.navigationBehind,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final card = LayoutBuilder(builder: _buildCard);
    final poster = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: widget.showWinBanner
          ? card
          : AspectRatio(aspectRatio: 1, child: card),
    );
    final shareButton = Focus(
      canRequestFocus: false,
      onFocusChange: (focused) {
        if (focused) _prepareForShare();
      },
      child: MouseRegion(
        onEnter: (_) => _prepareForShare(),
        child: Listener(
          onPointerDown: (_) => _prepareForShare(),
          child: Tooltip(
            message: FFLocalizations.of(context).getText('bingo_share_title'),
            child: Builder(
                builder: (anchor) => BingoStoryAction(
                      key: const ValueKey('bingo-story-share'),
                      icon: Icons.ios_share_rounded,
                      label: FFLocalizations.of(context)
                          .getText('croix_share_image'),
                      onPressed: () => _share(anchor),
                    )),
          ),
        ),
      ),
    );
    final layout = widget.layoutBuilder;
    if (layout != null) return layout(poster, shareButton);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: poster),
          SizedBox(height: FlutterFlowTheme.of(context).designToken.spacing.sm),
          shareButton,
        ]),
      ),
    );
  }
}
