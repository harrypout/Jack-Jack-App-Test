import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/providers/notifications_provider.dart';

/// Derived from retained sound events so relaunch, background sync and clearing
/// history all use the same source. A battery warning is never a sound event.
final lastRecordedAlertProvider = Provider.family<DateTime?, String>((ref, id) {
  for (final group in ref.watch(notificationsProvider)) {
    for (final event in group.notifications) {
      if (event.deviceId == id && event.kind == 'sound') return event.createdAt;
    }
  }
  return null;
});
