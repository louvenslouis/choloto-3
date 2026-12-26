import 'dart:async';
import 'dart:convert';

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
      if (user == null || user.uid != member || user.isAnonymous) return;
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

  Future<String> _installation() async {
    if (_id != null) return _id!;
    final prefs = await SharedPreferences.getInstance();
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

  Future<void> _record() {
    if (!_resolved || !_foreground) return _pending;
    final now = _now();
    if (!_guest &&
        _last != null &&
        now.difference(_last!) < const Duration(minutes: 1) &&
        now.hour == _last!.hour) {
      return _pending;
    }
    final member = _member;
    final guest = _guest;
    _guest = false;
    _last = now;
    // Serialize startup, guest selection and login even on a slow first launch.
    return _pending = _pending.then((_) async {
      try {
        await _send(await _installation(), guest, member);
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
