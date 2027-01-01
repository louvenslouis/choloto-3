import 'package:choloto/services/app_audience.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('one installation survives guest mode, account changes and restart',
      () async {
    final events = <(String, bool, String?)>[];
    AppAudience create() => AppAudience(send: (id, guest, member) async {
          events.add((id, guest, member));
        });
    final tracker = create();
    await tracker.onGuest();
    expect(events, isEmpty);
    await tracker.onSession(null);
    await tracker.onSession(null);
    await tracker.onSession('member');
    await tracker.onSession('other');
    await tracker.onSession(null);
    await create().onSession('member');
    final id = events.first.$1;
    expect(events, [
      (id, true, null),
      (id, false, 'member'),
      (id, false, 'other'),
      (id, false, null),
      (id, false, 'member')
    ]);
  });

  test(
      'a restart reuses only a confirmed visit for the same installation and session',
      () async {
    var now = DateTime.utc(2026, 12, 28, 10, 35, 30);
    final calls = <(bool, String?)>[];
    AppAudience create() => AppAudience(
          now: () => now,
          send: (id, guest, member) async => calls.add((guest, member)),
        );
    await create().onSession('member');
    now = now.add(const Duration(seconds: 50));
    final restored = create();
    await restored.onSession('member');
    expect(calls, [(false, 'member')]);
    now = now.add(const Duration(seconds: 10));
    await restored.onSession('member');
    await create().onSession('other');
    final guest = create();
    await guest.onSession(null);
    await guest.onGuest();
    await guest.onGuest();
    expect(calls, [
      (false, 'member'),
      (false, 'member'),
      (false, 'other'),
      (false, null),
      (true, null),
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('app_audience_id_v1');
    final replacement = create();
    await replacement.onGuest();
    await replacement.onSession(null);
    expect(calls, hasLength(6));
    expect(calls.last, (true, null));
  });

  test(
      'a new hour, an offline visit and a clock rollback never silence retries',
      () async {
    var now = DateTime.utc(2026, 12, 28, 10, 59, 55);
    var attempts = 0;
    Future<void> visit() => AppAudience(
          now: () => now,
          send: (id, guest, member) async {
            attempts++;
            if (attempts == 1) throw StateError('offline');
          },
        ).onSession(null);
    await visit();
    await visit();
    await visit();
    expect(attempts, 2);
    now = now.add(const Duration(seconds: 5));
    await visit();
    expect(attempts, 3);
    now = now.subtract(const Duration(days: 1));
    await visit();
    expect(attempts, 4);
  });

  testWidgets('only refreshes a foreground session every ten minutes',
      (tester) async {
    var sent = 0;
    final tracker = AppAudience(
      now: tester.binding.clock.now,
      send: (id, guest, member) async {
        sent++;
      },
    );
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tracker.onSession('member');
    await tester.pump(const Duration(minutes: 9));
    expect(sent, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(sent, 2);
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump(const Duration(hours: 1));
    expect(sent, 2);
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(sent, 3);
    tracker.dispose();
    await tester.pump(const Duration(hours: 1));
    expect(sent, 3);
  });

  test('ignores background time, retries after offline and resumes on return',
      () async {
    var attempts = 0;
    final tracker = AppAudience(send: (id, guest, member) async {
      attempts++;
      if (attempts == 1) throw StateError('offline');
    });
    addTearDown(tracker.dispose);
    tracker.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tracker.onSession(null);
    expect(attempts, 0);
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tracker.onSession(null);
    expect(attempts, 1);
    await tracker.onSession(null);
    expect(attempts, 2);
    tracker.didChangeAppLifecycleState(AppLifecycleState.hidden);
    await tracker.onSession('member');
    expect(attempts, 2);
    tracker.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tracker.onSession('member');
    expect(attempts, 3);
  });
}
