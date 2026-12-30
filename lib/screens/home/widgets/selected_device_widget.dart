import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/models/ble_device.dart';
import 'package:jackjack/providers/alert_status_provider.dart';
import 'package:jackjack/providers/connected_devices_provider.dart';
import 'package:jackjack/providers/connected_status_provider.dart';
import 'package:jackjack/providers/device_threshold_provider.dart';
import 'package:jackjack/providers/last_recorded_alert_provider.dart';
import 'package:jackjack/providers/notifications_provider.dart';
import 'package:jackjack/providers/selected_device_provider.dart';
import 'package:jackjack/screens/pairing/widgets/device_info_bottom_sheet.dart';
import 'package:jackjack/services/app_initializer.dart';
import 'package:jackjack/services/device_name_manager.dart';
import 'package:jackjack/utils/color_manager.dart';
import 'package:jackjack/utils/device_display_name.dart';
import 'package:jackjack/utils/status_colors.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_bottom_sheet.dart';
import 'package:jackjack/widgets/ble_device_shape.dart';
import 'package:jackjack/widgets/ble_gauge.dart';

class SelectedDeviceHomeWidget extends ConsumerWidget {
  final BLEDevice? device;
  const SelectedDeviceHomeWidget({super.key, required this.device});

  Future<void> _select(BuildContext context, WidgetRef ref) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => const _DevicePicker(),
    );
    if (!context.mounted ||
        chosen == null ||
        !ref.read(connectedDevicesProvider).containsKey(chosen)) {
      return;
    }
    await ref.read(selectedDeviceProvider.notifier).setSelectedDevice(chosen);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = device;
    if (selected == null) return const SizedBox.shrink();
    final id = selected.device.id;
    final connected = ref.watch(connectedStatusProvider(id));
    final tone = deviceTone(id: id, isPrimary: true, isConnected: connected);
    final threshold = ref.watch(deviceThresholdProvider(id));
    final name = displayDeviceName(
      ref.watch(deviceNamesProvider)[id] ?? selected.device.name,
    );
    final sound = selected.getSoundLevel.data;
    final battery = connected ? selected.getBattery.data : null;
    final phone = ref.watch(phoneAlertsProvider);
    final muted = ref.watch(alertStatusProvider(id));
    final status =
        !connected
            ? 'Monitoring interrupted'
            : muted ??
                (phone.isLoading
                    ? 'Checking phone alerts…'
                    : phone.valueOrNull == true
                    ? 'Sound alerts enabled'
                    : 'Phone alerts unavailable');
    final canSwitch = ref.watch(connectedDevicesProvider).length > 1;
    final opened = ref.watch(openedAlertProvider);
    final event =
        opened?.deviceId == id && opened?.eventId != null
            ? ref
                .watch(notificationsProvider)
                .expand((group) => group.notifications)
                .where(
                  (item) => item.deviceId == id && item.id == opened?.eventId,
                )
                .firstOrNull
            : null;
    return Column(
      children: [
        if (event != null)
          Material(
            color: ColorManager.sageTint20,
            borderRadius: ThemeManager.brLg,
            child: ListTile(
              title: Text(
                event.kind == 'battery'
                    ? 'Low battery · ${event.value}%'
                    : 'Sound alert',
                style: ThemeManager.rowLabel,
              ),
              subtitle: Text(_timestamp(context, event.createdAt)),
              trailing: IconButton(
                tooltip: 'Dismiss event',
                onPressed:
                    () => ref.read(openedAlertProvider.notifier).state = null,
                icon: const Icon(Icons.close),
              ),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: TextButton(
                key: const ValueKey('choose-device'),
                onPressed: canSwitch ? () => _select(context, ref) : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BLEDeviceShape(size: 22, tone: tone),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        name,
                        style: ThemeManager.displaySub.copyWith(
                          color: tone.nameColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (canSwitch)
                      const Icon(
                        Icons.expand_more_rounded,
                        color: ColorManager.slate,
                      ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Manage $name',
              icon: const Icon(Icons.more_horiz, color: ColorManager.slate),
              onPressed:
                  () => BLEBottomSheet.openSheet(
                    context,
                    PairedInfoBottomSheet(device: selected.device),
                    isScrollControlled: true,
                  ),
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 4,
          children: [
            Text(
              connected
                  ? 'Connected'
                  : ref.watch(connectionDesiredProvider(id))
                  ? 'Reconnecting…'
                  : 'Disconnected',
              style: ThemeManager.rowLabel,
            ),
            Text(
              battery is int ? 'Battery est. $battery%' : 'Battery unknown',
              style: ThemeManager.rowLabel.copyWith(
                color:
                    battery is int && battery < 20
                        ? batteryValueColor(battery)
                        : ColorManager.slate80,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        BLEGauge(
          deviceId: id,
          selectedDevice: name,
          showName: false,
          valueStream: connected && sound is Stream<int> ? sound : null,
          selectedValue: threshold,
          lastAlertAt: ref.watch(lastRecordedAlertProvider(id)),
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color:
                connected && muted == null && phone.valueOrNull == true
                    ? ColorManager.sageTint20
                    : ColorManager.coralTint20,
            borderRadius: ThemeManager.brLg,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  !connected
                      ? Icons.bluetooth_disabled
                      : muted == null && phone.valueOrNull == true
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  size: 17,
                  color: ColorManager.slate,
                ),
                const SizedBox(width: 7),
                Flexible(child: Text(status, style: ThemeManager.rowLabel)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _timestamp(BuildContext context, DateTime date) {
    final local = date.toLocal();
    final format = MaterialLocalizations.of(context);
    return '${format.formatShortDate(local)} · ${format.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
  }
}

class _DevicePicker extends ConsumerWidget {
  const _DevicePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = ref.watch(deviceNamesProvider);
    final selected = ref.watch(selectedDeviceProvider);
    final devices = ref.watch(connectedDevicesProvider);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('Choose a device', style: ThemeManager.displaySub),
          ),
          ...devices.entries.map((entry) {
            final id = entry.key;
            final connected = ref.watch(connectedStatusProvider(id));
            final tone = deviceTone(
              id: id,
              isPrimary: id == selected,
              isConnected: connected,
            );
            return ListTile(
              key: ValueKey('pick-$id'),
              leading: BLEDeviceShape(size: 30, tone: tone),
              title: Text(
                displayDeviceName(names[id] ?? entry.value.device.name),
                style: TextStyle(color: tone.nameColor),
              ),
              subtitle: Text(connected ? 'Connected' : 'Disconnected'),
              trailing: id == selected ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(context, id),
            );
          }),
        ],
      ),
    );
  }
}
