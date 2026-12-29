import 'package:jackjack/screens/contact_us/contact_us_screen.dart';
import 'package:jackjack/services/alert_settings.dart';
import 'package:jackjack/screens/faq/faq_screen.dart';
import 'package:jackjack/screens/settings/widgets/settings_item.dart';
import 'package:jackjack/screens/settings/widgets/settings_section.dart';
import 'package:jackjack/utils/color_manager.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_background.dart';
import 'package:jackjack/screens/settings/widgets/settings_selection.dart';
import 'package:jackjack/widgets/ble_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/providers/alert_status_provider.dart';
import 'package:jackjack/providers/connected_devices_provider.dart';
import 'package:jackjack/providers/selected_device_provider.dart';
import 'package:jackjack/services/app_initializer.dart';
import 'package:jackjack/services/device_name_manager.dart';
import 'package:jackjack/utils/device_display_name.dart';
import 'package:jackjack/utils/notification_manager.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../main.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  static const String id = 'settings_screen';
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool autoConnect = true;
  bool _testing = false;

  Future<void> _testAlert(String id) async {
    if (_testing) return;
    setState(() => _testing = true);
    String? issue = ref.read(alertStatusProvider(id));
    var showSettings = issue == null;
    try {
      if (issue == null) {
        final allowed = await ref.read(phoneAlertsProvider.future);
        if (!mounted) return;
        if (allowed) {
          issue = ref.read(alertStatusProvider(id));
          if (issue == null) {
            await NotificationManager.instance.showTestAlert(id);
          } else {
            showSettings = false;
          }
        } else {
          issue = 'Allow notifications for Jack Jack in your phone settings.';
        }
      }
    } catch (_) {
      issue =
          'Could not send the test alert. Check your phone settings and try again.';
    }
    if (!mounted) return;
    setState(() => _testing = false);
    await showDialog<void>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            scrollable: true,
            title: Text(
              issue == null ? 'Did you hear it?' : 'Test alert unavailable',
            ),
            content: Text(
              issue ??
                  'If you didn’t hear the test, check notification sounds, volume, Silent Mode and Focus or Do Not Disturb.',
            ),
            actions: [
              if (showSettings)
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialog);
                    openAppSettings();
                  },
                  child: const Text('Phone settings'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Done'),
              ),
            ],
          ),
    );
  }

  @override
  void initState() {
    super.initState();
    setState(() {
      autoConnect = prefs.getBool("autoConnect") ?? true;
    });
  }

  Widget _alertSwitch({
    required String title,
    required String preference,
    required bool value,
    String? description,
  }) {
    void save(bool enabled) {
      prefs.setBool(preference, enabled);
      ref.invalidate(alertStatusProvider);
      setState(() {});
    }

    return MergeSemantics(
      child: SettingsItem(
        assetName: 'sound',
        title: title,
        description: description,
        iconColor: ColorManager.yellowIcon,
        trailing: BLEToggle(value: value, onChanged: save),
        onTap: () => save(!value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alerts = AlertSettings(prefs);
    final selected = ref.watch(selectedDeviceProvider);
    final device =
        selected == null ? null : ref.watch(connectedDevicesProvider)[selected];
    final name =
        device == null
            ? null
            : displayDeviceName(
              ref.watch(deviceNamesProvider)[selected] ?? device.device.name,
            );
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: BLEBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ThemeManager.horizontalPadding,
                  vertical: 8,
                ),
                child: Text("Settings", style: ThemeManager.displayTitle),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ThemeManager.horizontalPadding,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        SettingsSection(
                          section: "General",
                          divider: false,
                          accentDot: ColorManager.sage,
                          children: [
                            SettingsItem(
                              assetName: "bluetooth",
                              title: "BLE Auto Connect",
                              iconColor: ColorManager.sage,
                              trailing: BLEToggle(
                                value: autoConnect,
                                onChanged: (value) {
                                  setState(() {
                                    autoConnect = value;
                                  });
                                  prefs.setBool("autoConnect", value);
                                },
                              ),
                              onTap: () {
                                bool value = !autoConnect;
                                setState(() {
                                  autoConnect = value;
                                });
                                prefs.setBool("autoConnect", value);
                              },
                            ),
                          ],
                        ),
                        SettingsSection(
                          section: 'Notifications',
                          accentDot: ColorManager.yellowDot,
                          children: [
                            SettingsItem(
                              assetName: 'sound',
                              title: 'Send test alert',
                              description:
                                  name == null
                                      ? 'Check your phone’s sound threshold notifications.'
                                      : 'Check sound threshold notifications for $name.',
                              iconColor: ColorManager.yellowIcon,
                              onTap:
                                  _testing
                                      ? null
                                      : () => _testAlert(
                                        selected ?? 'phone-preview',
                                      ),
                            ),
                            for (final kind in AlertKind.values)
                              _alertSwitch(
                                title: kind.label,
                                preference: kind.preferenceKey,
                                value: alerts.enabled(kind),
                              ),
                            _alertSwitch(
                              title: 'Repeat sound alerts',
                              preference: AlertSettings.repeatAlertsKey,
                              value: alerts.repeatAlerts,
                              description:
                                  'Send up to 3 notifications about 15 seconds apart. Reminders refer to the original event, even if the room is quiet.',
                            ),
                            SettingsSelection<Duration>(
                              assetName: 'help',
                              title: 'Time between events',
                              description:
                                  'Minimum gap between separate alerts from one device. Some devices group sound into two-minute events.',
                              iconColor: ColorManager.yellowIcon,
                              options: AlertSettings.timeoutOptions,
                              value: alerts.notificationTimeout,
                              onSelected: (duration) {
                                if (duration == null) return;
                                final choice = AlertSettings
                                    .timeoutOptions
                                    .entries
                                    .firstWhere(
                                      (entry) => entry.value == duration,
                                    );
                                prefs.setString(
                                  AlertSettings.timeoutKey,
                                  choice.key,
                                );
                                setState(() {});
                              },
                            ),
                            SettingsItem(
                              assetName: 'help',
                              title: 'Phone notification settings',
                              description:
                                  'Turn off Silent Mode and check the notification volume to hear alerts. Focus or Do Not Disturb may also silence them.',
                              iconColor: ColorManager.yellowIcon,
                              onTap: openAppSettings,
                            ),
                          ],
                        ),
                        SettingsSection(
                          section: "Support",
                          accentDot: ColorManager.coralDot,
                          children: [
                            SettingsItem(
                              assetName: "help",
                              title: "Help",
                              iconColor: ColorManager.coralIcon,
                              onTap: () {
                                Navigator.pushNamed(context, FAQScreen.id);
                              },
                            ),
                            SettingsItem(
                              assetName: "contact-us",
                              title: "TestFlight Feedback",
                              iconColor: ColorManager.coralIcon,
                              onTap: () {
                                Navigator.pushNamed(
                                  context,
                                  ContactUsScreen.id,
                                );
                              },
                            ),
                          ],
                        ),
                        SettingsSection(
                          section: "About App",
                          accentDot: ColorManager.sage,
                          children: [
                            SettingsItem(
                              assetName: "app-info",
                              title: "App Info",
                              iconColor: ColorManager.sage,
                              onTap:
                                  () => showAboutDialog(
                                    context: context,
                                    applicationName: 'Jack Jack',
                                    children: [
                                      const Text(
                                        'Bluetooth sound monitoring for your Jack Jack. Sound levels and alert history stay on your phone. For this test release, use TestFlight to view build details and send feedback.',
                                      ),
                                    ],
                                  ),
                            ),
                            // SettingsItem(
                            //   assetName: "share",
                            //   title: "Share with Friends",
                            //   onTap: () {},
                            // ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
