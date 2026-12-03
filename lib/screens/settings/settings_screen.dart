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
import 'package:permission_handler/permission_handler.dart';
import '../../main.dart';

class SettingsScreen extends StatefulWidget {
  static const String id = 'settings_screen';
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool autoConnect = true;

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
                                  'Send up to 3 notifications per sound event, about 15 seconds apart.',
                            ),
                            SettingsSelection<Duration>(
                              assetName: 'help',
                              title: 'Time between events',
                              description:
                                  'Minimum gap between separate sound events from the same Jack Jack.',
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
