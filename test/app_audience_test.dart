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
