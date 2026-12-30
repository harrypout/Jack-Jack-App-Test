import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jackjack/main.dart' as app;
import 'package:jackjack/models/alert_target.dart';
import 'package:jackjack/services/alert_settings.dart';
import 'package:jackjack/utils/notification_manager.dart';
import '../support/app_test_harness.dart';

void main() {
  final harness = AppTestHarness()..install();
  Future<void> alert(String device) => NotificationManager.instance
      .showThresholdAlert(deviceId: device, deviceName: device);

  test('Android uses the same alert audio as the iOS bundle', () {
    for (final kind in AlertKind.values) {
      final name = '${kind.soundName}.wav';
      final ios = File('ios/Runner/$name').readAsBytesSync();
      final android =
          File('android/app/src/main/res/raw/$name').readAsBytesSync();
      expect(
        listEquals(ios, android),
        isTrue,
        reason: 'Audio mismatch for $name',
      );
    }
  });

  test(
    'test alerts use the normal channel without adding history or a cooldown',
    () async {
      await NotificationManager.instance.showTestAlert(deviceA);
      final shown = harness.shownNotifications.single;
      expect(shown['title'], contains('test alert'));
      expect(
        (shown['platformSpecifics'] as Map)['sound'],
        'jackjack_sound_threshold.wav',
      );
      expect(AlertTarget.decode(shown['payload'] as String?), isNull);
      expect(app.prefs.getStringList('notifications'), isNull);
      expect(app.prefs.getString('alert_window_$deviceA'), isNull);
      await app.prefs.setBool(AlertKind.soundThreshold.preferenceKey, false);
      await NotificationManager.instance.showTestAlert(deviceA);
      expect(harness.shownNotifications, hasLength(1));
    },
  );
  test(
    'sound, battery and connection taps carry the device identity',
    () async {
      final manager = NotificationManager.instance;
      await manager.showThresholdAlert(
        deviceId: deviceA,
        deviceName: 'Room',
        eventId: 'alert-a',
      );
      await manager.showLowBatteryAlert(
        deviceId: deviceB,
        deviceName: 'Room',
        battery: 12,
        eventId: 'alert-b',
      );
      await manager.showDisconnectionAlert(
        deviceId: deviceA,
        deviceName: 'Room',
      );
      final routes =
          harness.shownNotifications
              .map((n) => AlertTarget.decode(n['payload'] as String?))
              .toList();
      expect(routes.map((r) => r?.deviceId), [deviceA, deviceB, deviceA]);
      expect(routes.map((r) => r?.eventId), ['alert-a', 'alert-b', null]);
      for (final payload in [null, '', 'legacy', '[]', '{"device":42}']) {
        expect(AlertTarget.decode(payload), isNull);
      }
    },
  );
  for (final result in [false, null]) {
    test('Android still reports initialization failure for $result', () async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      harness.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (_) async => result,
      );
      await expectLater(
        NotificationManager.instance.initializePlugin(),
        result == null ? throwsA(isA<TypeError>()) : throwsStateError,
      );
    });
  }

  test(
    'rapid alerts get distinct IDs and cannot overwrite the background-service ID',
    () async {
      await alert(deviceA);
      await alert(deviceB);
      final ids = harness.shownNotifications.map((n) => n['id']).toList();
      expect(ids, hasLength(2));
      expect(ids.toSet(), hasLength(2));
      expect(ids, isNot(contains(888)));
    },
  );
  test(
    'iOS uses one bundled sound per category and each switch is independent',
    () async {
      final manager = NotificationManager.instance;
      final send = <AlertKind, Future<void> Function()>{
        AlertKind.soundThreshold: () => alert(deviceA),
        AlertKind.connected:
            () => manager.showConnectionAlert(
              deviceId: deviceA,
              deviceName: deviceA,
            ),
        AlertKind.disconnected:
            () => manager.showDisconnectionAlert(
              deviceId: deviceA,
              deviceName: deviceA,
            ),
        AlertKind.lowBattery:
            () => manager.showLowBatteryAlert(
              deviceId: deviceA,
              deviceName: deviceA,
              battery: 15,
            ),
      };
      await app.prefs.setString('thresholdSound', 'Ping');
      for (final kind in AlertKind.values) {
        await send[kind]!();
        final notification = harness.shownNotifications.last;
        final details = notification['platformSpecifics'] as Map;
        expect(notification['body'], contains(deviceA));
        expect(details['presentAlert'], isTrue);
        expect(details['presentSound'], isTrue);
        expect(details['sound'], '${kind.soundName}.wav');
      }
      expect(harness.shownNotifications, hasLength(4));
      for (final kind in AlertKind.values) {
        final count = harness.shownNotifications.length;
        await app.prefs.setBool(kind.preferenceKey, false);
        await send[kind]!();
        expect(harness.shownNotifications, hasLength(count));
        final another = AlertKind.values.firstWhere((other) => other != kind);
        await send[another]!();
        expect(harness.shownNotifications, hasLength(count + 1));
        await app.prefs.setBool(kind.preferenceKey, true);
      }
    },
  );
  test(
    'one disabled device does not suppress another device’s alert',
    () async {
      await app.prefs.setBool('${deviceA}s', false);
      await app.prefs.setBool('${deviceA}v', false);
      await alert(deviceB);
      expect(harness.shownNotifications, hasLength(1));
      final details =
          harness.shownNotifications.single['platformSpecifics'] as Map;
      expect(details['presentSound'], isTrue);
    },
  );
  test(
    'Android notification keeps its configured sound and vibration channel',
    () async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await app.prefs.setString('thresholdSound', 'Ping');
      await alert(deviceA);
      final details =
          harness.shownNotifications.single['platformSpecifics'] as Map;
      expect(details['channelId'], 'jackjack_sound_threshold_sound_vibrate');
      expect(details['playSound'], isTrue);
      expect(details['enableVibration'], isTrue);
    },
  );
}
