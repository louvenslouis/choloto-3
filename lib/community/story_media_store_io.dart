import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'story_media_store.dart';

final class PlatformStoryMediaStore implements StoryMediaStore {
  PlatformStoryMediaStore({String? temporaryPath}) : _path = temporaryPath;

  String? _path;
  Future<Directory> get _directory async {
    _path ??= (await getTemporaryDirectory()).path;
    return Directory('$_path/choloto-story-media-v1');
  }

  Future<File> _file(String key) async {
    StoryMediaStore.checkedKey(key);
    return File('${(await _directory).path}/$key');
  }

  @override
  Future<Uint8List?> read(String key) async {
    final file = await _file(key);
    try {
      return await file.readAsBytes();
    } on PathNotFoundException {
      return null;
    }
  }

  @override
  Future<void> write(String key, Uint8List data) async {
    final file = await _file(key);
    await file.parent.create(recursive: true);
    // Renaming a unique sibling publishes the whole file in one step.
    final pending = File('${file.path}.${const Uuid().v4()}.tmp');
    try {
      await pending.writeAsBytes(data);
      await pending.rename(file.path);
    } catch (_) {
      if (await pending.exists()) await pending.delete();
      rethrow;
    }
  }

  @override
  Future<void> remove(String key) async {
    final file = await _file(key);
    try {
      await file.delete();
    } on PathNotFoundException {
      // Another reader or the OS already removed it.
    }
  }

  @override
  Future<List<String>> keys() async {
    final directory = await _directory;
    if (!await directory.exists()) return [];
    return directory
        .list(followLinks: false)
        .where((entry) => entry is File)
        .map((file) => file.uri.pathSegments.last)
        .where(StoryMediaStore.isKey)
        .toList();
  }
}
