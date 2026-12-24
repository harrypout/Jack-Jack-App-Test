import 'dart:async';
import 'package:jackjack/models/alert_target.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:jackjack/services/alert_settings.dart';
import 'package:jackjack/utils/device_display_name.dart';
import 'package:permission_handler/permission_handler.dart';
import '../main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

class NotificationManager {
  static final NotificationManager _instance = NotificationManager._();
  static NotificationManager get instance => _instance;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  final tapped = ValueNotifier<AlertTarget?>(null);
  bool _checkedLaunch = false;

  void _open(String? payload) {
    final target = AlertTarget.decode(payload);
    if (target != null) tapped.value = target;
  }

  Future<void> checkLaunch() async {
    if (_checkedLaunch) return;
    _checkedLaunch = true;
    try {
      final launch =
          await _notificationsPlugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true && tapped.value == null) {
        _open(launch?.notificationResponse?.payload);
      }
    } catch (error) {
      _checkedLaunch = false;
      debugPrint('Launch notification unavailable: ${error.runtimeType}');
    }
  }

  // Monotonic id: DateTime.now().millisecond is 0-999 and repeats every
  // second, so two alerts close together (or a second apart) got the same id
  // and the newer notification silently replaced the older one.
  //
  // Seeded from wall-clock (masked to stay well inside Android's signed
  // 32-bit id range) so ids also don't repeat across app relaunches while
  // older alerts are still in the notification shade.
  int _nextNotificationId = DateTime.now().millisecondsSinceEpoch & 0x3fffffff;

  int _allocateNotificationId() {
    _nextNotificationId = (_nextNotificationId + 1) & 0x3fffffff;
    // 888 is reserved by the background service's persistent foreground
    // notification (background_service_manager.dart); posting an alert with
    // the same id would replace it.
    if (_nextNotificationId == 888) _nextNotificationId++;
    return _nextNotificationId;
  }

  NotificationManager._();

  /// Initialize the notifications plugin (fast, no user interaction).
  Future<void> initializePlugin() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/launcher_icon');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    final initialized = await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (response) => _open(response.payload),
    );
    // On iOS this result reports notification permission, not plugin setup.
    // With permission prompts disabled above, the native plugin returns false
    // after successful initialization. Permission is checked separately.
    // Platform exceptions still propagate on both platforms.
    if (defaultTargetPlatform == TargetPlatform.android &&
        initialized != true) {
      throw StateError('Notification initialization failed');
    }
    _initialized = true;
  }

  /// Request notification permission from the OS (may show dialog).
  Future<bool> requestPermission() async =>
      (await Permission.notification.request()).isGranted;

  /// Full initialization (permission + plugin). Kept for backward compatibility.
  Future<void> initialize() async {
    await requestPermission();
    await initializePlugin();
  }

  Future<void> _showDeviceAlert(
    AlertKind kind, {
    required String deviceId,
    required String title,
    required String body,
    String? eventId,
    bool preview = false,
    SharedPreferences? preferences,
  }) async {
    final prefs = preferences ?? app.prefs;
    if (!AlertSettings(prefs).canNotify(kind, deviceId)) return;
    final sound = prefs.getBool('${deviceId}s') ?? true;
    final vibration = prefs.getBool('${deviceId}v') ?? true;
    if (!_initialized) await initializePlugin();

    // Android keeps channel behaviour after creation. Use a separate channel
    // for each alert and each combination of the saved per-device settings.
    final soundMode = sound ? 'sound' : 'silent';
    final vibrationMode = vibration ? 'vibrate' : 'no_vibration';
    final channelId = 'jackjack_${kind.id}_${soundMode}_$vibrationMode';
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        kind.label,
        importance: Importance.high,
        priority: Priority.high,
        enableVibration: vibration,
        playSound: sound,
        sound:
            sound ? RawResourceAndroidNotificationSound(kind.soundName) : null,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: sound,
        sound: sound ? '${kind.soundName}.wav' : null,
      ),
    );
    await _notificationsPlugin.show(
      _allocateNotificationId(),
      title,
      body,
      details,
      payload: preview ? null : AlertTarget(deviceId, eventId).encode(),
    );
  }

  Future<void> showTestAlert(String deviceId) => _showDeviceAlert(
    AlertKind.soundThreshold,
    deviceId: deviceId,
    title: 'Jack Jack test alert',
    body: 'This is a test of your phone notifications.',
    preview: true,
  );

  Future<void> showThresholdAlert({
    String? eventId,
    required String deviceId,
    required String deviceName,
    SharedPreferences? preferences,
  }) => _showDeviceAlert(
    AlertKind.soundThreshold,
    deviceId: deviceId,
    eventId: eventId,
    title: 'Sound Alert',
    body: 'Sound level exceeded on ${displayDeviceName(deviceName)}',
    preferences: preferences,
  );

  Future<void> showDisconnectionAlert({
    required String deviceId,
    required String deviceName,
    SharedPreferences? preferences,
  }) => _showDeviceAlert(
    AlertKind.disconnected,
    deviceId: deviceId,
    title: 'Device Alert',
    body: '${displayDeviceName(deviceName)} was disconnected',
    preferences: preferences,
  );

  Future<void> showConnectionAlert({
    required String deviceId,
    required String deviceName,
    SharedPreferences? preferences,
  }) => _showDeviceAlert(
    AlertKind.connected,
    deviceId: deviceId,
    title: 'Device Alert',
    body: '${displayDeviceName(deviceName)} was connected',
    preferences: preferences,
  );

  Future<void> showLowBatteryAlert({
    required String deviceId,
    required String deviceName,
    required int battery,
    String? eventId,
    SharedPreferences? preferences,
  }) => _showDeviceAlert(
    AlertKind.lowBattery,
    deviceId: deviceId,
    eventId: eventId,
    title: 'Low Battery',
    body: '${displayDeviceName(deviceName)} reports about $battery% battery',
    preferences: preferences,
  );
}
