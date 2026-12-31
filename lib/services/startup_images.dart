import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Public artwork shared by the launch screen, sign-in and home.
abstract final class StartupImages {
  static const _home = 'assets/images/home';
  // This file has no density variants. Start reading it immediately, even
  // before AssetManifest is available. Keep the URL in web/index.html in sync.
  static const logo = ExactAssetImage('$_home/choloto_logo_6fe56e8ae3.webp');
  static const drum = '$_home/lottery_drum.webp';
  static const medal = '$_home/vip_amethyst_medal.webp';
  static const ticket = '$_home/draw_ticket.webp';
  static const cross = '$_home/lucky_cross_92a4b3f1ba.webp';

  // Use the same decode size for warm-up and paint, including after layout.
  // Each pair is the largest display width and the source width in pixels.
  static const _artSizes = {
    drum: (312, 864),
    medal: (380, 1189),
    ticket: (200, 672),
    cross: (200, 672),
  };

  static ResizeImage? artwork(String asset, double pixelRatio) {
    final sizes = _artSizes[asset];
    if (sizes == null) return null;
    return ResizeImage(AssetImage(asset),
        width: math.min((sizes.$1 * pixelRatio).ceil(), sizes.$2));
  }

  static ResizeImage headerLogo(double pixelRatio) =>
      ResizeImage(logo, width: math.min((48 * pixelRatio).ceil(), 1024));

  static Future<void> preload(ImageConfiguration configuration) async {
    final ratio = configuration.devicePixelRatio ?? 1;
    // Serial decoding leaves capacity for the route the user actually opens.
    for (final image in <ImageProvider>[
      logo,
      headerLogo(ratio),
      artwork(drum, ratio)!,
      artwork(medal, ratio)!,
      const AssetImage('$_home/sapphire.webp'),
      const AssetImage('$_home/amethyst.webp'),
      const AssetImage('$_home/brushed_gold.webp'),
      artwork(ticket, ratio)!,
      artwork(cross, ratio)!,
      for (final name in ['video', 'saints', 'tchala', 'history'])
        AssetImage('$_home/shortcut_$name.webp'),
      const AssetImage('$_home/draw_result_ball.webp'),
    ]) {
      // This runs before runApp, so no widget context is available yet.
      final stream = image.resolve(configuration);
      final loaded = Completer<void>();
      late final ImageStreamListener listener;
      void finish() {
        stream.removeListener(listener);
        loaded.complete();
      }

      listener = ImageStreamListener((info, _) {
        info.dispose();
        finish();
      }, onError: (Object error, StackTrace? stack) => finish());
      stream.addListener(listener);
      await loaded.future;
    }
  }
}
