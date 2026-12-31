import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '/croix/croix_share.dart'
    if (dart.library.js_interop) 'poster_jpeg_web.dart';
import '/croix/croix_share_platform.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/internationalization.dart';
import 'choloto_loader.dart';

class PosterShareButton extends StatelessWidget {
  const PosterShareButton(
      {super.key, required this.tooltip, required this.onPressed});

  final String tooltip;

  final Future<void> Function(BuildContext context) onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = theme.designToken;
    final strings = FFLocalizations.of(context);
    return Tooltip(
      message: tooltip,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 180),
        child: FFButtonWidget(
          text: strings.getText('croix_share_image'),
          loadingIndicator: const CholotoLoader(width: 48, onPrimary: true),
          icon: Icon(Icons.ios_share_rounded, size: 20, color: theme.onPrimary),
          options: FFButtonOptions(
            padding: EdgeInsets.symmetric(
                horizontal: tokens.spacing.lg, vertical: tokens.spacing.sm),
            borderRadius: BorderRadius.circular(tokens.radius.full),
            color: theme.primary,
            textStyle: tokens.vip.typography.action
                .copyWith(color: theme.onPrimary, fontSize: 15),
            maxLines: 2,
            elevation: 0,
          ),
          onPressed: () => onPressed(context),
        ),
      ),
    );
  }
}

/// Captures only the artwork and adds the CHOLOTO signature below the image.
Future<Uint8List> captureSignedPosterJpeg(
  BuildContext context,
  RenderRepaintBoundary boundary, {
  ({String title, String subtitle})? footerMessage,
}) async {
  const pixelRatio = 3.0;
  final theme = FlutterFlowTheme.of(context);
  final domain = FFLocalizations.of(context).getText('croix_share_domain');
  final poster = await boundary.toImage(pixelRatio: pixelRatio);
  try {
    final image =
        _signedPoster(poster, pixelRatio, theme, domain, footerMessage);
    try {
      return await encodePosterJpeg(image);
    } finally {
      image.dispose();
    }
  } finally {
    poster.dispose();
  }
}

ui.Image _signedPoster(
    ui.Image poster,
    double pixelRatio,
    FlutterFlowTheme theme,
    String domain,
    ({String title, String subtitle})? message) {
  final tokens = theme.designToken;
  final width = poster.width / pixelRatio;
  final padding = tokens.spacing.sm + tokens.spacing.xs;
  final signature = TextPainter(
    text: TextSpan(
      children: [
        if (message != null) ...[
          TextSpan(
            text: '${message.title}\n',
            style: tokens.vip.typography.posterTitle(compact: false),
          ),
          TextSpan(
            text: '${message.subtitle}\n',
            style: theme.bodyMedium
                .copyWith(color: theme.primaryText, height: 1.5),
          ),
        ],
        TextSpan(
          text: domain,
          style: tokens.vip.typography
              .category(compact: true)
              .copyWith(color: tokens.vip.goldLight),
        ),
      ],
    ),
    textDirection: ui.TextDirection.ltr,
    textAlign: TextAlign.center,
  );
  try {
    // Preserve the specified line breaks even when exporting a narrow card.
    signature.layout(maxWidth: message == null ? width : double.infinity);
    final scale = message == null
        ? 1.0
        : (width / (signature.width + 2 * padding)).clamp(0.0, 1.0);
    final footerHeight =
        ((signature.height * scale + padding * 2) * pixelRatio).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawColor(tokens.background.home, BlendMode.src)
      ..drawImage(poster, Offset.zero, Paint())
      ..scale(pixelRatio)
      ..translate((width - signature.width * scale) / 2,
          poster.height / pixelRatio + padding)
      ..scale(scale);
    signature.paint(canvas, Offset.zero);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(poster.width, poster.height + footerHeight);
    } finally {
      picture.dispose();
    }
  } finally {
    signature.dispose();
  }
}

SnackBar posterDownloadNotice(BuildContext context, Uri link) {
  final strings = FFLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  return SnackBar(
    content: Text(strings.getText('croixsharedownload')),
    action: SnackBarAction(
      label: strings.getText('poster_copy_link'),
      onPressed: () async {
        try {
          await Clipboard.setData(ClipboardData(text: link.toString()));
        } catch (_) {
          if (messenger.mounted) {
            messenger.showSnackBar(
                SnackBar(content: SelectableText(link.toString())));
          }
        }
      },
    ),
  );
}

/// Calls the platform share API immediately when the JPEG has been prepared.
Future<bool> sharePosterJpeg(
  BuildContext shareContext,
  Uint8List jpegBytes, {
  required String fileName,
  required String subject,
  Uri? link,
  required bool Function() isCurrent,
}) {
  final box = shareContext.findRenderObject() as RenderBox;
  final viewport = Offset.zero & MediaQuery.sizeOf(shareContext);
  final anchor =
      (box.localToGlobal(Offset.zero) & box.size).intersect(viewport);
  return deliverPreparedCroixJpeg(
    jpegBytes,
    fileName: fileName,
    subject: subject,
    link: link?.toString(),
    sharePositionOrigin: anchor.isEmpty
        ? Rect.fromCenter(center: viewport.center, width: 1, height: 1)
        : anchor,
    isCurrent: isCurrent,
  );
}
