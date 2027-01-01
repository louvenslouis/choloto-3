import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Counts foreground visits independently from authentication and profiles.
class AppAudience with WidgetsBindingObserver {
  AppAudience({
    required Future<void> Function(String id, bool guest, String? member) send,
    DateTime Function()? now,
  })  : _send = send,
        _now = now ?? DateTime.now;

  static AppAudience? instance;
  static const _key = 'app_audience_id_v1';
  static const _lastVisitKey = 'app_audience_last_visit_v1';
  final Future<void> Function(String, bool, String?) _send;
  final DateTime Function() _now;
  String? _id;
  String? _member;
  bool _resolved = false;
  bool _guest = false;
  bool _foreground = true;
  DateTime? _last;
  Timer? _timer;
  Future<void> _pending = Future.value();

  static void start() {
    final tracker = instance = AppAudience(send: _post);
    final binding = WidgetsBinding.instance;
    binding.addObserver(tracker);
    tracker.didChangeAppLifecycleState(
        binding.lifecycleState ?? AppLifecycleState.resumed);
  }

  static Future<void> _post(String id, bool guest, String? member) async {
    String? token;
    if (member != null) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.uid != member || user.isAnonymous) {
        throw StateError('Session changed');
      }
      token = await user.getIdToken();
      if (token == null || token.isEmpty) throw StateError('Missing token');
    }
    final response = await http
        .post(
          Uri.https(
              'northamerica-northeast1-${Firebase.app().options.projectId}.cloudfunctions.net',
              '/recordAppVisit'),
          headers: {
            'content-type': 'application/json',
            if (token != null) 'authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'data': {'id': id, 'guest': guest}
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw StateError('Visit unavailable');
  }

  Future<String> _installation(SharedPreferences prefs) async {
    if (_id != null) return _id!;
    final saved = prefs.getString(_key);
    if (saved != null && Uuid.isValidUUID(fromString: saved)) {
      return _id = saved;
    }
    final created = const Uuid().v4();
    await prefs.setString(_key, created);
    return _id = created;
  }

  Future<void> onSession(String? member) {
    if (!_resolved || member != _member) _last = null;
    _resolved = true;
    _member = member;
    if (member != null) _guest = false;
    return _record();
  }

  Future<void> onGuest() {
    _guest = true;
    return _record();
  }

  // The server records activity by Haiti hour, whose boundaries align with UTC.
  bool _recent(DateTime now, DateTime? previous) =>
      previous != null &&
      !now.isBefore(previous) &&
      now.difference(previous) < const Duration(minutes: 1) &&
      now.toUtc().hour == previous.toUtc().hour;

  Future<void> _record() {
    if (!_resolved || !_foreground) return _pending;
    final now = _now();
    if (!_guest && _recent(now, _last)) {
      return _pending;
    }
    final member = _member;
    final guest = _guest;
    _guest = false;
    _last = now;
    // Serialize startup, guest selection and login even on a slow first launch.
    return _pending = _pending.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final id = await _installation(prefs);
        // A reload can reach the same server transaction twice. Keep only a
        // local fingerprint, never the member UID or a pending visit.
        final key = sha256
            .convert(utf8.encode(jsonEncode([id, guest, member])))
            .toString();
        if (prefs.get(_lastVisitKey) case [String time, String saved]
            when saved == key) {
          final previous = DateTime.tryParse(time);
          if (_recent(now, previous)) {
            if (identical(_last, now)) _last = previous;
            return;
          }
        }
        await _send(id, guest, member);
        try {
          await prefs.setStringList(
              _lastVisitKey, [now.toUtc().toIso8601String(), key]);
        } catch (_) {
          // Local storage failure must not retry an acknowledged visit.
        }
      } catch (_) {
        // A visit must never interrupt startup, sign-in or guest navigation.
        if (_member == member) {
          _last = null;
          _guest = _guest || guest;
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) return;
    unawaited(_record());
    _timer = Timer.periodic(
        const Duration(minutes: 10), (_) => unawaited(_record()));
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
