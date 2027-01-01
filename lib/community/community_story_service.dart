import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart'
    show AesGcm, SecretBox, SecretKey;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '/services/public_username.dart';
import '/support/support_audio.dart';
import 'story_media_store.dart';

part 'community_firestore.dart';
part 'community_media_cache.dart';

enum CommunityMedia {
  image('image/jpeg', 600000),
  voice('audio/wav', 480044);

  const CommunityMedia(this.mime, this.maxBytes);
  final String mime;
  final int maxBytes;
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.expiresAt,
    required this.likeCount,
    required this.commentCount,
    required this.liked,
    this.media,
    this.durationMs,
    this.isMine = false,
    this.publicUsername,
    ({String reader, String key})? author,
    ({String reader, String id, DateTime checkedAt})? mediaRef,
    DateTime Function() now = DateTime.now,
  })  : _author = author,
        _mediaRef = mediaRef,
        _now = now;

  final String id;
  final String text;
  final CommunityMedia? media;
  final int? durationMs;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int likeCount;
  final int commentCount;
  final bool liked;
  final bool isMine;
  final PublicUsername? publicUsername;
  // Scoped to this reader. No raw author UID leaves the Firestore adapter.
  final ({String reader, String key})? _author;
  final ({String reader, String id, DateTime checkedAt})? _mediaRef;
  final DateTime Function() _now;

  bool get canHideAuthor => !isMine && _author != null;
  bool sameAuthorAs(CommunityPost other) =>
      _author != null && _author == other._author;

  Duration get remaining {
    final duration = expiresAt.difference(_now());
    return duration.isNegative ? Duration.zero : duration;
  }

  bool get isExpired => remaining == Duration.zero;
}

/// Only the date is exposed to the UI. The opaque key is scoped to the reader.
class CommunityHiddenAuthor {
  const CommunityHiddenAuthor({
    required String reader,
    required String key,
    this.hiddenAt,
  })  : _reader = reader,
        _key = key;

  final String _reader;
  final String _key;
  final DateTime? hiddenAt;
}

class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.text,
    required this.createdAt,
    this.publicUsername,
  });

  final String id;
  final String text;
  final DateTime createdAt;
  final PublicUsername? publicUsername;
}

class CommunityPage<T> {
  const CommunityPage({required this.items, this.nextCursor});

  final List<T> items;
  final String? nextCursor;
}

class CommunityCommentResult {
  const CommunityCommentResult({required this.post, required this.comment});

  final CommunityPost post;
  final CommunityComment comment;
}

class CommunityStoryException implements Exception {
  const CommunityStoryException(this.code,
      {this.suspendedUntil, this.automaticSuspension = false});
  final DateTime? suspendedUntil;
  final bool automaticSuspension;
  final String code;
  @override
  String toString() => 'CommunityStoryException($code)';
}

/// A guest keeps the same reactions across launches without signing into the
/// application's Firebase session. Only scoped digests are sent to Firestore.
class CommunityGuestIdentity {
  CommunityGuestIdentity({
    Future<String?> Function()? read,
    Future<void> Function(String)? write,
  })  : _read = read ?? _readStored,
        _write = write ?? _writeStored;

  static const _storageKey = 'community_guest_key_v1';
  static final _canonicalKey = RegExp(r'^[A-Za-z0-9_-]{42}[AEIMQUYcgkosw048]$');
  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;
  Future<String>? _key;
  final _hidden = <String, DateTime?>{};
  bool _sessionOnly = false;

  Future<Map<String, DateTime?>> _hiddenAuthors(String scope) async {
    if (_sessionOnly) return _hidden;
    try {
      final storage = SharedPreferencesAsync();
      final saved = await storage.getString('community_guest_hidden_v2_$scope');
      if (saved == null) {
        final legacy =
            await storage.getStringList('community_guest_hidden_authors_v1');
        _hidden.addEntries(
            (legacy ?? const <String>[]).map((k) => MapEntry(k, null)));
      } else {
        final entries = jsonDecode(saved) as Map<String, dynamic>;
        _hidden
          ..clear()
          ..addAll(entries.map((key, value) => MapEntry(
              key, value is String ? DateTime.tryParse(value) : null)));
      }
    } catch (_) {
      // As with guest reactions, private browsing may allow only session state.
    }
    return _hidden;
  }

