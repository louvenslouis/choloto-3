import 'dart:typed_data';

import 'package:choloto/community/story_media_store.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_io/io.dart';

void main() {
  late String? path;
  StoryMediaStore open() => StoryMediaStore(temporaryPath: path);
  final key = '1800000000000-${'a' * 64}-${'b' * 64}';
  final other = '1800000000001-${'a' * 64}-${'c' * 64}';

  setUp(() async {
    path = kIsWeb ? null : (await Directory.systemTemp.createTemp()).path;
  });

  tearDown(() async {
    if (kIsWeb) {
      await open().remove(key);
      await open().remove(other);
    } else {
      await Directory(path!).delete(recursive: true);
    }
  });

  test('ciphertext survives reopening and is removed independently', () async {
    final first = open();
    expect(await first.read(key), isNull);
    expect(await first.keys(), isEmpty);
    final data = Uint8List.fromList([0, 1, 255, 0]);
    await first.write(key, data);
    await first.write(other, Uint8List.sublistView(data, 1, 3));
    final next = open();
    expect(await next.keys(), unorderedEquals([key, other]));
    expect(await next.read(key), data);
    await next.remove(key);
    await next.remove(key);
    expect(await first.read(key), isNull);
    expect(await first.keys(), [other]);
    expect(await first.read(other), [1, 255]);
  });

  test('concurrent writers publish a complete file under a single key',
      () async {
    final left = Uint8List(100000);
    final right = Uint8List(200000)..fillRange(0, 200000, 255);
    await Future.wait([open().write(key, left), open().write(key, right)]);
    final store = open();
    final bytes = await store.read(key);
    expect(bytes, anyOf(equals(left), equals(right)));
    expect(await store.keys(), [key]);
  });

  test('rejects paths and URLs outside the private namespace', () async {
    final store = open();
    for (final invalid in ['../$key', '$key/..', '/$key', '$key?token=123']) {
      await expectLater(store.read(invalid), throwsArgumentError);
      await expectLater(
          store.write(invalid, Uint8List(2)), throwsArgumentError);
      await expectLater(store.remove(invalid), throwsArgumentError);
    }
  });
}
