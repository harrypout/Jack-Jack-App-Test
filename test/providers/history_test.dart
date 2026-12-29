import 'package:flutter_test/flutter_test.dart';
import 'package:jackjack/main.dart' as app;
import 'package:jackjack/providers/last_recorded_alert_provider.dart';
import 'package:jackjack/models/notification_sf.dart';
import 'package:jackjack/providers/notifications_provider.dart';
import '../support/app_test_harness.dart';

void main() {
  final harness = AppTestHarness()..install();
  NotificationSF event(String id, {DateTime? time}) => NotificationSF(
    id: id,
    device: 'Nursery',
    value: 1,
    createdAt: time ?? harness.now,
  );

  test(
    'badge tracks viewed event IDs and last sound survives relaunch but not clear',
    () async {
      final first = harness.container();
      final saved = first.read(notificationsProvider.notifier);
      final sound = NotificationSF(
        device: 'Nursery',
        deviceId: deviceA,
        value: 1,
        createdAt: harness.now,
      );
      await saved.addNotification(sound);
      expect(first.read(hasUnreadAlertsProvider), true);
      await saved.markViewed();
      expect(first.read(hasUnreadAlertsProvider), false);
      final second = harness.container();
      expect(second.read(hasUnreadAlertsProvider), false);
      expect(second.read(lastRecordedAlertProvider(deviceA)), harness.now);
      final history = second.read(notificationsProvider.notifier);
      await history.addNotification(
        NotificationSF(
          device: 'Travel cot',
          deviceId: deviceB,
          kind: 'battery',
          value: 14,
          createdAt: harness.now,
        ),
      );
      expect(second.read(hasUnreadAlertsProvider), true);
      expect(second.read(lastRecordedAlertProvider(deviceB)), isNull);
      await history.clearAll();
      expect(second.read(lastRecordedAlertProvider(deviceA)), isNull);
      expect(second.read(hasUnreadAlertsProvider), false);
    },
  );

  test('history starts empty on a new installation', () {
    expect(harness.history(harness.container()), isEmpty);
  });
  test('saved events survive provider recreation and appear newest first', () {
    final first = harness.container();
    first.read(notificationsProvider.notifier).addNotification(event('older'));
    first.read(notificationsProvider.notifier).addNotification(event('newer'));
    expect(harness.history(first).map((e) => e.id), ['newer', 'older']);
    final reopened = harness.container();
    expect(harness.history(reopened).map((e) => e.id), ['newer', 'older']);
  });
  test(
    'clear history removes persisted events without removing device settings',
    () async {
      await app.prefs.setStringList('pairedDevicesUUID', [deviceA]);
      final container = harness.container();
      container
          .read(notificationsProvider.notifier)
          .addNotification(event('one'));
      container.read(notificationsProvider.notifier).clearAll();
      expect(harness.history(container), isEmpty);
      expect(harness.history(harness.container()), isEmpty);
      expect(app.prefs.getStringList('pairedDevicesUUID'), [deviceA]);
    },
  );
  test(
    'event serialization preserves ID, unicode device name and timestamp',
    () {
      final original = NotificationSF(
        id: 'event-123',
        device: 'Jack’s room 💤',
        value: 1,
        createdAt: DateTime.utc(2026, 9, 13, 10, 20, 30),
      );
      final restored = NotificationSF.fromString(original.toString());
      expect(restored.toJson(), original.toJson());
    },
  );
  test('legacy records without a timestamp can still be read', () {
    final record = NotificationSF.fromJson({
      'id': 'old',
      'device': 'Jack Jack',
      'value': 1,
    });
    expect(record.id, 'old');
    expect(record.device, 'Jack Jack');
    expect(record.createdAt, isA<DateTime>());
  });
  test('JJ-14: one malformed record does not hide valid history', () async {
    await app.prefs.setStringList('notifications', [
      event('first').toString(),
      'not valid JSON',
      event('last').toString(),
    ]);
    expect(harness.history(harness.container()).map((e) => e.id), [
      'last',
      'first',
    ]);
  });
  test('JJ-14: history retains at most the newest 1000 records', () async {
    await app.prefs.setStringList('notifications', [
      for (var i = 0; i < 1000; i++) event('event-$i').toString(),
    ]);
    final container = harness.container();
    container
        .read(notificationsProvider.notifier)
        .addNotification(event('newest'));
    final records = harness.history(container);
    expect(records, hasLength(1000));
    expect(records.first.id, 'newest');
    expect(records.any((e) => e.id == 'event-0'), isFalse);
    expect(app.prefs.getStringList('notifications'), hasLength(1000));
  });
  test(
    'JJ-14: history expires just after the 30-day boundary on add and reload',
    () async {
      final cutoff = harness.now.subtract(const Duration(days: 30));
      await app.prefs.setStringList('notifications', [
        event(
          'expired',
          time: cutoff.subtract(const Duration(microseconds: 1)),
        ).toString(),
        event('at cutoff', time: cutoff).toString(),
      ]);
      final container = harness.container();
      final notifications = container.read(notificationsProvider.notifier);
      await notifications.addNotification(event('new'));
      expect(harness.history(container).map((e) => e.id), ['new', 'at cutoff']);
      expect(app.prefs.getStringList('notifications'), hasLength(2));
      harness.now = harness.now.add(const Duration(microseconds: 1));
      await notifications.reload();
      expect(harness.history(container).map((e) => e.id), ['new']);
      expect(app.prefs.getStringList('notifications'), hasLength(1));
    },
  );
}
