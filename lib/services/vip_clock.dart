import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

/// One fresh Firebase Auth timestamp shared by every VIP surface.
/// No profile fetch, persisted offset or device-time fallback.
class VipClock extends ChangeNotifier with WidgetsBindingObserver {
  VipClock({
    Future<DateTime> Function(String uid)? fetch,
    Duration Function()? elapsed,
    DateTime Function()? wallTime,
  })  : _fetch = fetch ?? _fetchTime,
        _elapsed = elapsed ?? _startTimer(),
        _wallTime = wallTime ?? DateTime.now;

  static VipClock instance = VipClock();

  static Duration Function() _startTimer() {
    final timer = Stopwatch()..start();
    return () => timer.elapsed;
  }

  /// Start before Firestore listeners attach. A slow or offline refresh can
  /// finish in the background without blocking the rest of the app.
  Future<void> start() {
    final user = FirebaseAuth.instance.currentUser;
    return onSession(user == null || user.isAnonymous ? null : user.uid)
        .timeout(const Duration(seconds: 2), onTimeout: () {});
  }

  static Future<DateTime> _fetchTime(String uid) async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null || user.isAnonymous || user.uid != uid) {
      throw StateError('No matching session');
    }
    // A cached token can be almost an hour old. Only a forced refresh gives
    // us a new issuance time (iat). authTime stays at the original sign-in.
    final result = await user.getIdTokenResult(true);
    final current = auth.currentUser;
    if (current == null ||
        current.isAnonymous ||
        current.uid != uid ||
        result.claims?['sub'] != uid) {
      throw StateError('Session changed');
    }
    final issued = result.issuedAtTime?.toUtc();
    if ((result.token?.isEmpty ?? true) ||
        issued == null ||
        issued.millisecondsSinceEpoch <= 0) {
      throw const FormatException('Invalid token issuance time');
    }
    // iat is rounded down to whole seconds. Use the upper bound so that a
    // new free profile with end_sub = serverTimestamp() cannot briefly look
    // paid and open the prediction and payment listeners.
    return issued.add(const Duration(seconds: 1));
  }

  final Future<DateTime> Function(String) _fetch;
  final Duration Function() _elapsed;
  final DateTime Function() _wallTime;
  String? _uid;
  int _generation = 0;
  DateTime? _origin;
  Future<void>? _pending;
  Timer? _retry;
  int _failures = 0;
  ({Duration ticks, DateTime wall})? _background;

  bool get failed => _failures > 0 && _pending == null;
  DateTime? get now =>
      _pending == null && !failed ? _origin?.add(_elapsed()) : null;

  Future<void> onSession(String? uid) {
    if (uid == _uid) return _pending ?? Future.value();
    _generation++;
    _retry?.cancel();
    _pending = null;
    _failures = 0;
    _origin = null;
    _uid = uid;
    if (uid != null) return refresh();
    notifyListeners();
    return Future.value();
  }

  Future<void> refresh() {
    final uid = _uid;
    if (uid == null) return Future.value();
    if (_pending != null) return _pending!;
    _retry?.cancel();
    final request = _pending = _sync(uid, _generation);
    notifyListeners();
    return request;
  }

  Future<void> _sync(String uid, int generation) async {
    try {
      // Count transit time too. Waiting for a slow response must not extend VIP.
      final started = _elapsed();
      final sample = await Future.sync(() => _fetch(uid))
          .timeout(const Duration(seconds: 10));
      if (_generation != generation) return;
      final origin = sample.toUtc().subtract(started);
      // A slower response must never reactivate an expired subscription.
      if (_origin == null || origin.isAfter(_origin!)) _origin = origin;
      _failures = 0;
    } catch (_) {
      if (_generation != generation) return;
      _failures++;
      if (_background == null) {
        final delay = switch (_failures) { 1 => 15, 2 => 60, _ => 300 };
        _retry = Timer(Duration(seconds: delay), refresh);
      }
    }
    _pending = null;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _background ??= (ticks: _elapsed(), wall: _wallTime());
      _retry?.cancel();
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    final background = _background;
    _background = null;
    if (_uid == null || background == null) return;
    final elapsed = _elapsed() - background.ticks;
    // Some monotonic clocks stop in deep sleep. Wall time can only invalidate
    // a sample and request Firebase again, never determine VIP access.
    final drift = (_wallTime().difference(background.wall) - elapsed).abs();
    if (drift > const Duration(seconds: 1)) {
      _generation++;
      _pending = null;
      unawaited(refresh());
    } else if (failed) {
      unawaited(refresh());
    } else {
      notifyListeners();
    }
  }

  /// Re-evaluate locally on sync, expiry and optional display updates.
  /// Browser timers have a limited range, so re-arm long subscriptions daily.
  Stream<DateTime?> watch(DateTime? expiration, {Duration? interval}) =>
      Stream.multi((events) {
        Timer? timer;
        void update() {
          timer?.cancel();
          final time = now;
          events.add(time);
          if (expiration == null || time == null) return;
          final remaining = expiration.difference(time);
          if (remaining <= Duration.zero) return;
          final limit = interval ?? const Duration(days: 1);
          final delay = remaining < limit ? remaining : limit;
          timer = Timer(
              Duration(milliseconds: (delay.inMicroseconds + 999) ~/ 1000),
              update);
        }

        addListener(update);
        events.onCancel = () {
          removeListener(update);
          timer?.cancel();
        };
        update();
      });

  @override
  void dispose() {
    _generation++;
    _retry?.cancel();
    super.dispose();
  }
}

/// Keeps an already open Firestore subtree mounted but inaccessible during
/// revalidation. A cold start cannot mount it before a trusted sample arrives.
class VipTimeBuilder extends StatefulWidget {
  const VipTimeBuilder({
    super.key,
    required this.expiration,
    required this.builder,
    this.interval,
    this.unavailableBuilder,
  });

  final DateTime? expiration;
  final Duration? interval;
  final Widget Function(BuildContext, DateTime?) builder;
  final WidgetBuilder? unavailableBuilder;

  @override
  State<VipTimeBuilder> createState() => _VipTimeBuilderState();
}

class _VipTimeBuilderState extends State<VipTimeBuilder> {
  late final _clock = VipClock.instance;
  late Stream<DateTime?> _stream = _watch();
  Widget? _verified;

  Stream<DateTime?> _watch() =>
      _clock.watch(widget.expiration, interval: widget.interval);

  @override
  void didUpdateWidget(VipTimeBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expiration != oldWidget.expiration ||
        widget.interval != oldWidget.interval) {
      _stream = _watch();
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DateTime?>(
        stream: _stream,
        builder: (context, _) {
          final time = _clock.now;
          final unavailable = widget.unavailableBuilder;
          if (unavailable == null) return widget.builder(context, time);
          if (time != null) _verified = widget.builder(context, time);
          return Stack(fit: StackFit.passthrough, children: [
            Visibility(
              visible: time != null,
              maintainState: true,
              child: _verified ?? const SizedBox.shrink(),
            ),
            if (time == null) unavailable(context),
          ]);
        },
      );
}
