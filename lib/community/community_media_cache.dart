part of 'community_story_service.dart';

// No token, UID, mediaId or clear JPEG/WAV is stored on disk. After a restart
// the app needs the random mediaId from a readable body/post to open a copy.
typedef _CipherInput = ({String key, String mediaId, Uint8List bytes});

SecretKey _secret(_CipherInput input) => SecretKey(sha256
    .convert(utf8.encode(jsonEncode(['story-v1', input.key, input.mediaId])))
    .bytes);

Future<Uint8List> _seal(_CipherInput input) async =>
    (await AesGcm.with256bits().encrypt(input.bytes, secretKey: _secret(input)))
        .concatenation();

Future<Uint8List> _open(_CipherInput input) async {
  final cipher = AesGcm.with256bits();
  final box = SecretBox.fromConcatenation(input.bytes,
      nonceLength: cipher.nonceLength,
      macLength: cipher.macAlgorithm.macLength,
      copy: false);
  return Uint8List.fromList(
      await cipher.decrypt(box, secretKey: _secret(input)));
}

class _CommunityMediaCache {
  _CommunityMediaCache(this.store);

  final StoryMediaStore store;
  final hiddenAuthors = <String>{};
  final _memory = <String, Uint8List>{};
  final _pending = <String, Future<Uint8List>>{};
  final _expiry = <String, Timer>{};
  final _used = Expando<bool>();
  Future<void>? _cleanup;

  String _key(CommunityPost post, Uri endpoint) {
    final ref = post._mediaRef!;
    final revision = _digest([
      endpoint.toString(),
      ref.reader,
      ref.id,
      post.media!.name,
      post.createdAt.microsecondsSinceEpoch.toString(),
    ]);
    return '${post.expiresAt.millisecondsSinceEpoch}-${_hash(post.id)}-$revision';
  }

  // Start once using a Firestore clock, including when the device clock is
  // skewed. This removes leftovers from a previous, possibly closed, session.
  void startCleanup(DateTime now) => _cleanup ??= _restoreTimers(now);

  Future<void> _restoreTimers(DateTime now) async {
    try {
      for (final key in await store.keys()) {
        final deadline = int.parse(key.split('-').first);
        final remaining =
            Duration(milliseconds: deadline - now.millisecondsSinceEpoch);
        if (remaining <= Duration.zero) {
          await _remove(key);
        } else if (remaining <= const Duration(days: 1)) {
          _schedule(key, remaining);
        }
      }
    } catch (_) {
      // Browsers can disable local storage.
    }
  }

  void _schedule(String key, Duration remaining) {
    _expiry.putIfAbsent(key, () => Timer(remaining, () => _evict(key)));
  }

  void forget(String id) {
    final marker = '-${_hash(id)}-';
    void purge() {
      for (final key
          in _expiry.keys.where((k) => k.contains(marker)).toList()) {
        _evict(key);
      }
    }

    purge();
    _cleanup?.then((_) => purge());
  }

  void _evict(String key) {
    _expiry.remove(key)?.cancel();
    _memory.remove(key);
    _pending.remove(key);
    unawaited(_remove(key));
  }

  Future<void> _remove(String key) async {
    try {
      await store.remove(key);
    } catch (_) {
      // An unavailable store cannot make the media readable past expiry.
    }
  }

  // At most twelve file buffers (7.2 MB before image decoding).
  void _keep(String key, Uint8List bytes) {
    _memory.remove(key);
    _memory[key] = bytes;
    if (_memory.length > 12) _memory.remove(_memory.keys.first);
  }

  Future<void> remember(
      CommunityPost post, Uri endpoint, Uint8List bytes) async {
    if (post.isExpired) return;
    final key = _key(post, endpoint);
    if (_memory.containsKey(key)) return;
    _schedule(key, post.remaining);
    final timer = _expiry[key];
    _keep(key, bytes);
    try {
      final sealed = await compute(
          _seal, (key: key, mediaId: post._mediaRef!.id, bytes: bytes));
      if (_expiry[key] != timer || post.isExpired) return;
      await store.write(key, sealed);
      if (_expiry[key] != timer || post.isExpired) await _remove(key);
    } catch (_) {
      // Quota or private mode: keep the in-memory copy and allow playback.
    }
  }

  Future<Uint8List?> _read(String key, CommunityPost post) async {
    final hit = _memory[key];
    if (hit != null) return hit;
    try {
      final data = await store.read(key);
      if (data == null) return null;
      return await compute(
          _open, (key: key, mediaId: post._mediaRef!.id, bytes: data));
    } catch (_) {
      // An evicted or damaged local copy can be obtained again.
      return null;
    }
  }

  Future<Uint8List> load(
    CommunityPost post,
    Uri endpoint, {
    required Future<void> Function() validate,
    required Future<Uint8List> Function() download,
  }) {
    final key = _key(post, endpoint);
    _schedule(key, post.remaining);
    final timer = _expiry[key];
    void checkActive() {
      if (_expiry[key] != timer || post.isExpired) {
        throw const CommunityStoryException('not-found');
      }
    }

    Future<Uint8List> run() async {
      try {
        checkActive();
        // Reuse a just-completed feed read for its first paint only. Back
        // navigation and older pages must recheck access before a cache hit.
        final fresh = _used[post] == null &&
            post._now().difference(post._mediaRef!.checkedAt).abs() <
                const Duration(seconds: 2);
        _used[post] = true;
        final hit = await _read(key, post);
        checkActive();
        if (hit != null) {
          if (!fresh) await validate();
          checkActive();
          _keep(key, hit);
          return hit;
        }
        final bytes = await download();
        checkActive();
        if (post.media == CommunityMedia.voice) {
          SupportAudio.fromWav(bytes);
        } else if (bytes.length < 32 ||
            bytes.first != 0xff ||
            bytes[1] != 0xd8 ||
            bytes[bytes.length - 2] != 0xff ||
            bytes.last != 0xd9) {
          throw const CommunityStoryException('unavailable');
        }
        // The memory entry is installed synchronously. Encryption and the
        // temporary write must not delay the first frame or voice playback.
        unawaited(remember(post, endpoint, bytes));
        return bytes;
      } on CommunityStoryException catch (error) {
        if (error.code == 'not-found' || error.code == 'permission-denied') {
          _evict(key);
          throw const CommunityStoryException('not-found');
        }
        rethrow;
      } on FormatException {
        throw const CommunityStoryException('unavailable');
      } finally {
        if (_expiry[key] == timer) _pending.remove(key);
      }
    }

    return _pending[key] ??= run();
  }
}
