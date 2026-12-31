import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

enum PosterSource {
  bingo('/home', 'bingoId'),
  croix('/croix', 'croixId'),
  community('/community', 'story'),
  draw('/resultats', 'drawId');

  const PosterSource(this.path, this.parameter);
  final String path;
  final String parameter;
}

String? sharedDocumentId(String? id) => id != null &&
        id.isNotEmpty &&
        id != '.' &&
        id != '..' &&
        !id.contains('/') &&
        utf8.encode(id).length <= 1500
    ? id
    : null;

typedef PosterEventSender = Future<void> Function(
    Map<String, String> event, String? member);

class PosterTracking {
  PosterTracking({
    required PosterEventSender send,
    required String? Function() member,
    DateTime Function()? now,
  })  : _send = send,
        _member = member,
        _now = now ?? DateTime.now;

  static PosterTracking instance = PosterTracking(
      send: _post,
      member: () {
        final user = FirebaseAuth.instance.currentUser;
        return user?.isAnonymous == false ? user?.uid : null;
      });

  static const _visitorKey = 'poster_visitor_v1';
  static const _lastKey = 'poster_visit_v1';
  static const _deviceKey = 'poster_registered_device_v1';
  static final _personal = RegExp(r'^p1_[0-9a-f]{32}$');
  static final _id = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
  final PosterEventSender _send;
  final String? Function() _member;
  final DateTime Function() _now;
  Future<void> _queue = Future.value();
  String? _memoryVisitor;
  Map<String, dynamic>? _memoryVisit;
  Map<String, String>? _activeShare;

