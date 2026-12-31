import 'package:choloto/services/vip_clock.dart';
import 'package:flutter_test/flutter_test.dart';

VipClock installVipClock({
  required Future<DateTime> Function(String) fetch,
  Duration Function()? elapsed,
}) {
  final previous = VipClock.instance;
  final clock = VipClock.instance = VipClock(fetch: fetch, elapsed: elapsed);
  addTearDown(() {
    VipClock.instance = previous;
    clock.dispose();
  });
  return clock;
}
