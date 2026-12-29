import 'dart:async';
import 'package:jackjack/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jackjack/models/alert_target.dart';
import 'package:jackjack/models/notification_sf.dart';
import 'package:jackjack/providers/alert_clock_provider.dart';
import 'package:jackjack/services/notification_history.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'notifications_provider.g.dart';

final openedAlertProvider = StateProvider<AlertTarget?>((ref) => null);

final lastSeenAlertProvider = StateProvider<String?>(
  (ref) => prefs.getString('seenEvent'),
);
final hasUnreadAlertsProvider = Provider<bool>((ref) {
  final groups = ref.watch(notificationsProvider);
  if (groups.isEmpty) return false;
  final first = groups.first.notifications.first;
  final seen = ref.watch(lastSeenAlertProvider);
  if (seen != null) return first.id != seen;
  final previous = DateTime.tryParse(
    prefs.getString('notificationsOpened') ?? '',
  );
  return previous == null || first.createdAt.isAfter(previous);
});

enum NotificationGroupType { today, yesterday, lastWeek, lastMonth }

const notificationGroupTypeToString = {
  NotificationGroupType.today: 'Today',
  NotificationGroupType.yesterday: 'Yesterday',
  NotificationGroupType.lastWeek: 'Last Week',
  NotificationGroupType.lastMonth: 'Last Month',
};

@Riverpod(keepAlive: true)
class Notifications extends _$Notifications {
  @override
  List<NotificationGroupModel> build() {
    final now = ref.watch(alertClockProvider)();
    // Enforce storage retention on opening history as well as when adding events.
    unawaited(
      NotificationHistory.prune(
        prefs,
        now: now,
      ).catchError((Object _) => false),
    );
    return _groupNotifications(now);
  }

  List<NotificationGroupModel> _groupNotifications(DateTime now) {
    final groups = <NotificationGroupType, NotificationGroupModel>{};
    final localNow = now.toLocal();
    final today = DateTime.utc(localNow.year, localNow.month, localNow.day);
    for (final item in NotificationHistory.read(prefs, now: now)) {
      final date = item.createdAt.toLocal();
      final days =
          today
              .difference(DateTime.utc(date.year, date.month, date.day))
              .inDays;
      final type =
          days <= 0
              ? NotificationGroupType.today
              : days == 1
              ? NotificationGroupType.yesterday
              : days < 7
              ? NotificationGroupType.lastWeek
              : NotificationGroupType.lastMonth;
      groups
          .putIfAbsent(
            type,
            () => NotificationGroupModel(notifications: [], type: type),
          )
          .notifications
          .add(item);
    }
    return groups.values.toList();
  }

  Future<void> reload() async {
    await prefs.reload();
    final now = ref.read(alertClockProvider)();
    await NotificationHistory.prune(
      prefs,
      now: now,
    ).catchError((Object _) => false);
    state = _groupNotifications(now);
  }

  Future<void> addNotification(NotificationSF notification) async {
    final now = ref.read(alertClockProvider)();
    final write = NotificationHistory.add(prefs, notification, now: now);
    state = _groupNotifications(now);
    if (!await write) throw StateError('Could not save notification history');
  }

  Future<void> markViewed() async {
    if (state.isEmpty) return;
    final first = state.first.notifications.first;
    if (ref.read(lastSeenAlertProvider) == first.id) return;
    ref.read(lastSeenAlertProvider.notifier).state = first.id;
    await prefs.setString('seenEvent', first.id);
    await prefs.setString(
      'notificationsOpened',
      first.createdAt.toIso8601String(),
    );
  }

  Future<void> clearAll() async {
    state = [];
    ref.read(openedAlertProvider.notifier).state = null;
    final cleared = prefs.remove('notifications');
    await prefs.setString(
      'historyGeneration',
      DateTime.now().microsecondsSinceEpoch.toString(),
    );
    await prefs.remove('history_save_error');
    if (!await cleared) throw StateError('Could not clear history');
  }
}

class NotificationGroupModel {
  final List<NotificationSF> notifications;
  final NotificationGroupType type;
  NotificationGroupModel({required this.notifications, required this.type});
}