  Future<void> _updateHidden(String scope,
      {String? hide, Set<String>? restore}) async {
    final hidden = await _hiddenAuthors(scope);
    if (hide != null) hidden[hide] = DateTime.now().toUtc();
    if (restore != null) hidden.removeWhere((key, _) => restore.contains(key));
    try {
      await SharedPreferencesAsync().setString(
          'community_guest_hidden_v2_$scope',
          jsonEncode(hidden
              .map((key, date) => MapEntry(key, date?.toIso8601String()))));
    } catch (_) {
      // Do not resurrect restored entries when storage is blocked.
      _sessionOnly = true;
    }
  }

  static Future<String?> _readStored() =>
      SharedPreferencesAsync().getString(_storageKey);
  static Future<void> _writeStored(String value) =>
      SharedPreferencesAsync().setString(_storageKey, value);

  Future<String> key() => _key ??= _load();

  Future<String> _load() async {
    try {
      final existing = await _read();
      if (existing != null && _canonicalKey.hasMatch(existing)) return existing;
    } catch (_) {
      // Private browsing can make local storage inaccessible.
    }
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final created = base64UrlEncode(bytes).replaceAll('=', '');
    try {
      await _write(created);
    } catch (_) {
      // The same in-memory key remains available for this app session.
    }
    return created;
  }
}

class CommunityStoryService {
  CommunityStoryService({
    http.Client? client,
    Uri? endpoint,
    Uri? mediaEndpoint,
    StoryMediaStore? mediaStore,
    Future<String?> Function()? memberToken,
    CommunityGuestIdentity? guestIdentity,
  })  : _client = client ?? http.Client(),
        _endpoint = endpoint,
        _mediaEndpoint = mediaEndpoint,
        _cache = _CommunityMediaCache(mediaStore ?? StoryMediaStore()),
        _memberToken = memberToken ?? _currentToken,
        _guest = guestIdentity ?? CommunityGuestIdentity();

  static final instance = CommunityStoryService();
  static const storyPageSize = 12;
  static const maxPostLength = 500;
  static const maxCommentLength = 300;
  static String newRequestId() => const Uuid().v4();

  final http.Client _client;
  final Uri? _endpoint;
  final Uri? _mediaEndpoint;
  final _CommunityMediaCache _cache;
  Uri get _mediaUrl =>
      _mediaEndpoint ??
      Uri.https(
          'northamerica-northeast1-${Firebase.app().options.projectId}.cloudfunctions.net',
          '/communityMedia');
  final Future<String?> Function() _memberToken;
  final CommunityGuestIdentity _guest;

