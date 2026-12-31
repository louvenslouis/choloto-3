import 'dart:convert';

import 'package:choloto/services/startup_images.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A self-contained bundle lets the browser test exercise Flutter's decoder
// even when its test server does not serve the application's built assets.
class _ArtworkBundle extends CachingAssetBundle {
  final manifest =
      const StandardMessageCodec().encodeMessage(<String, Object>{})!;
  final pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAFUlEQVR4nGNMqej5z8DAwMAEIkAYACSAAmu4Hy7pAAAAAElFTkSuQmCC',
  );

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') return manifest;
    if (key == 'AssetManifest.bin.json') {
      final encoded = base64Encode(Uint8List.sublistView(manifest));
      return ByteData.sublistView(utf8.encode(jsonEncode(encoded)));
    }
    return ByteData.sublistView(pixel);
  }
}

void main() {
  test('the logo can start loading without waiting for the asset manifest', () {
    final configuration = ImageConfiguration(bundle: _ArtworkBundle());
    AssetBundleImageKey? resolved;
    StartupImages.logo.obtainKey(configuration).then((key) => resolved = key);
    expect(resolved?.name, StartupImages.logo.assetName);
  });

  testWidgets('launch artwork is decoded and reusable on the first frame',
      (tester) async {
    final bundle = kIsWeb ? _ArtworkBundle() : rootBundle;
    final configuration =
        ImageConfiguration(bundle: bundle, devicePixelRatio: 2);
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    await tester.runAsync(() => StartupImages.preload(configuration));

    final providers = <ImageProvider>[
      StartupImages.logo,
      StartupImages.headerLogo(2),
      for (final asset in [
        StartupImages.drum,
        StartupImages.medal,
        StartupImages.cross,
        StartupImages.ticket,
      ])
        StartupImages.artwork(asset, 2)!,
      const AssetImage('assets/images/home/shortcut_saints.webp'),
      const AssetImage('assets/images/home/draw_result_ball.webp'),
    ];
    for (final provider in providers) {
      final key = await provider.obtainKey(configuration);
      final status = cache.statusForKey(key);
      expect(status.keepAlive, isTrue, reason: provider.toString());
      expect(status.live, isFalse, reason: 'Warm-up must release its listener');
    }

    bool? synchronous;
    await tester.pumpWidget(DefaultAssetBundle(
        bundle: bundle,
        child: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: Image(
            image: StartupImages.artwork(StartupImages.medal, 2)!,
            frameBuilder: (context, child, frame, wasSynchronous) {
              synchronous = wasSynchronous;
              return child;
            },
          ),
        )));
    expect(synchronous, isTrue);
  });
}
