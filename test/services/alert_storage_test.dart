import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:jackjack/main.dart' as app;
import 'package:jackjack/models/alert_target.dart';
import 'package:jackjack/services/alert_recorder.dart';
import 'package:jackjack/services/notification_history.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../support/app_test_harness.dart';

class UnreliableStorage extends Fake implements SharedPreferences {
  bool reject = true;
  bool throwsOnSave = false;
  bool failAll = false;
  Completer<bool>? delay;
  @override
  bool? getBool(String key) => app.prefs.getBool(key);
  @override
  String? getString(String key) => app.prefs.getString(key);
  @override
  List<String>? getStringList(String key) => app.prefs.getStringList(key);
  @override
  Future<bool> remove(String key) =>
      failAll ? Future.value(false) : app.prefs.remove(key);
  @override
  Future<bool> setBool(String key, bool value) =>
      failAll ? Future.value(false) : app.prefs.setBool(key, value);
  @override
  Future<bool> setString(String key, String value) =>
      failAll ? Future.value(false) : app.prefs.setString(key, value);
  @override
  Future<bool> setStringList(String key, List<String> value) async {
    if (throwsOnSave) throw StateError('history error');
    if (delay != null) return delay!.future;
    if (reject) return false;
    return app.prefs.setStringList(key, value);
  }
}

void main() {
  final harness = AppTestHarness()..install();
  for (final throwing in [false, true]) {
    test(
      'rejected history (throws=$throwing) does not suppress or duplicate notices',
      () async {
        final store = UnreliableStorage()..throwsOnSave = throwing;
        final recorder = AlertRecorder(store, now: () => harness.now);
        final event = await recorder.sound(deviceA, 'Nursery', 1);
        final battery = await recorder.battery(deviceA, 'Nursery', 14);
        expect(harness.shownNotifications, hasLength(2));
        expect(app.prefs.getBool('history_save_error'), true);
        expect(NotificationHistory.read(store, now: harness.now), isEmpty);
        expect(await recorder.sound(deviceA, 'Nursery', 1), isNull);
        expect(await recorder.battery(deviceA, 'Nursery', 13), isNull);
        expect(harness.shownNotifications, hasLength(2));
        store
          ..reject = false
          ..throwsOnSave = false;
        await recorder.drain();
        expect(
          NotificationHistory.read(store, now: harness.now).map((e) => e.id),
          unorderedEquals([event!.id, battery!.id]),
        );
        expect(app.prefs.getBool('history_save_error'), isNull);
        expect(harness.shownNotifications, hasLength(2));
      },
    );
  }
  test('clearing history also discards queued history retries', () async {
    final store = UnreliableStorage();
    final recorder = AlertRecorder(store, now: () => harness.now);
    await recorder.sound(deviceA, 'Nursery', 1);
    await app.prefs.setString('historyGeneration', 'after-clear');
    store.reject = false;
    await recorder.drain();
    expect(NotificationHistory.read(store, now: harness.now), isEmpty);
    expect(harness.shownNotifications, hasLength(1));
  });
  test('presentation starts before a slow history write completes', () async {
    final store = UnreliableStorage()..delay = Completer<bool>();
    final pending = AlertRecorder(store).sound(deviceA, 'Nursery', 1);
    await harness.flushEvents();
    expect(harness.shownNotifications, hasLength(1));
    store.delay!.complete(false);
    await pending;
  });
  test(
    'failed reservations preserve repeats and per-device mute in memory',
    () async {
      final store = UnreliableStorage()..failAll = true;
      await app.prefs.setBool('repeatAlerts', true);
      await app.prefs.setBool('${deviceB}s', false);
      await app.prefs.setBool('${deviceB}v', false);
      final recorder = AlertRecorder(store, now: () => harness.now);
      final first = await recorder.sound(deviceA, 'Nursery', 1);
      for (var i = 0; i < 5; i++) {
        await recorder.sound(deviceA, 'Nursery', 1);
        await recorder.sound(deviceB, 'Travel cot', 1);
        await recorder.battery(deviceB, 'Travel cot', 12);
        harness.now = harness.now.add(const Duration(seconds: 15));
      }
      expect(harness.shownNotifications, hasLength(3));
      for (final notification in harness.shownNotifications) {
        final target = AlertTarget.decode(notification['payload'] as String?);
        expect(target?.deviceId, deviceA);
        expect(target?.eventId, first!.id);
      }
    },
  );
}
