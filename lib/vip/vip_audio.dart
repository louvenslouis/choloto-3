import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as db;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '/backend/schema/prediction_record.dart';
import '/services/vip_clock.dart';
import '/services/voice_screen_lock.dart';

/// Only this small descriptor travels with the latest prediction and history.
class VipAudioInfo {
  const VipAudioInfo(this.id, this.lengthMs, this.peaks);

  final String id;
  final int lengthMs;
  final List<int> peaks;

  static VipAudioInfo? parse(Object? data) {
    if (data is! Map) return null;
    final id = data['id'], length = data['duration_ms'], wave = data['wave'];
    if (id is! String ||
        !RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(id) ||
        length is! int ||
        length <= 0 ||
        length > 180000 ||
        wave is! String ||
        wave.length > 128) {
      return null;
    }
    try {
      final peaks = base64Decode(wave);
      return peaks.isEmpty ? null : VipAudioInfo(id, length, peaks);
    } on FormatException {
      return null;
    }
  }

  Future<VipAudioClip> load(PredictionRecord prediction) async {
    final snapshot = await prediction.reference
        .collection('vipAudio')
        .doc('voice')
        .get(const db.GetOptions(source: db.Source.server));
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return download(prediction.reference.id, snapshot.data(),
        bucket: Firebase.app().options.storageBucket, token: token);
  }

  // Never use a download URL stored in Firestore. Each request carries the
  // current user's ID token and is checked by Storage against the active clip.
  Future<VipAudioClip> download(String predictionId, Map<String, dynamic>? data,
      {required String? bucket, required String? token}) async {
    final path = 'vipAudio/$predictionId/$id.mp3';
    if (data?['id'] != id ||
        data?['path'] != path ||
        !RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(predictionId) ||
        bucket == null ||
        bucket.isEmpty ||
        token == null ||
        token.isEmpty) {
      throw const FormatException('vip-audio');
    }
    final uri = Uri(
      scheme: 'https',
      host: 'firebasestorage.googleapis.com',
      pathSegments: ['v0', 'b', bucket, 'o', path],
      queryParameters: {'alt': 'media'},
    );
    final response = await http.get(uri, headers: {
      'Authorization': 'Firebase $token',
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200 ||
        response.headers['content-type']?.split(';').first != 'audio/mpeg' ||
        response.bodyBytes.isEmpty ||
        response.bodyBytes.length > 950000) {
      throw const FormatException('vip-audio');
    }
    final raw = data?['cues'];
    final cues = <String, int>{};
    if (raw is Map) {
      for (final name in const [
        'favori',
        'soutni',
        'boloto',
        'mariage',
        'chif3',
        'chif4',
        'extra'
      ]) {
        final start = raw[name];
        if (start is int && start >= 0 && start < lengthMs) cues[name] = start;
      }
    }
    return VipAudioClip(response.bodyBytes, cues);
  }
}

class VipAudioClip {
  const VipAudioClip(this.bytes, this.cues);
  final Uint8List bytes;
  final Map<String, int> cues;

  String? sectionAt(int position) {
    String? section;
    var last = -1;
    for (final cue in cues.entries) {
      if (cue.value > last && cue.value <= position) {
        last = cue.value;
        section = cue.key;
      }
    }
    return section;
  }
}

/// One session per prediction revision. Never share prepared bytes across users.
class VipAudioController extends ChangeNotifier {
  VipAudioController(
      {required this.info,
      required this.load,
      this.expires,
      this.playerFactory}) {
    if (expires != null) {
      _expiry = VipClock.instance.watch(expires).listen((now) {
        if (_disposed) return;
        if (expired) {
          pause();
          // A recheck suspends playback. Keep an already prepared clip until
          // expiry is confirmed, without downloading its descriptor again.
          if (now != null) _release();
        }
        notifyListeners();
      });
    }
  }

  final VipAudioInfo info;
  final DateTime? expires;
  final Future<VipAudioClip> Function() load;
  final AudioPlayer Function()? playerFactory;
  final section = ValueNotifier<String?>(null);
  static VipAudioController? _active;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  StreamSubscription<DateTime?>? _expiry;
  AudioPlayer? _player;
  VipAudioClip? _clip;
  bool playing = false, loading = false, error = false;
  int positionMs = 0;
  int _generation = 0;
  bool _disposed = false;
  bool get expired {
    final now = VipClock.instance.now;
    return expires != null && (now == null || !expires!.isAfter(now));
  }

