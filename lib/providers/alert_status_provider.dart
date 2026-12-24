import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/main.dart';
import 'package:jackjack/services/alert_settings.dart';

/// App-level switches only. The OS permission, Bluetooth link and current
/// reading each have independent state.
final alertStatusProvider = Provider.family<String?, String>((ref, id) {
  final settings = AlertSettings(prefs);
  if (!settings.enabled(AlertKind.soundThreshold)) {
    return 'Sound threshold alerts are off in Settings';
  }
  if (!settings.canNotify(AlertKind.soundThreshold, id)) {
    return 'Alerts are off for this device';
  }
  if (prefs.getBool('${id}s') == false) return 'Vibration only for this device';
  return null;
});
