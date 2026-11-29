import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.expiresAt,
    required this.likeCount,
    required this.commentCount,
    required this.liked,
    this.isMine = false,
    DateTime Function() now = DateTime.now,
  }) : _now = now;

  final String id;
  final String text;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int likeCount;
  final int commentCount;
  final bool liked;
  final bool isMine;
  final DateTime Function() _now;

  Duration get remaining {
    final duration = expiresAt.difference(_now());
    return duration.isNegative ? Duration.zero : duration;
  }

  bool get isExpired => remaining == Duration.zero;
}

class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String text;
  final DateTime createdAt;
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
  const CommunityStoryException(this.code, {this.suspendedUntil});
  final DateTime? suspendedUntil;
  final String code;
}

/// A guest keeps the same reactions across launches without signing into the
/// application's Firebase session. Only the community callable sees this key.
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
    Future<String?> Function()? memberToken,
    CommunityGuestIdentity? guestIdentity,
  })  : _client = client ?? http.Client(),
        _endpoint = endpoint,
        _memberToken = memberToken ?? _currentToken,
        _guest = guestIdentity ?? CommunityGuestIdentity();

  static final instance = CommunityStoryService();
  static const maxPostLength = 500;
  static const maxCommentLength = 300;
  static String newRequestId() => const Uuid().v4();

  final http.Client _client;
  final Uri? _endpoint;
  final Future<String?> Function() _memberToken;
  final CommunityGuestIdentity _guest;

  static Future<String?> _currentToken() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? await auth.authStateChanges().first;
    if (user == null) return null;
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const CommunityStoryException('unauthenticated');
    }
    return token;
  }

  Future<CommunityPage<CommunityPost>> list({String? cursor}) async {
    final data = await _call('list', {if (cursor != null) 'cursor': cursor});
    final now = _serverClock(data);
    final items = (data['posts'] as List)
        .map((item) => _post(item, now))
        .where((post) => !post.isExpired)
        .toList(growable: false);
    return CommunityPage(
        items: items, nextCursor: data['nextCursor'] as String?);
  }

  Future<CommunityPost?> get(String id) async {
    try {
      final data = await _call('get', {'id': id});
      final post = _post(data['post'], _serverClock(data));
      return post.isExpired ? null : post;
    } on CommunityStoryException catch (error) {
      if (error.code == 'not-found') return null;
      rethrow;
    }
  }

  Future<CommunityPost> publish(String text,
      {required String requestId}) async {
    final data = await _call('publish', {
      'text': _validatedText(text, maxPostLength),
      'requestId': requestId,
    });
    return _post(data['post'], _serverClock(data));
  }

  Future<CommunityPost> edit(CommunityPost original, String text) async {
    final data = await _call('edit', {
      'id': original.id,
      'previousText': original.text,
      'text': _validatedText(text, maxPostLength)
    });
    return _post(data['post'], _serverClock(data));
  }

  Future<void> deletePost(String id) async {
    await _call('delete', {'id': id});
  }

  Future<CommunityPost> setLiked(String id, bool liked) async {
    final data = await _call('like', {'id': id, 'liked': liked});
    return _post(data['post'], _serverClock(data));
  }

  Future<CommunityPage<CommunityComment>> comments(String id,
      {String? cursor}) async {
    final data = await _call('comments', {
      'id': id,
      if (cursor != null) 'cursor': cursor,
    });
    return CommunityPage(
      items: (data['comments'] as List).map(_comment).toList(growable: false),
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<CommunityCommentResult> comment(String id, String text,
      {required String requestId}) async {
    final data = await _call('comment', {
      'id': id,
      'text': _validatedText(text, maxCommentLength),
      'requestId': requestId,
    });
    return CommunityCommentResult(
      comment: _comment(data['comment']),
      post: _post(data['post'], _serverClock(data)),
    );
  }

  Future<void> report(String id) async {
    final data = await _call('report', {'id': id});
    if (data['reported'] != true) {
      throw const CommunityStoryException('unavailable');
    }
  }

  static String _validatedText(String text, int maxLength) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.runes.length > maxLength) {
      throw const CommunityStoryException('invalid-argument');
    }
    return trimmed;
  }

  static CommunityPost _post(dynamic item, DateTime Function() now) =>
      CommunityPost(
        id: item['id'] as String,
        text: item['text'] as String,
        createdAt: _date(item['createdAt']),
        expiresAt: _date(item['expiresAt']),
        likeCount: item['likeCount'] as int,
        commentCount: item['commentCount'] as int,
        liked: item['liked'] as bool,
        isMine: item['isMine'] == true,
        now: now,
      );

  static CommunityComment _comment(dynamic item) => CommunityComment(
        id: item['id'] as String,
        text: item['text'] as String,
        createdAt: _date(item['createdAt']),
      );

  static DateTime _date(dynamic value) =>
      DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true);

  static DateTime Function() _serverClock(Map<String, dynamic> data) {
    final serverTime = _date(data['serverTime']);
    final receivedAt = DateTime.now().toUtc();
    final elapsed = Stopwatch()..start();
    return () {
      // Wall time includes device sleep. Monotonic time prevents turning the
      // clock backwards from extending a story's lifetime.
      final sinceReceipt = DateTime.now().toUtc().difference(receivedAt);
      final activeTime = elapsed.elapsed;
      return serverTime
          .add(sinceReceipt > activeTime ? sinceReceipt : activeTime);
    };
  }

  Future<Map<String, dynamic>> _call(
      String action, Map<String, dynamic> fields) async {
    try {
      return await _request(action, fields);
    } on http.ClientException {
      throw const CommunityStoryException('unavailable');
    } on TimeoutException {
      throw const CommunityStoryException('unavailable');
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        throw const CommunityStoryException('unavailable');
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _request(
      String action, Map<String, dynamic> fields) async {
    final token = await _memberToken();
    if (token == null &&
        const {'publish', 'comment', 'edit', 'delete'}.contains(action)) {
      throw const CommunityStoryException('unauthenticated');
    }
    final data = {
      'action': action,
      ...fields,
      if (token == null) 'guestKey': await _guest.key(),
    };
    final endpoint = _endpoint ??
        Uri.https(
            'northamerica-northeast1-${Firebase.app().options.projectId}.cloudfunctions.net',
            '/communityStories');
    final inFlight = Stopwatch()..start();
    final response = await _client
        .post(
          endpoint,
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'data': data}),
        )
        .timeout(const Duration(seconds: 25));
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const CommunityStoryException('unavailable');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const CommunityStoryException('unavailable');
    }
    final error = decoded['error'];
    if (error is Map && error['status'] is String) {
      final details = error['details'];
      final until = details is Map ? details['suspendedUntil'] : null;
      throw CommunityStoryException(
          (error['status'] as String).toLowerCase().replaceAll('_', '-'),
          suspendedUntil: until is int ? _date(until) : null);
    }
    final result = decoded['result'];
    if (response.statusCode != 200 || result is! Map<String, dynamic>) {
      throw const CommunityStoryException('unavailable');
    }
    // Count travel time conservatively so a slow response cannot extend a
    // story past its server deadline on a device with an inaccurate clock.
    final serverTime = result['serverTime'];
    if (serverTime is int) {
      result['serverTime'] = serverTime + inFlight.elapsedMilliseconds;
    }
    return result;
  }
}