  void _emit() {
    if (_disposed) return;
    VoiceScreenLock.instance.setPlaying(this, playing);
    section.value = playing ? _clip?.sectionAt(positionMs) : null;
    notifyListeners();
  }

  void pause() {
    if (_active == this) _active = null;
    if (!playing && !loading) return;
    _generation++;
    if (loading) {
      _release();
    } else {
      unawaited(_player?.pause().catchError((Object _) {}));
    }
    playing = loading = false;
    _emit();
  }

  void _release() {
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _subscriptions.clear();
    unawaited(_player?.dispose().catchError((Object _) {}));
    _player = null;
    _clip = null;
  }

  void _failed() {
    if (_disposed) return;
    _generation++;
    if (_active == this) _active = null;
    playing = loading = false;
    error = true;
    _release();
    _emit();
  }

  void _listen(AudioPlayer player) {
    _subscriptions.add(player.onPositionChanged.listen((position) {
      if (!playing || _player != player) return;
      positionMs = position.inMilliseconds.clamp(0, info.lengthMs);
      _emit();
    }, onError: (Object _) => _failed()));
    _subscriptions.add(player.onPlayerComplete.listen((_) {
      if (_player != player) return;
      if (_active == this) _active = null;
      playing = loading = false;
      positionMs = 0;
      _emit();
    }, onError: (Object _) => _failed()));
    _subscriptions.add(
        player.eventStream.listen((_) {}, onError: (Object _) => _failed()));
  }

  Future<void> toggle() async {
    if (playing || loading) {
      pause();
      return;
    }
    if (expired || _disposed) return;
    _active?.pause();
    _active = this;
    final generation = ++_generation;
    bool current() =>
        !_disposed && generation == _generation && _active == this && !expired;
    loading = true;
    error = false;
    _emit();
    var preparedNow = false;
    try {
      if (_player == null) {
        final clip = await load();
        if (!current()) return;
        _clip = clip;
        final player = _player = playerFactory?.call() ?? AudioPlayer();
        _listen(player);
        await player.setReleaseMode(ReleaseMode.stop);
        if (!current()) return;
        await player.setSource(BytesSource(clip.bytes, mimeType: 'audio/mpeg'));
        if (!current()) return;
        if (positionMs > 0) {
          await player.seek(Duration(milliseconds: positionMs));
        }
        preparedNow = true;
      }
      if (!current()) return;
      await _player!.resume();
      if (!current()) return;
      playing = true;
      loading = false;
      _emit();
    } catch (_) {
      if (!current()) return;
      if (preparedNow) {
        // Some browsers require a fresh gesture after the network round trip.
        // Keep the prepared source for one direct retry without a second read.
        loading = false;
        error = true;
        _active = null;
        _emit();
      } else {
        _failed();
      }
    }
  }

  Future<void> seek(int ms) async {
    final player = _player;
    if (loading || player == null || expired) return;
    positionMs = ms.clamp(0, info.lengthMs - 1);
    _emit();
    try {
      await player.seek(Duration(milliseconds: positionMs));
    } catch (_) {
      if (player == _player) _failed();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    VoiceScreenLock.instance.setPlaying(this, false);
    if (_active == this) _active = null;
    unawaited(_expiry?.cancel());
    _release();
    section.dispose();
    super.dispose();
  }
}

typedef VipAudioBuilder = Widget Function(VipAudioController? audio);

/// The keyed child disposes playback on replacement, sign-out or access change.
Widget withVipAudio(PredictionRecord prediction, VipAudioBuilder builder,
    {DateTime? expires, String? userId}) {
  final info = VipAudioInfo.parse(prediction.snapshotData['vip_audio']);
  if (info == null) return builder(null);
  return _VoiceSession(
    key: ValueKey((userId, prediction.reference.path, info.id, expires)),
    create: () => VipAudioController(
        info: info, load: () => info.load(prediction), expires: expires),
    builder: builder,
  );
}

class _VoiceSession extends StatefulWidget {
  const _VoiceSession({super.key, required this.create, required this.builder});
  final VipAudioController Function() create;
  final VipAudioBuilder builder;

  @override
  State<_VoiceSession> createState() => _VoiceSessionState();
}

class _VoiceSessionState extends State<_VoiceSession>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  late final _audio = widget.create();
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    final enabled = TickerMode.valuesOf(context).enabled;
    if (!current || !enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            (!TickerMode.valuesOf(context).enabled ||
                ModalRoute.isCurrentOf(context) == false)) {
          _audio.pause();
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _audio.pause();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.builder(_audio);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _audio.dispose();
    super.dispose();
  }
}
