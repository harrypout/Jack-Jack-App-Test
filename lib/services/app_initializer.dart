import 'dart:async';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:jackjack/providers/connected_devices_provider.dart';
import 'package:jackjack/providers/paired_devices.dart';
import 'package:jackjack/services/background_service_manager.dart';
import 'package:jackjack/utils/notification_manager.dart';
import 'package:jackjack/utils/permission_manager.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'app_initializer.g.dart';

class ReadinessChecks {
  final Future<bool> Function(bool request) bluetooth;
  final Future<bool> Function(bool request) notifications;
  final Future<void> Function() initializeNotifications;
  ReadinessChecks({
    required this.bluetooth,
    required this.notifications,
    required this.initializeNotifications,
  });
}

final readinessChecksProvider = Provider<ReadinessChecks>(
  (ref) => ReadinessChecks(
    bluetooth: (request) => PermissionManager.check(request: request),
    notifications:
        (request) =>
            request
                ? NotificationManager.instance.requestPermission()
                : Permission.notification.isGranted,
    initializeNotifications: NotificationManager.instance.initializePlugin,
  ),
);

final backgroundMonitoringSetupProvider = FutureProvider<void>((ref) async {
  final bluetoothGranted = ref.watch(
    appInitializerProvider.select((access) => access.valueOrNull == true),
  );
  if (!bluetoothGranted) return;
  await BackgroundServiceManager.initialize();
  await BackgroundServiceManager.startService();
});

@Riverpod(keepAlive: true)
class AppInitializer extends _$AppInitializer {
  @override
  Future<bool> build() => _checkBluetooth(true);

  Future<bool> _checkBluetooth(bool request) async {
    final checks = ref.read(readinessChecksProvider);
    await PairedDevicesUUID.loadFromPrefs();
    return checks.bluetooth(request);
  }

  Future<void> retry({bool requestPermissions = true}) async {
    if (state.isLoading) return;
    state = const AsyncLoading<bool>().copyWithPrevious(state);
    state = await AsyncValue.guard(() => _checkBluetooth(requestPermissions));
  }
}

@Riverpod(keepAlive: true)
class PhoneAlerts extends _$PhoneAlerts {
  @override
  Future<bool> build() async {
    // Present permission prompts in order. Discovery can start as soon as
    // Bluetooth is granted, even while the phone alert prompt is on screen.
    await ref.read(appInitializerProvider.future);
    return _checkNotifications(true);
  }

  Future<bool> _checkNotifications(bool request) async {
    final checks = ref.read(readinessChecksProvider);
    await checks.initializeNotifications();
    return checks.notifications(request);
  }

  Future<void> retry({bool requestPermissions = true}) async {
    if (state.isLoading) return;
    state = const AsyncLoading<bool>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => _checkNotifications(requestPermissions),
    );
  }
}

@Riverpod(keepAlive: true)
class BleStatusNotifier extends _$BleStatusNotifier {
  @override
  BleStatus build() {
    final ble = ref.read(bleClientProvider);
    final subscription = ble.statusStream.listen(
      (status) {
        state = status;
      },
      onError: (Object _) {
        state = BleStatus.unknown;
      },
    );
    ref.onDispose(subscription.cancel);
    return ble.status;
  }
}