  static Future<void> _post(Map<String, String> event, String? member) async {
    final url = Uri.https(
        'northamerica-northeast1-${Firebase.app().options.projectId}.cloudfunctions.net',
        '/posterTracking');
    String? token;
    if (member != null) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous || user.uid != member) return;
      token = await user.getIdToken();
      if (token == null || token.isEmpty) throw StateError('Missing token');
    }
    final response = await http
        .post(
          url,
          headers: {
            'content-type': 'application/json',
            if (token != null) 'authorization': 'Bearer $token',
          },
          body: jsonEncode({'data': event}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw StateError('Poster event failed');
  }

  void restoreVisitor(SharedPreferences prefs) {
    final saved = prefs.getString(_visitorKey);
    if (saved != null && _id.hasMatch(saved)) _memoryVisitor = saved;
  }

  // Only the referral code identifies the sender. Route parameters select
  // the content independently, including a specific ticket within a Bingo.
  Uri createLink(PosterSource source,
      {String? publicationId, int ticket = 0, Uri? destination}) {
    final member = _member();
    final visitor = _memoryVisitor ??= const Uuid().v4();
    final key = jsonEncode([
      'choloto-poster-v1',
      member == null ? 'guest' : 'member',
      member ?? visitor
    ]);
    final code =
        'p1_${sha256.convert(utf8.encode(key)).toString().substring(0, 32)}';
    final base = destination ?? Uri.https('app.choloto.com', source.path);
    final uri = base.replace(queryParameters: {
      ...base.queryParameters,
      if (sharedDocumentId(publicationId) != null)
        source.parameter: publicationId!,
      if (source == PosterSource.bingo && ticket > 0)
        'ticket': ticket.toString(),
      'ref': code,
    });
    unawaited(_register(_target(source, uri, code), member, visitor));
    return uri;
  }

  Map<String, String> _target(PosterSource source, Uri uri, String code) => {
        'shareId': code,
        'source': source.name,
        'publicationId':
            sharedDocumentId(uri.queryParameters[source.parameter]) ?? '',
        'ticket': source == PosterSource.bingo
            ? uri.queryParameters['ticket'] ?? '0'
            : '0',
      };

  Future<SharedPreferences?> _preferences() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  String _visitor(SharedPreferences? prefs) {
    final id = prefs?.getString(_visitorKey);
    if (id != null && _id.hasMatch(id)) return id;
    final generated = _memoryVisitor ??= const Uuid().v4();
    unawaited(
        prefs?.setString(_visitorKey, generated).catchError((_) => false));
    return generated;
  }

  Future<void> _register(
      Map<String, String> target, String? member, String visitor) async {
    try {
      final prefs = await _preferences();
      if (prefs?.getString(_visitorKey) != visitor) {
        unawaited(
            prefs?.setString(_visitorKey, visitor).catchError((_) => false));
      }
      await _deliver({
        'action': 'register',
        'requestId': const Uuid().v4(),
        ...target,
        'visitorId': visitor
      }, member);
    } catch (_) {
      // A transport or local storage failure cannot interrupt a share.
    }
  }

  Future<void> _deliver(Map<String, String> event, String? member) async {
    try {
      await _send(event, member);
    } catch (_) {
      // A recipient can open the link while registration is still in flight.
      await Future<void>.delayed(const Duration(seconds: 2));
      await _send(event, member);
    }
  }

  Future<void> onRoute(Uri uri) {
    final code = uri.queryParameters['ref'];
    final source =
        PosterSource.values.where((s) => s.path == uri.path).firstOrNull;
    final legacy = source == PosterSource.bingo || source == PosterSource.croix;
    if (source == null ||
        code == null ||
        (!(legacy && _id.hasMatch(code)) && !_personal.hasMatch(code))) {
      _activeShare = null;
      return Future.value();
    }
    // Two publications from the same sender are distinct openings.
    final target = _target(source, uri, code);
    if (mapEquals(target, _activeShare)) return _queue;
    _activeShare = target;
    return _enqueue(target);
  }

  // Auth restoration may race with the first route, or happen after a reload.
  Future<void> onAuthChanged() async {
    final member = _member();
    await Future.wait([
      _enqueue(null),
      if (member != null) _rememberDevice(member),
    ]);
  }

  // This is independent of the last visit. A member may sign in on a
  // second installation without ever having opened a shared link there.
  Future<void> _rememberDevice(String member) async {
    try {
      final prefs = await _preferences();
      final visitor = _visitor(prefs);
      final key =
          sha256.convert(utf8.encode(jsonEncode([member, visitor]))).toString();
      if (prefs?.getString(_deviceKey) == key || _member() != member) return;
      await _send({'action': 'device', 'visitorId': visitor}, member);
      if (_member() == member) await prefs?.setString(_deviceKey, key);
    } catch (_) {
      // Older servers and offline sessions retry on the next auth restoration.
    }
  }

  Future<void> _enqueue(Map<String, String>? target) {
    final time = _now();
    final member = _member();
    return _queue = _queue.then((_) async {
      try {
        await _record(target, member, time);
      } catch (_) {
        // Keep the pending visit for the next session without blocking login.
      }
    });
  }

  Future<void> _record(
      Map<String, String>? target, String? member, DateTime now) async {
    final prefs = await _preferences();
    final raw = prefs?.getString(_lastKey);
    var visit =
        raw == null ? _memoryVisit : jsonDecode(raw) as Map<String, dynamic>;
    final age =
        now.difference(DateTime.fromMillisecondsSinceEpoch(visit?['at'] ?? 0));
    Future<void> save(Map<String, dynamic> data) async {
      _memoryVisit = data;
      await prefs?.setString(_lastKey, jsonEncode(data));
    }

    final previous = visit?['target'] as Map<String, dynamic>?;
    if (target != null &&
        (!mapEquals(target, previous) || age >= const Duration(seconds: 30))) {
      visit = {
        'target': target,
        'visitId': const Uuid().v4(),
        'at': now.millisecondsSinceEpoch
      };
    } else if (visit == null || visit['visitId'] == null) {
      return;
    } else if (age > const Duration(days: 30) ||
        age.isNegative ||
        (visit['member'] != null && visit['member'] != member)) {
      _memoryVisit = null;
      await prefs?.remove(_lastKey);
      return;
    }
    // A delayed retry may bind an existing click but must not create a fresh
    // click days after the original navigation lost connectivity.
    final claimOnly = visit['opened'] == true ||
        (target == null && age > const Duration(minutes: 2));
    if (claimOnly && member == null) return;
    if (member != null) visit['member'] = member;
    await save(visit);
    await _deliver({
      'action': claimOnly ? 'claim' : 'open',
      if (visit['target'] != null)
        ...Map<String, String>.from(visit['target'])
      else
        'shareId': visit['shareId'] as String,
      'visitId': visit['visitId'],
      'visitorId': _visitor(prefs),
    }, member);
    // Erase the private claim token once bound; keep only the reload guard.
    await save(member == null
        ? {...visit, 'opened': true}
        : {'target': visit['target'], 'at': visit['at']});
  }
}
