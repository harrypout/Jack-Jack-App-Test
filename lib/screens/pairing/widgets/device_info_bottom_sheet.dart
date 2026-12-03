import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/providers/connected_status_provider.dart';
import 'package:jackjack/providers/device_threshold_provider.dart';
import 'package:jackjack/screens/pairing/pods/available_devices.dart';
import 'package:jackjack/screens/pairing/widgets/rename_device_dialog.dart';
import 'package:jackjack/services/device_name_manager.dart';
import 'package:jackjack/utils/device_display_name.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_bottom_sheet.dart';

class PairedInfoBottomSheet extends ConsumerWidget {
  final DiscoveredDevice device;
  const PairedInfoBottomSheet({super.key, required this.device});

  Future<void> _forget(BuildContext context, WidgetRef ref, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Forget $name?'),
            content: const Text(
              'Jack Jack will stop reconnecting to this device. You can pair it again later.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep device'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Forget'),
              ),
            ],
          ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(deviceManagerProvider.notifier).forgetDevice(device.id);
      if (context.mounted) Navigator.pop(context);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not forget the device. Try again.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threshold = ref.watch(deviceThresholdProvider(device.id));
    final connected = ref.watch(connectedStatusProvider(device.id));
    final names = ref.watch(deviceNamesProvider);
    final name = displayDeviceName(names[device.id] ?? device.name);

    return BLEBottomSheet(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(name, style: ThemeManager.displaySub),
            Text(connected ? 'Connected' : 'Disconnected'),
            if (threshold != null) Text('Sound threshold: $threshold dB'),
            const Text(
              'Battery percentage is an estimate. Charging and battery presence are unavailable.',
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed:
                      () => BLEBottomSheet.openSheet(
                        context,
                        RenameDeviceDialog(device: device),
                        isScrollControlled: true,
                      ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Rename'),
                ),
                TextButton.icon(
                  onPressed: () => _forget(context, ref, name),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  icon: const Icon(Icons.link_off),
                  label: const Text('Forget device'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
