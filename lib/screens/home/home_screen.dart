import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:jackjack/providers/connected_devices_provider.dart';
import 'package:jackjack/providers/navigation_provider.dart';
import 'package:jackjack/providers/notifications_provider.dart';
import 'package:jackjack/providers/selected_device_provider.dart';
import 'package:jackjack/screens/home/widgets/selected_device_widget.dart';
import 'package:jackjack/screens/notifications/notification_screen.dart';
import 'package:jackjack/utils/color_manager.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_background.dart';
import 'package:jackjack/widgets/ble_eyebrow.dart';
import 'package:jackjack/widgets/ble_home_screen_device.dart';
import 'package:jackjack/widgets/monitoring_readiness.dart';

class HomeScreen extends ConsumerStatefulWidget {
  static const String id = 'home_screen';
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final devices = ref.watch(connectedDevicesProvider);
    final selected = ref.watch(selectedDeviceProvider);
    final unread = ref.watch(hasUnreadAlertsProvider);
    void showMeter() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    }

    ref.listen(openedAlertProvider, (_, next) {
      if (next != null) showMeter();
    });
    ref.listen(selectedDeviceProvider, (previous, next) {
      if (previous != null && previous != next) {
        ref.read(openedAlertProvider.notifier).state = null;
        showMeter();
      }
    });
    return Scaffold(
      body: BLEBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              ThemeManager.horizontalPadding,
              0,
              ThemeManager.horizontalPadding,
              28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Jack Jack',
                        style: ThemeManager.displayTitle,
                      ),
                    ),
                    IconButton(
                      tooltip:
                          unread
                              ? 'Notifications, new alerts'
                              : 'Notifications',
                      onPressed:
                          () => Navigator.pushNamed(
                            context,
                            NotificationScreen.id,
                          ),
                      style: IconButton.styleFrom(
                        backgroundColor: ColorManager.white,
                        side: const BorderSide(color: ColorManager.slate10),
                        minimumSize: const Size.square(48),
                      ),
                      icon: Badge(
                        key: const ValueKey('history-badge'),
                        isLabelVisible: unread,
                        backgroundColor: ColorManager.coralDot,
                        child: SvgPicture.asset(
                          'assets/svgs/notification.svg',
                          width: 21,
                          height: 21,
                          colorFilter: const ColorFilter.mode(
                            ColorManager.slate,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const MonitoringReadiness(),
                if (devices.isEmpty) ...[
                  const SizedBox(height: 36),
                  const Icon(
                    Icons.bluetooth_searching_rounded,
                    size: 44,
                    color: ColorManager.sage,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Connect a Jack Jack',
                    style: ThemeManager.displaySub,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Turn on your device and keep it nearby to start monitoring.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: FilledButton(
                      onPressed:
                          () => ref.read(navigationProvider.notifier).toggle(1),
                      child: const Text('Find a device'),
                    ),
                  ),
                ] else ...[
                  SelectedDeviceHomeWidget(device: devices[selected]),
                  const SizedBox(height: 20),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BLEEyebrow('Devices'),
                  ),
                  const SizedBox(height: 10),
                  for (final entry in devices.entries)
                    Padding(
                      key: ValueKey(entry.key),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: HomeScreenDevice(
                        device: entry.value,
                        isSelected: entry.key == selected,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