  static Future<String?> _currentToken() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? await auth.authStateChanges().first;
    if (user == null) return null;
    String? token;
    try {
      token = await user.getIdToken();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        throw const CommunityStoryException('unavailable');
      }
      rethrow;
    }
    if (token == null || token.isEmpty) {
      throw const CommunityStoryException('unauthenticated');
    }
    return token;
  }

  Future<_CommunityDb> _session() async {
    final token = await _memberToken();
    final endpoint = _endpoint ??
        Uri.https('firestore.googleapis.com',
            '/v1/projects/${Firebase.app().options.projectId}/databases/(default)/documents');
    return _CommunityDb(_client, endpoint, token, _guest, _cache);
  }

  Future<void> checkWritingAccess() async {
    await (await _session()).writer();
  }

  static String _text(String value, int max, {bool optional = false}) {
    final text = value.trim();
    if ((!optional && text.isEmpty) || text.runes.length > max) {
      throw const CommunityStoryException('invalid-argument');
    }
    return text;
  }

  Future<CommunityPage<CommunityPost>> list({String? cursor}) async {
    final db = await _session();
    do {
      final page =
          await db.page('communityFeed', cursor, pageSize: storyPageSize);
      final posts = await Future.wait(page.docs.map(db.loadPost));
      final items =
          posts.whereType<CommunityPost>().where((p) => !p.isExpired).toList();
      cursor =
          page.docs.isNotEmpty && page.docs.last.expired ? null : page.cursor;
      if (items.isNotEmpty || cursor == null) {
        return CommunityPage(items: items, nextCursor: cursor);
      }
      // A whole page can consist of removed stories or hidden authors.
    } while (true);
  }

  Future<CommunityPost?> get(String id) async {
    final db = await _session();
    return db.loadPost(await db.read(db.root(id)));
  }

  Future<CommunityHiddenAuthor> hideAuthor(CommunityPost post) async {
    final author = post._author;
    if (post.isMine || author == null) {
      throw const CommunityStoryException('invalid-argument');
    }
    final db = await _session();
    if (author.reader != await db.reader) {
      throw const CommunityStoryException('permission-denied');
    }
    if (post.isExpired) throw const CommunityStoryException('not-found');
    await db.hideAuthor(author.key);
    _cache.hiddenAuthors.add(author.key);
    return CommunityHiddenAuthor(reader: author.reader, key: author.key);
  }

  Future<List<CommunityHiddenAuthor>> hiddenAuthors() async {
    final db = await _session();
    final reader = await db.reader;
    final dates = await db.hiddenAuthorDates();
    final authors = [
      for (final entry in dates.entries)
        CommunityHiddenAuthor(
            reader: reader, key: entry.key, hiddenAt: entry.value),
    ];
    authors.sort((a, b) => (b.hiddenAt?.millisecondsSinceEpoch ?? 0)
        .compareTo(a.hiddenAt?.millisecondsSinceEpoch ?? 0));
    return authors;
  }

  Future<void> restoreAuthors(List<CommunityHiddenAuthor> authors) async {
    if (authors.isEmpty) return;
    final db = await _session();
    final reader = await db.reader;
    if (authors.any((entry) => entry._reader != reader)) {
      throw const CommunityStoryException('permission-denied');
    }
    await db.restoreAuthors(authors.map((entry) => entry._key).toSet());
    _cache.hiddenAuthors.removeAll(authors.map((entry) => entry._key));
  }

  Future<CommunityPost> publish(String value,
      {required String requestId}) async {
    final text = _text(value, maxPostLength);
    final db = await _session();
    final uid = await db.writer();
    final path = db.root(_digest(['post', uid, requestId]));
    final previous = await db.read(path);
    if (!previous.exists) {
      try {
        await db.commit([
          db.write(path, {'removed': false},
              create: true, times: const ['createdAt']),
          db.write('$path/body/post',
              {'text': text, 'uid': uid, 'originalHash': _hash(text)},
              create: true),
        ]);
      } on CommunityStoryException {
        // A concurrent publish may already have committed the same batch.
        if (!(await db.read(path)).exists) rethrow;
      }
    }
    if (previous.exists && !previous.visibleTo(uid)) {
      throw const CommunityStoryException('not-found');
    }
    final owner = await db.read('$path/body/post');
    if (owner.data['uid'] != uid || owner.data['originalHash'] != _hash(text)) {
      throw const CommunityStoryException('invalid-argument');
    }
    return db.requirePost(path);
  }

  // Older communityMedia endpoints accept only bare WAV. Probe without
  // sending any audio so publishing never needs two uploads.
  Future<bool> _acceptsCompressedVoice() async {
    try {
      final response = await _client
          .head(_mediaUrl.replace(queryParameters: {'voice': 'gzip'}))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 204;
    } on TimeoutException {
      return false;
    } on http.ClientException {
      return false;
    }
  }

  Future<CommunityPost> publishMedia(
    String value, {
    required CommunityMedia media,
    required Uint8List bytes,
    Uint8List? compressedVoice,
    required String language,
    required String requestId,
  }) async {
    final text = _text(value, maxPostLength, optional: true);
    if (bytes.isEmpty || bytes.length > media.maxBytes) {
      throw const CommunityStoryException('invalid-argument');
    }
    final db = await _session();
    final uid = await db.writer();
    final id = _digest(['post', uid, requestId]);
    final useGzip = media == CommunityMedia.voice &&
        compressedVoice != null &&
        compressedVoice.isNotEmpty &&
        compressedVoice.length < bytes.length &&
        await _acceptsCompressedVoice();
    try {
      final response = await _client
          .post(_mediaUrl,
              headers: {
                'Authorization': 'Bearer ${db.token}',
                'Content-Type': useGzip ? 'application/gzip' : media.mime,
                'Accept-Language': language,
                'X-Request-Id': requestId,
                if (text.isNotEmpty)
                  'X-Community-Caption': base64Encode(utf8.encode(text)),
              },
              body: useGzip ? compressedVoice : bytes)
          .timeout(const Duration(seconds: 60));
      final result = jsonDecode(response.body);
      if (result is! Map) throw const FormatException();
      if (response.statusCode != 200) {
        final until = result['suspendedUntil'];
        throw CommunityStoryException(
            result['code'] as String? ?? 'unavailable',
            automaticSuspension: result['automaticSuspension'] == true,
            suspendedUntil: until is int
                ? DateTime.fromMillisecondsSinceEpoch(until)
                : null);
      }
      if (result['id'] != id) throw const FormatException();
    } on TimeoutException {
      throw const CommunityStoryException('unavailable');
    } on http.ClientException {
      throw const CommunityStoryException('unavailable');
    } on FormatException {
      throw const CommunityStoryException('unavailable');
    }
    final post = await db.requirePost(db.root(id));
    // The endpoint saves the original JPEG or the decompressed WAV unchanged.
    if (post._mediaRef != null && post.isMine && post.media == media) {
      unawaited(_cache.remember(post, _mediaUrl, bytes));
    }
    return post;
  }

  Future<Uint8List> loadMedia(CommunityPost post) async {
    final type = post.media;
    if (type == null || post.isExpired) {
      throw const CommunityStoryException('not-found');
    }
    final ref = post._mediaRef;
    if (ref == null) {
      // Legacy posts without a stable revision still use the original endpoint.
      return _download(post, type, post.isMine ? await _memberToken() : null);
    }
    final db = await _session();
    if (await db.reader != ref.reader ||
        _cache.hiddenAuthors.contains(post._author?.key)) {
      throw const CommunityStoryException('not-found');
    }
    final bytes = await _cache.load(post, _mediaUrl,
        validate: () => db.checkMedia(post),
        download: () => _download(post, type, post.isMine ? db.token : null));
    // A download may have started before the viewer changed accounts. Check
    // the live user locally, without requesting a second Firebase token.
    final currentUid = _memberToken == _currentToken
        ? FirebaseAuth.instance.currentUser?.uid
        : (await _session()).uid;
    if (currentUid != db.uid ||
        post.isExpired ||
        _cache.hiddenAuthors.contains(post._author?.key)) {
      throw const CommunityStoryException('not-found');
    }
    return bytes;
  }

  Future<Uint8List> _download(
      CommunityPost post, CommunityMedia type, String? token) async {
    final url = _mediaUrl.replace(queryParameters: {
      'id': post.id,
      if (type == CommunityMedia.voice) 'voice': 'gzip',
    });
    final response = await _client.get(url, headers: {
      if (token != null) 'Authorization': 'Bearer $token',
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode == 404 || post.isExpired) {
      throw const CommunityStoryException('not-found');
    }
    if (response.statusCode != 200 ||
        response.headers['content-type']?.split(';').first != type.mime ||
        response.bodyBytes.isEmpty ||
        response.bodyBytes.length > type.maxBytes) {
      throw const CommunityStoryException('unavailable');
    }
    return response.bodyBytes;
  }

  Future<CommunityPost> edit(CommunityPost original, String value) async {
    final caption =
        _text(value, maxPostLength, optional: original.media != null);
    final db = await _session();
    await db.writer();
    final path = db.root(original.id);
    final body = await db.read('$path/body/post');
    if (!body.exists) throw const CommunityStoryException('not-found');
    final text = caption.isEmpty ? body.data['mediaFallback'] : caption;
    if (text is! String ||
        (body.caption != original.text && body.data['text'] != text)) {
      throw const CommunityStoryException('aborted');
    }
    try {
      await db.commit([
        db.patch(body.path, {'text': text}, version: body.version)
      ]);
    } on CommunityStoryException catch (error) {
      if (error.code != 'failed-precondition') rethrow;
      if ((await db.read(body.path)).data['text'] != text) {
        throw const CommunityStoryException('aborted');
      }
    }
    return db.requirePost(path);
  }

  Future<void> deletePost(String id) async {
    final db = await _session();
    final uid = db.member();
    final path = db.root(id);
    final row = await db.read(path);
    if (!row.exists || row.data['removed'] == true) {
      _cache.forget(id);
      return;
    }
    if ((await db.read('$path/body/post')).data['uid'] != uid) {
      throw const CommunityStoryException('permission-denied');
    }
    await db.commit([
      db.patch(path, {'removed': true}),
      db.delete('$path/body/post')
    ]);
    _cache.forget(id);
  }

  Future<CommunityPost> setLiked(String id, bool liked) async {
    final db = await _session();
    final path = db.root(id);
    final actor = await db.actor(id, 'likes');
    final ref = '$path/likes/${actor.key}';
    await db.commit([
      ...db.proof(path, actor),
      db.write(ref, {'liked': liked})
    ]);
    return db.requirePost(path);
  }

  Future<CommunityPage<CommunityComment>> comments(String id,
      {String? cursor}) async {
    final db = await _session();
    final path = db.root(id);
    if (!(await db.read(path)).visibleTo(db.uid)) {
      throw const CommunityStoryException('not-found');
    }
    final page = await db.page('$path/comments', cursor);
    return CommunityPage(
        items: page.docs.map((row) => row.comment).toList(),
        nextCursor: page.cursor);
  }

  Future<CommunityCommentResult> comment(String id, String value,
      {required String requestId}) async {
    final text = _text(value, maxCommentLength);
    final db = await _session();
    final uid = await db.writer();
    final path = db.root(id);
    if (!(await db.read(path)).visibleTo(db.uid)) {
      throw const CommunityStoryException('not-found');
    }
    final commentId = _digest(['comment', uid, id, requestId]);
    final ref = '$path/comments/$commentId';
    var existing = await db.read(ref);
    if (!existing.exists) {
      try {
        await db.commit([
          db.write(ref, {'text': text, 'uid': uid},
              create: true, times: const ['createdAt']),
        ]);
      } on CommunityStoryException {
        // A concurrent retry may have created the same immutable documents.
        if (!(await db.read(ref)).exists) rethrow;
      }
      existing = await db.read(ref);
    }
    if (existing.data['removed'] == true) {
      throw const CommunityStoryException('not-found');
    }
    if (existing.data['uid'] != uid || existing.data['text'] != text) {
      throw const CommunityStoryException('invalid-argument');
    }
    return CommunityCommentResult(
        post: await db.requirePost(path), comment: existing.comment);
  }

  Future<void> report(String id) async {
    final db = await _session();
    final path = db.root(id);
    final actor = await db.actor(id, 'reports');
    final ref = '$path/reports/${actor.key}';
    if ((await db.read(ref)).exists) return;
    // An anonymous Firebase session also has a UID. Only members ask the
    // rules to attest their report, in the same write as the original date.
    var member = !db._isGuest;
    while (true) {
      try {
        await db.commit([
          ...db.proof(path, actor),
          db.write(ref, {},
              create: true,
              times: [
                'createdAt',
                if (member) 'memberAt',
              ])
        ]);
        return;
      } on CommunityStoryException catch (error) {
        if ((await db.read(ref)).exists) return;
        // The previous rules only accept createdAt. Retry that shape once.
        if (!member || error.code != 'permission-denied') rethrow;
        member = false;
      }
    }
  }
}
