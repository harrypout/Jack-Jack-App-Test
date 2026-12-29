import 'package:jackjack/main.dart';
import 'package:jackjack/models/alert_target.dart';
import 'package:jackjack/models/notification_sf.dart';
import 'package:jackjack/utils/notification_manager.dart';
import 'package:jackjack/providers/notifications_provider.dart';
import 'package:jackjack/screens/notifications/widgets/notification_item.dart';
import 'package:jackjack/utils/color_manager.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_app_bar.dart';
import 'package:jackjack/widgets/ble_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

class NotificationScreen extends ConsumerStatefulWidget {
  static const String id = 'notification_screen';
  final bool deviceUnavailable;
  const NotificationScreen({super.key, this.deviceUnavailable = false});
  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  late final DateTime readTime =
      DateTime.tryParse(prefs.getString('notificationsOpened') ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);
  String? _latest;
  @override
  Widget build(BuildContext context) {
    final notificationGroups = ref.watch(notificationsProvider);
    final newest =
        notificationGroups.firstOrNull?.notifications.firstOrNull?.id;
    if (newest != _latest) {
      _latest = newest;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ModalRoute.of(context)?.isCurrent == true &&
            _latest == newest) {
          ref.read(notificationsProvider.notifier).markViewed();
        }
      });
    }
    final flattenedItems = _flattenNotifications(notificationGroups);

    return Scaffold(
      body: BLEBackground(
        child: SafeArea(
          child: Column(
            children: [
              BLEAppBar(
                title: "Notifications",
                leading: SvgPicture.asset(
                  "assets/svgs/arrow-left.svg",
                  width: 24,
                  height: 24,
                  fit: BoxFit.scaleDown,
                ),
                onLeadingTap: () => Navigator.pop(context),
              ),
              if (widget.deviceUnavailable)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'This device is no longer available. You can still view saved alerts.',
                  ),
                ),
              Expanded(
                child:
                    flattenedItems.isEmpty
                        ? const Center(child: Text('No saved alerts'))
                        : ListView.builder(
                          itemCount: flattenedItems.length,
                          itemBuilder: (context, index) {
                            final item = flattenedItems[index];

                            if (item is NotificationHeaderItem) {
                              return _buildHeader(
                                context,
                                ref,
                                item.groupType,
                                item.showClearAll,
                              );
                            } else if (item is NotificationContentItem) {
                              final target = AlertTarget.fromEvent(
                                item.notification,
                              );
                              return InkWell(
                                key: ValueKey(item.notification.id),
                                onTap:
                                    target == null
                                        ? null
                                        : () =>
                                            NotificationManager
                                                .instance
                                                .tapped
                                                .value = target,
                                child: NotificationItem(
                                  item: item.notification,
                                  readTime: readTime,
                                ),
                              );
                            }
                            return SizedBox.shrink();
                          },
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    WidgetRef ref,
    NotificationGroupType type,
    bool showClearAll,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: ThemeManager.horizontalPadding),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            notificationGroupTypeToString[type]!.toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 14,
              color: ColorManager.tertiaryText,
            ),
          ),
          if (showClearAll)
            TextButton(
              onPressed: () async {
                try {
                  await ref.read(notificationsProvider.notifier).clearAll();
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not clear saved alerts. Please try again.',
                      ),
                    ),
                  );
                }
              },
              child: Text(
                "Clear All",
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  color: ColorManager.accent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<NotificationListItem> _flattenNotifications(
    List<NotificationGroupModel> groups,
  ) {
    List<NotificationListItem> items = [];

    for (int i = 0; i < groups.length; i++) {
      items.add(
        NotificationHeaderItem(groupType: groups[i].type, showClearAll: i == 0),
      );
      for (var notification in groups[i].notifications) {
        items.add(NotificationContentItem(notification: notification));
      }
    }

    return items;
  }
}

abstract class NotificationListItem {}

class NotificationHeaderItem extends NotificationListItem {
  final NotificationGroupType groupType;
  final bool showClearAll;

  NotificationHeaderItem({required this.groupType, this.showClearAll = false});
}

class NotificationContentItem extends NotificationListItem {
  final NotificationSF notification;
  NotificationContentItem({required this.notification});
}
