import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'story_media_store.dart';

final class PlatformStoryMediaStore implements StoryMediaStore {
  PlatformStoryMediaStore({String? temporaryPath});

  // These URLs are local identifiers. No fetch, Firebase URL or token is
  // stored alongside the bytes or passed to the public artwork worker.
  static final _prefix = '${web.window.location.origin}/__story_media__/';
  JSString _url(String key) =>
      '$_prefix${StoryMediaStore.checkedKey(key)}'.toJS;
  Future<web.Cache> get _cache =>
      web.window.caches.open('choloto-story-media-v1').toDart;

  @override
  Future<Uint8List?> read(String key) async {
    final response = await (await _cache).match(_url(key)).toDart;
    if (response == null) return null;
    return (await response.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Future<void> write(String key, Uint8List data) async {
    await (await _cache).put(_url(key), web.Response(data.toJS)).toDart;
  }

  @override
  Future<void> remove(String key) async {
    await (await _cache).delete(_url(key)).toDart;
  }

  @override
  Future<List<String>> keys() async {
    final entries = await (await _cache).keys().toDart;
    return entries.toDart
        .where((entry) => entry.url.startsWith(_prefix))
        .map((entry) => entry.url.substring(_prefix.length))
        .where(StoryMediaStore.isKey)
        .toList();
  }
}
