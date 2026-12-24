import 'dart:convert';
import 'package:jackjack/models/notification_sf.dart';

/// Route by stable device ID, never by a display name or list index.
class AlertTarget {
  final String deviceId;
  final String? eventId;
  const AlertTarget(this.deviceId, [this.eventId]);
  static AlertTarget? fromEvent(NotificationSF event) =>
      event.deviceId == null ? null : AlertTarget(event.deviceId!, event.id);

  String encode() =>
      jsonEncode({'device': deviceId, if (eventId != null) 'event': eventId});

  static AlertTarget? decode(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final data = jsonDecode(payload);
      if (data is! Map || data['device'] is! String) return null;
      final id = data['device'] as String;
      final event = data['event'];
      if (id.trim().isEmpty || (event != null && event is! String)) return null;
      return AlertTarget(id, event as String?);
    } on FormatException {
      return null;
    }
  }
}
