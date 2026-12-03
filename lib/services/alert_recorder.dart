import 'dart:convert';
import 'package:jackjack/utils/device_display_name.dart';
import 'package:flutter/foundation.dart';
import 'package:jackjack/models/notification_sf.dart';
import 'package:jackjack/services/alert_settings.dart';
import 'package:jackjack/services/notification_history.dart';
import 'package:jackjack/utils/notification_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Used by both BLE owners. Persisted per-device state survives app/service
/// handoffs and relaunches; the firmware's 120-second latch remains unchanged.
class AlertRecorder {
  // The firmware sends 0 when its 120-second window ends. If that packet is
  // lost across a handoff/relaunch, do not suppress future events forever.
  // Allow one second for its audio-loop timing before expiring the marker.
  static const _windowRecoveryAge = Duration(minutes: 2, seconds: 1);
  final SharedPreferences preferences;
  final DateTime Function() now;
  final bool reloadBeforeEvent;
  Future<void> _pending = Future.value();
  AlertRecorder(
    this.preferences, {
    DateTime Function()? now,
    this.reloadBeforeEvent = false,
  }) : now = now ?? DateTime.now;

  Future<void> drain() => _pending;
  Future<void> refresh() async {
    await _serialize(() async {
      await preferences.reload();
      return null;
    });
  }

  Future<void> _deliver(Future<void> Function() show) async {
    try {
      await show();
      await preferences.remove('notification_delivery_error');
    } catch (error) {
      // History remains available even if the operating system rejects delivery.
      await preferences.setString(
        'notification_delivery_error',
        error.toString(),
      );
      debugPrint('Phone notification failed: $error');
    }
  }

  bool _allowed(String id) =>
      preferences.getBool('user_disconnected_$id') != true &&
      preferences.getBool('forgotten_$id') != true;
  String _name(String id, String fallback) {
    try {
      return displayDeviceName(
        (jsonDecode(preferences.getString('device_names') ?? '{}') as Map)[id]
                as String? ??
            fallback,
      );
    } on Object {
      return displayDeviceName(fallback);
    }
  }

  Future<NotificationSF?> _serialize(
    Future<NotificationSF?> Function() action,
  ) {
    final result = _pending.then((_) async {
      if (reloadBeforeEvent) await preferences.reload();
      return action();
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _showSoundAlert(String id, String name) => _deliver(
    () => NotificationManager.instance.showThresholdAlert(
      deviceId: id,
      deviceName: name,
      preferences: preferences,
    ),
  );

  Future<NotificationSF?> sound(
    String id,
    String name,
    int flag,
  ) => _serialize(() async {
    if ((flag != 0 && flag != 1) || !_allowed(id)) return null;
    final windowKey = 'alert_window_$id';
    if (flag == 0) {
      await preferences.remove(windowKey);
      return null;
    }

    final time = now();
    final settings = AlertSettings(preferences);
    final window = _SoundAlertWindow.decode(preferences.getString(windowKey));
    if (window != null && window.isActive(time, _windowRecoveryAge)) {
      final nextReminder = window.nextReminder;
      if (nextReminder == null) return null;
      if (!settings.repeatAlerts ||
          !settings.canNotify(AlertKind.soundThreshold, id)) {
        await preferences.setString(
          windowKey,
          _SoundAlertWindow(window.start).encode(),
        );
      } else if (!time.isBefore(nextReminder)) {
        // Count before presentation so an uncertain OS response cannot
        // cause a duplicate during the next BLE callback or handoff.
        await preferences.setString(
          windowKey,
          _SoundAlertWindow(
            window.start,
            reminders: window.reminders - 1,
            lastNotice: time,
          ).encode(),
        );
        if (_allowed(id)) await _showSoundAlert(id, _name(id, name));
      }
      return null;
    }

    final lastKey = 'last_alert_$id';
    final last = DateTime.tryParse(preferences.getString(lastKey) ?? '');
    if (last != null &&
        !time.isBefore(last) &&
        time.difference(last) < settings.notificationTimeout) {
      await preferences.setString(windowKey, _SoundAlertWindow(time).encode());
      return null;
    }

    final event = NotificationSF(
      deviceId: id,
      device: _name(id, name),
      value: 1,
      createdAt: time,
    );
    if (!await NotificationHistory.add(preferences, event, now: time)) {
      throw StateError('Could not save alert');
    }
    final canNotify = settings.canNotify(AlertKind.soundThreshold, id);
    await preferences.setString(
      windowKey,
      _SoundAlertWindow(
        time,
        reminders:
            canNotify && settings.repeatAlerts
                ? AlertSettings.reminderCount
                : 0,
        lastNotice: time,
      ).encode(),
    );
    await preferences.setString(lastKey, time.toIso8601String());
    if (_allowed(id) && canNotify) await _showSoundAlert(id, event.device);
    return event;
  });

  Future<NotificationSF?> battery(String id, String name, int value) =>
      _serialize(() async {
        if (!_allowed(id) || value < 0 || value > 100) return null;
        final key = 'low_battery_$id';
        if (value >= 25) {
          await preferences.remove(key);
          return null;
        }
        if (value >= 20 || preferences.getBool(key) == true) return null;
        final time = now();
        final event = NotificationSF(
          deviceId: id,
          device: _name(id, name),
          value: value,
          kind: 'battery',
          createdAt: time,
        );
        if (!await NotificationHistory.add(preferences, event, now: time)) {
          throw StateError('Could not save battery warning');
        }
        await preferences.setBool(key, true);
        if (_allowed(id) &&
            AlertSettings(preferences).canNotify(AlertKind.lowBattery, id)) {
          await _deliver(
            () => NotificationManager.instance.showLowBatteryAlert(
              deviceId: id,
              deviceName: event.device,
              battery: value,
              preferences: preferences,
            ),
          );
        }
        return event;
      });
}

/// One firmware event. ISO timestamps written by older app builds still
/// suppress duplicate first alerts, with no reminders carried over.
class _SoundAlertWindow {
  final DateTime start;
  final int reminders;
  final DateTime? lastNotice;

  const _SoundAlertWindow(this.start, {this.reminders = 0, this.lastNotice});

  DateTime? get nextReminder =>
      reminders > 0 ? lastNotice?.add(AlertSettings.repeatInterval) : null;

  bool isActive(DateTime now, Duration maxAge) =>
      !now.isBefore(start) && now.difference(start) <= maxAge;

  String encode() => jsonEncode({
    'start': start.toIso8601String(),
    'reminders': reminders,
    'lastNotice': lastNotice?.toIso8601String(),
  });

  static _SoundAlertWindow? decode(String? value) {
    if (value == null) return null;
    final legacyStart = DateTime.tryParse(value);
    if (legacyStart != null) return _SoundAlertWindow(legacyStart);
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      final start = DateTime.parse(data['start'] as String);
      final reminders = data['reminders'] as int;
      final lastNotice = data['lastNotice'] as String?;
      return _SoundAlertWindow(
        start,
        reminders: reminders.clamp(0, AlertSettings.reminderCount),
        lastNotice: lastNotice == null ? null : DateTime.tryParse(lastNotice),
      );
    } on Object {
      return null;
    }
  }
}
