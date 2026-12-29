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
    this.onHistoryRecovered,
  }) : now = now ?? DateTime.now;

  // Keep reservations even when the platform store rejects a write. The
  // serialized queue prevents two callbacks from claiming the same event.
  final _unsaved = <String, Object?>{};
  final _history = <String, NotificationSF>{};
  String? _historyGeneration;
  final VoidCallback? onHistoryRecovered;
  Future<void> drain() => _serialize(() async => null);

  Future<void> forget(String id) => _serialize(() async {
    _unsaved.removeWhere((key, _) => key.endsWith('_$id'));
    return null;
  });

  T? _read<T>(String key, T? Function(String) get) =>
      _unsaved.containsKey(key) ? _unsaved[key] as T? : get(key);

  Future<bool> _write(String key, Object? value) async {
    try {
      final write = switch (value) {
        null => preferences.remove(key),
        bool flag => preferences.setBool(key, flag),
        String text => preferences.setString(key, text),
        _ => throw ArgumentError.value(value),
      };
      return await write.timeout(const Duration(seconds: 2));
    } catch (error) {
      debugPrint('Alert state write failed: ${error.runtimeType}');
      return false;
    }
  }

  Future<void> _save(String key, Object? value) async {
    if (await _write(key, value)) {
      _unsaved.remove(key);
    } else {
      _unsaved[key] = value;
    }
  }

  // History failures do not consume a notification or stop monitoring. Retry
  // only persistence, with the original IDs, on subsequent packets and handoff.
  Future<void> _flush([NotificationSF? event]) async {
    // A pending retry must not resurrect a history cleared by the user.
    final generation = preferences.getString('historyGeneration');
    if (generation != _historyGeneration) {
      _history.clear();
      _historyGeneration = generation;
    }
    final retrying = _history.isNotEmpty;
    if (event != null) {
      _history[event.id] = event;
      if (_history.length > 1000) _history.remove(_history.keys.first);
    }
    if (_history.isNotEmpty) {
      var saved = false;
      try {
        saved = await NotificationHistory.addAll(
          preferences,
          _history.values,
          now: now(),
        ).timeout(const Duration(seconds: 2));
      } catch (error) {
        debugPrint('Alert history unavailable: ${error.runtimeType}');
      }
      if (saved) _history.clear();
      if (!saved || preferences.getBool('history_save_error') == true) {
        await _write('history_save_error', saved ? null : true);
      }
    }
    if (retrying && _history.isEmpty) onHistoryRecovered?.call();
  }

  Future<void> _record(
    NotificationSF event,
    Future<void>? presentation,
    Map<String, Object?> changes,
  ) async {
    // Start the phone call before waiting for any storage operation.
    final pending = {..._unsaved, ...changes};
    await Future.wait([
      if (presentation != null) presentation,
      for (final entry in pending.entries) _save(entry.key, entry.value),
      _flush(event),
    ]);
  }

  Future<void> refresh() async {
    await _serialize(() async {
      await preferences.reload();
      return null;
    });
  }

  Future<void> _deliver(Future<void> Function() show) async {
    try {
      await show();
      await _write('notification_delivery_error', null);
    } catch (error) {
      // History remains available even if the operating system rejects delivery.
      await _write('notification_delivery_error', error.toString());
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
      final event = await action();
      if (event == null) {
        await Future.wait([
          if (_history.isNotEmpty) _flush(),
          for (final entry in _unsaved.entries.toList())
            _save(entry.key, entry.value),
        ]);
      }
      return event;
    });
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _showSoundAlert(String id, String name, String? eventId) =>
      _deliver(
        () => NotificationManager.instance.showThresholdAlert(
          deviceId: id,
          deviceName: name,
          eventId: eventId,
          preferences: preferences,
        ),
      );

  Future<NotificationSF?> sound(String id, String name, int flag) =>
      _serialize(() async {
        if ((flag != 0 && flag != 1) || !_allowed(id)) return null;
        final windowKey = 'alert_window_$id';
        if (flag == 0) {
          await _save(windowKey, null);
          return null;
        }

        final time = now();
        final settings = AlertSettings(preferences);
        final window = _SoundAlertWindow.decode(
          _read(windowKey, preferences.getString),
        );
        if (window != null && window.isActive(time, _windowRecoveryAge)) {
          final nextReminder = window.nextReminder;
          if (nextReminder == null) return null;
          if (!settings.repeatAlerts ||
              !settings.canNotify(AlertKind.soundThreshold, id)) {
            await _save(windowKey, _SoundAlertWindow(window.start).encode());
          } else if (!time.isBefore(nextReminder)) {
            // Count before presentation so an uncertain OS response cannot
            // cause a duplicate during the next BLE callback or handoff.
            await _save(
              windowKey,
              _SoundAlertWindow(
                window.start,
                eventId: window.eventId,
                reminders: window.reminders - 1,
                lastNotice: time,
              ).encode(),
            );
            if (_allowed(id)) {
              await _showSoundAlert(id, _name(id, name), window.eventId);
            }
          }
          return null;
        }

        final lastKey = 'last_alert_$id';
        final last = DateTime.tryParse(
          _read(lastKey, preferences.getString) ?? '',
        );
        if (last != null &&
            !time.isBefore(last) &&
            time.difference(last) < settings.notificationTimeout) {
          await _save(windowKey, _SoundAlertWindow(time).encode());
          return null;
        }

        final event = NotificationSF(
          deviceId: id,
          device: _name(id, name),
          value: 1,
          createdAt: time,
        );
        final canNotify = settings.canNotify(AlertKind.soundThreshold, id);
        await _record(
          event,
          canNotify && _allowed(id)
              ? _showSoundAlert(id, event.device, event.id)
              : null,
          {
            windowKey:
                _SoundAlertWindow(
                  time,
                  eventId: event.id,
                  reminders:
                      canNotify && settings.repeatAlerts
                          ? AlertSettings.reminderCount
                          : 0,
                  lastNotice: time,
                ).encode(),
            lastKey: time.toIso8601String(),
          },
        );
        return event;
      });

  Future<NotificationSF?> battery(String id, String name, int value) =>
      _serialize(() async {
        if (!_allowed(id) || value < 0 || value > 100) return null;
        final key = 'low_battery_$id';
        if (value >= 25) {
          await _save(key, null);
          return null;
        }
        if (value >= 20 || _read(key, preferences.getBool) == true) return null;
        final time = now();
        final event = NotificationSF(
          deviceId: id,
          device: _name(id, name),
          value: value,
          kind: 'battery',
          createdAt: time,
        );
        final enabled =
            _allowed(id) &&
            AlertSettings(preferences).canNotify(AlertKind.lowBattery, id);
        await _record(
          event,
          enabled
              ? _deliver(
                () => NotificationManager.instance.showLowBatteryAlert(
                  deviceId: id,
                  deviceName: event.device,
                  battery: value,
                  eventId: event.id,
                  preferences: preferences,
                ),
              )
              : null,
          {key: true},
        );
        return event;
      });
}

/// One firmware event. ISO timestamps written by older app builds still
/// suppress duplicate first alerts, with no reminders carried over.
class _SoundAlertWindow {
  final DateTime start;
  final int reminders;
  final String? eventId;
  final DateTime? lastNotice;

  const _SoundAlertWindow(
    this.start, {
    this.reminders = 0,
    this.lastNotice,
    this.eventId,
  });

  DateTime? get nextReminder =>
      reminders > 0 ? lastNotice?.add(AlertSettings.repeatInterval) : null;

  bool isActive(DateTime now, Duration maxAge) =>
      !now.isBefore(start) && now.difference(start) <= maxAge;

  String encode() => jsonEncode({
    'start': start.toIso8601String(),
    'eventId': eventId,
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
        eventId: data['eventId'] as String?,
        reminders: reminders.clamp(0, AlertSettings.reminderCount),
        lastNotice: lastNotice == null ? null : DateTime.tryParse(lastNotice),
      );
    } on Object {
      return null;
    }
  }
}
