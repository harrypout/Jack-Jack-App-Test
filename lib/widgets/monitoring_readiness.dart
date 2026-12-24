import 'package:flutter/material.dart';
import 'package:jackjack/main.dart';
import 'package:jackjack/providers/notifications_provider.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/services/app_initializer.dart';
import 'package:jackjack/services/app_lifecycle_manager.dart';
import 'package:permission_handler/permission_handler.dart';

class MonitoringReadiness extends ConsumerWidget {
  const MonitoringReadiness({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(notificationsProvider);
    final init = ref.watch(appInitializerProvider);
    final bluetooth = ref.watch(bleStatusNotifierProvider);
    final phoneAlerts = ref.watch(phoneAlertsProvider);
    final background = ref.watch(backgroundMonitoringSetupProvider);
    final monitoringError = ref.watch(monitoringErrorProvider);
    final deliveryError =
        prefs.getString('notification_delivery_error') == null
            ? null
            : 'A phone notification could not be delivered. Check phone settings and retry setup.';
    final historyMessage =
        prefs.getBool('history_save_error') == true
            ? 'Alert history could not be saved. Check available phone storage.'
            : null;
    final bluetoothMessage =
        init.hasError
            ? 'Bluetooth setup could not start. Tap Retry to check again.'
            : init.valueOrNull == false || bluetooth == BleStatus.unauthorized
            ? 'Bluetooth access is required to connect to your Jack Jack.'
            : bluetooth == BleStatus.poweredOff
            ? 'Turn on Bluetooth to connect to your Jack Jack.'
            : bluetooth == BleStatus.unsupported
            ? 'Bluetooth monitoring is unavailable on this phone.'
            : init.valueOrNull != true
            ? 'Checking Bluetooth permissions…'
            : bluetooth != BleStatus.ready
            ? 'Waiting for Bluetooth to become available…'
            : null;
    final alertMessage =
        phoneAlerts.hasError
            ? 'Phone alerts could not start. Sound events still appear in history while connected.'
            : phoneAlerts.valueOrNull == false
            ? 'Phone notifications are off. Sound events still appear in history while connected.'
            : deliveryError;
    final message =
        bluetoothMessage ??
        monitoringError ??
        (background.hasError
            ? 'Background monitoring could not start. Keep Jack Jack open and tap Retry.'
            : alertMessage ?? historyMessage);
    if (message == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            if (!init.isLoading)
              Wrap(
                children: [
                  TextButton(
                    onPressed: () async {
                      final retryBluetooth = init.valueOrNull != true;
                      if (retryBluetooth) {
                        await ref.read(appInitializerProvider.notifier).retry();
                      }
                      if (!context.mounted) return;
                      if (background.hasError) {
                        ref.invalidate(backgroundMonitoringSetupProvider);
                      }
                      if (retryBluetooth || monitoringError != null) {
                        AppLifecycleManager.active?.retry();
                      }
                      await ref.read(phoneAlertsProvider.notifier).retry();
                    },
                    child: const Text('Retry'),
                  ),
                  TextButton(
                    onPressed: openAppSettings,
                    child: const Text('Phone settings'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
