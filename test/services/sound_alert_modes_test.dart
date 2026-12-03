import 'package:flutter_test/flutter_test.dart';
import 'package:jackjack/main.dart' as app;
import 'package:jackjack/services/alert_recorder.dart';
import 'package:jackjack/services/alert_settings.dart';
import 'package:jackjack/services/notification_history.dart';
import '../support/app_test_harness.dart';

void main() {
  final harness = AppTestHarness()..install();

  AlertRecorder recorder({bool reload = false}) => AlertRecorder(
    app.prefs,
    now: () => harness.now,
    reloadBeforeEvent: reload,
  );

  for (final repeat in [false, true]) {
    test(
      'a full event sends the expected number of alerts with repeat=$repeat',
      () async {
        if (repeat) {
          await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
        }
        final receiver = recorder();
        final start = harness.now;
        final sentAt = <int>[];
        for (var second = 0; second < 120; second += 3) {
          harness.now = start.add(Duration(seconds: second));
          final before = harness.shownNotifications.length;
          await receiver.sound(deviceA, 'Nursery', 1);
          if (harness.shownNotifications.length > before) sentAt.add(second);
        }
        expect(sentAt, repeat ? [0, 15, 30] : [0]);
        expect(
          NotificationHistory.read(app.prefs, now: harness.now),
          hasLength(1),
        );
      },
    );
  }

  for (final option in AlertSettings.timeoutOptions.entries) {
    test('separate events respect a ${option.key} gap', () async {
      await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
      await app.prefs.setString(AlertSettings.timeoutKey, option.key);
      final receiver = recorder();
      final start = harness.now;
      await receiver.sound(deviceA, 'Nursery', 1);
      await receiver.sound(deviceA, 'Nursery', 0);
      harness.now = start.add(option.value - const Duration(milliseconds: 1));
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNull);
      harness.now = start.add(option.value);
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNull);
      await receiver.sound(deviceA, 'Nursery', 0);
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNotNull);
      expect(harness.shownNotifications, hasLength(2));
      expect(
        NotificationHistory.read(app.prefs, now: harness.now),
        hasLength(2),
      );
    });
  }

  test(
    'reminder count and spacing survive owner handoff, with no catch-up burst',
    () async {
      await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
      var receiver = recorder();
      final start = harness.now;
      await receiver.sound(deviceA, 'Nursery', 1);

      receiver = recorder(reload: true);
      harness.now = start.add(const Duration(seconds: 19));
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNull);
      expect(harness.shownNotifications, hasLength(2));

      receiver = recorder();
      harness.now = start.add(const Duration(seconds: 33));
      await receiver.sound(deviceA, 'Nursery', 1);
      expect(harness.shownNotifications, hasLength(2));
      harness.now = start.add(const Duration(seconds: 34));
      await receiver.sound(deviceA, 'Nursery', 1);
      expect(harness.shownNotifications, hasLength(3));
      harness.now = start.add(const Duration(seconds: 49));
      await receiver.sound(deviceA, 'Nursery', 1);
      expect(harness.shownNotifications, hasLength(3));
    },
  );

  test('enabling repeats during an event applies to the next event', () async {
    final receiver = recorder();
    await receiver.sound(deviceA, 'Nursery', 1);
    await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
    harness.now = harness.now.add(const Duration(seconds: 15));
    await receiver.sound(deviceA, 'Nursery', 1);
    expect(harness.shownNotifications, hasLength(1));

    await receiver.sound(deviceA, 'Nursery', 0);
    await receiver.sound(deviceA, 'Nursery', 1);
    harness.now = harness.now.add(const Duration(seconds: 15));
    await receiver.sound(deviceA, 'Nursery', 1);
    expect(harness.shownNotifications, hasLength(3));
  });

  test('muting a category cancels reminders and keeps history', () async {
    await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
    final receiver = recorder();
    await receiver.sound(deviceA, 'Nursery', 1);
    await app.prefs.setBool(AlertKind.soundThreshold.preferenceKey, false);
    harness.now = harness.now.add(const Duration(seconds: 15));
    await receiver.sound(deviceA, 'Nursery', 1);
    await app.prefs.setBool(AlertKind.soundThreshold.preferenceKey, true);
    harness.now = harness.now.add(const Duration(seconds: 15));
    await receiver.sound(deviceA, 'Nursery', 1);
    expect(harness.shownNotifications, hasLength(1));
    expect(NotificationHistory.read(app.prefs, now: harness.now), hasLength(1));
  });

  test(
    'saved legacy window suppresses a duplicate and expires after a missed end',
    () async {
      final start = harness.now;
      await app.prefs.setString(
        'alert_window_$deviceA',
        start.toIso8601String(),
      );
      await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
      final receiver = recorder(reload: true);
      harness.now = start.add(const Duration(seconds: 121));
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNull);
      expect(harness.shownNotifications, isEmpty);
      harness.now = start.add(const Duration(seconds: 122));
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNotNull);
      expect(harness.shownNotifications, hasLength(1));
    },
  );

  test(
    'invalid flags, corrupt timestamps and clock rollback recover safely',
    () async {
      await app.prefs.setString('alert_window_$deviceA', 'bad data');
      final receiver = recorder();
      expect(await receiver.sound(deviceA, 'Nursery', 99), isNull);
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNotNull);

      harness.now = harness.now.subtract(const Duration(hours: 1));
      expect(await receiver.sound(deviceA, 'Nursery', 1), isNotNull);
      expect(harness.shownNotifications, hasLength(2));
    },
  );

  test('reminders, forgetting and battery episodes are independent', () async {
    await app.prefs.setBool(AlertSettings.repeatAlertsKey, true);
    final receiver = recorder(reload: true);
    await receiver.sound(deviceA, 'Nursery', 1);
    await receiver.sound(deviceB, 'Office', 1);
    await app.prefs.setBool('forgotten_$deviceA', true);
    harness.now = harness.now.add(const Duration(seconds: 15));
    await receiver.sound(deviceA, 'Nursery', 1);
    await receiver.sound(deviceB, 'Office', 1);
    await receiver.battery(deviceB, 'Office', 19);
    await receiver.battery(deviceB, 'Office', 18);

    expect(harness.shownNotifications, hasLength(4));
    expect(harness.shownNotifications.last['title'], 'Low Battery');
    expect(NotificationHistory.read(app.prefs, now: harness.now), hasLength(3));
  });

  test('clearing history does not create a new firmware event', () async {
    final receiver = recorder();
    await receiver.sound(deviceA, 'Nursery', 1);
    await app.prefs.remove('notifications');
    harness.now = harness.now.add(const Duration(seconds: 30));
    expect(await receiver.sound(deviceA, 'Nursery', 1), isNull);
    expect(harness.shownNotifications, hasLength(1));
    expect(NotificationHistory.read(app.prefs, now: harness.now), isEmpty);
  });
}
