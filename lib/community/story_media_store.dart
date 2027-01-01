import 'dart:typed_data';

import 'story_media_store_io.dart'
    if (dart.library.js_interop) 'story_media_store_web.dart' as platform;

/// Temporary ciphertext only. The caller controls access and expiry.
abstract interface class StoryMediaStore {
  factory StoryMediaStore({String? temporaryPath}) =
      platform.PlatformStoryMediaStore;

  Future<Uint8List?> read(String key);
  Future<void> write(String key, Uint8List data);
  Future<void> remove(String key);
  Future<List<String>> keys();

  // Use one safe path segment for both file names and browser cache keys.
  static final _pattern = RegExp(r'^[0-9]{1,16}-[a-f0-9]{64}-[a-f0-9]{64}$');
  static bool isKey(String value) => _pattern.hasMatch(value);
  static String checkedKey(String value) {
    if (!isKey(value)) throw ArgumentError('Invalid story media key');
    return value;
  }
}
