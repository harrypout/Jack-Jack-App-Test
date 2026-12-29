import 'package:shared_preferences/shared_preferences.dart';

enum AlertKind {
  soundThreshold('sound_threshold', 'Sound threshold'),
  connected('connected', 'Device connected'),
  disconnected('disconnected', 'Device disconnected'),
  lowBattery('low_battery', 'Low battery');

  const AlertKind(this.id, this.label);

  final String id;
  final String label;

  String get preferenceKey => 'notification_${id}_enabled';
  String get soundName => 'jackjack_$id';
}

/// Shared by the Settings screen and both foreground/background BLE owners.
class AlertSettings {
  static const repeatAlertsKey = 'repeatAlerts';
  static const timeoutKey = 'notificationTimeout';
  static const repeatInterval = Duration(seconds: 15);
  static const reminderCount = 2;
  static const timeoutOptions = {
    '15 seconds': Duration(seconds: 15),
    '30 seconds': Duration(seconds: 30),
    '1 minute': Duration(minutes: 1),
    '2 minutes': Duration(minutes: 2),
  };

  final SharedPreferences preferences;
  const AlertSettings(this.preferences);

  bool get repeatAlerts => preferences.getBool(repeatAlertsKey) ?? false;

  bool enabled(AlertKind kind) =>
      preferences.getBool(kind.preferenceKey) ?? true;

  bool canNotify(AlertKind kind, String deviceId) =>
      enabled(kind) &&
      ((preferences.getBool('${deviceId}s') ?? true) ||
          (preferences.getBool('${deviceId}v') ?? true));

  Duration get notificationTimeout =>
      timeoutOptions[preferences.getString(timeoutKey)] ??
      const Duration(seconds: 15);
}
