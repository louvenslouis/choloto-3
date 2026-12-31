import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '/components/choloto_loader.dart';
import '/components/draw_result_chip.dart';
import '/components/poster_share.dart';
import '/services/poster_tracking.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';

class DrawShareButton extends StatelessWidget {
  const DrawShareButton({
    super.key,
    required this.market,
    required this.drawId,
    required this.logo,
    required this.size,
    required this.period,
    required this.date,
    required this.numbers,
    this.logoNeedsBacking = false,
  });

  final String market;
  final String? drawId;
  final String logo;
  final double size;
  final String period;
  final DateTime? date;
  final List<String> numbers;
  final bool logoNeedsBacking;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final mark = Container(
      width: size,
      height: size,
      padding: logoNeedsBacking ? EdgeInsets.all(tokens.spacing.xs) : null,
      decoration: logoNeedsBacking
          ? BoxDecoration(
              color: tokens.home.mutedText,
              borderRadius: BorderRadius.circular(tokens.radius.sm),
            )
          : null,
      child: Image.asset(logo, fit: BoxFit.contain, excludeFromSemantics: true),
    );
    if (!numbers.any((n) => n.trim().isNotEmpty && n.trim() != '-')) {
      return mark;
    }
    return SizedBox.square(
      dimension: size,
      child: IconButton(
        tooltip: FFLocalizations.of(context).getText('draw_share_result'),
        padding: EdgeInsets.zero,
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => _DrawSharePreview(result: this),
        ),
        icon: Stack(children: [
          mark,
          Positioned(
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.primary,
                border: Border.all(color: theme.primaryBackground),
              ),
              child: SizedBox.square(
                dimension: 18,
                child:
                    Icon(Icons.share_rounded, size: 12, color: theme.onPrimary),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _DrawSharePreview extends StatefulWidget {
  const _DrawSharePreview({required this.result});
  final DrawShareButton result;

  @override
  State<_DrawSharePreview> createState() => _DrawSharePreviewState();
}

class _DrawSharePreviewState extends State<_DrawSharePreview> {
  final _poster = GlobalKey();
  Uint8List? _jpeg;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prepare();
    });
  }

  Future<void> _prepare() async {
    if (_failed) setState(() => _failed = false);
    try {
      Object? loadError;
      void rememberError(Object error, StackTrace? stack) => loadError = error;
      await Future.wait([
        precacheImage(AssetImage(widget.result.logo), context,
            onError: rememberError),
        precacheImage(DrawResultChip.ballImage, context,
            onError: rememberError),
      ]);
      if (!mounted) return;
      if (loadError != null) throw StateError('Draw artwork unavailable');
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          _poster.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final jpeg = await captureSignedPosterJpeg(context, boundary);
      if (mounted) setState(() => _jpeg = jpeg);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _share(BuildContext anchor) async {
    final result = widget.result;
    final strings = FFLocalizations.of(context);
    final route = ModalRoute.of(context);
    bool current() => mounted && route?.isCurrent == true;
    if (_failed) setState(() => _failed = false);
    try {
      final link = PosterTracking.instance
          .createLink(PosterSource.draw, publicationId: result.drawId);
      final downloaded = await sharePosterJpeg(anchor, _jpeg!,
          link: link,
          fileName:
              'choloto-tirage-${result.date?.millisecondsSinceEpoch ?? 'resultat'}.jpg',
          subject: [
            result.market,
            result.period,
            dateTimeFormat('yMMMd', result.date, locale: strings.languageCode)
          ].where((s) => s.isNotEmpty).join(' · '),
          isCurrent: current);
      if (mounted && current() && downloaded) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(posterDownloadNotice(context, link));
      }
    } catch (_) {
      if (mounted && current()) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    final result = widget.result;
    final details = [
      result.period,
      dateTimeFormat('yMMMd', result.date, locale: strings.languageCode)
    ].where((s) => s.isNotEmpty).join(' · ');
    return Dialog(
      backgroundColor: theme.secondaryBackground,
      insetPadding: EdgeInsets.all(tokens.spacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(tokens.spacing.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Align(alignment: Alignment.centerRight, child: CloseButton()),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                  key: _poster,
                  child: Container(
                    width: 360,
                    padding: EdgeInsets.all(tokens.spacing.lg),
                    decoration: BoxDecoration(gradient: tokens.home.hero),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 64,
                        height: 64,
                        padding: result.logoNeedsBacking
                            ? EdgeInsets.all(tokens.spacing.xs)
                            : null,
                        decoration: result.logoNeedsBacking
                            ? BoxDecoration(
                                color: tokens.home.mutedText,
                                borderRadius:
                                    BorderRadius.circular(tokens.radius.sm))
                            : null,
                        child: Image.asset(result.logo,
                            fit: BoxFit.contain, excludeFromSemantics: true),
                      ),
                      SizedBox(height: tokens.spacing.sm),
                      Text(result.market,
                          textAlign: TextAlign.center,
                          style: theme.headlineMedium),
                      if (details.isNotEmpty)
                        Text(details,
                            textAlign: TextAlign.center,
                            style: theme.bodyMedium
                                .copyWith(color: tokens.home.mutedText)),
                      SizedBox(height: tokens.spacing.lg),
                      Wrap(
                          alignment: WrapAlignment.center,
                          spacing: tokens.spacing.sm,
                          runSpacing: tokens.spacing.sm,
                          children: [
                            for (final n in result.numbers)
                              DrawResultChip.ball(value: n, size: 64),
                          ]),
                    ]),
                  ),
                )),
            SizedBox(height: tokens.spacing.md),
            if (_failed)
              Text(strings.getText('draw_share_error'),
                  textAlign: TextAlign.center),
            if (_failed && _jpeg == null)
              TextButton(
                  onPressed: _prepare,
                  child: Text(strings.getText('story_retry')))
            else if (_jpeg == null)
              const SizedBox(
                  height: kMinInteractiveDimension,
                  child: Center(child: CholotoLoader(width: 78)))
            else
              PosterShareButton(
                  tooltip: strings.getText('draw_share_result'),
                  onPressed: _share),
          ]),
        ),
      ),
    );
  }
}
