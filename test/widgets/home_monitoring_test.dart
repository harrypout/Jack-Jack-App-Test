import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jackjack/main.dart' as app;
import 'package:jackjack/models/alert_target.dart';
import 'package:jackjack/models/notification_sf.dart';
import 'package:jackjack/providers/connected_devices_provider.dart';
import 'package:jackjack/providers/loading_provider.dart';
import 'package:jackjack/providers/navigation_provider.dart';
import 'package:jackjack/providers/notifications_provider.dart';
import 'package:jackjack/providers/selected_device_provider.dart';
import 'package:jackjack/screens/notifications/notification_screen.dart';
import 'package:jackjack/screens/pairing/pods/connected_device_tracker.dart';
import 'package:jackjack/services/app_initializer.dart';
import 'package:jackjack/services/device_name_manager.dart';
import 'package:jackjack/utils/color_manager.dart';
import 'package:jackjack/utils/notification_manager.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_bottom_bar.dart';
import 'package:jackjack/widgets/ble_toggle.dart';
import 'package:jackjack/widgets/ble_toggle_row.dart';
import '../support/app_test_harness.dart';
import 'device_selection_test.dart'
    show ReadyDevices, ReadyInitializer, ReadyBluetooth, ReadyPhoneAlerts;

class Denied extends PhoneAlerts {
  @override
  Future<bool> build() async => false;
}

void main() {
  final harness = AppTestHarness()..install();
  final key = GlobalKey();
  setUpAll(() async {
    for (final (family, asset) in [
      ('Nunito Sans', 'assets/fonts/nunitosans-400.ttf'),
      ('Fredoka', 'assets/fonts/fredoka-600.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });
  Future<void> capture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('CAPTURE_UI')) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('coverage/ui/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<ProviderContainer> home(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    bool allowed = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final levels = StreamController<int>.broadcast();
    addTearDown(levels.close);
    final a = testDevice(name: 'Nursery');
    a.getSoundLevel.data = levels.stream;
    final devices = FakeConnectedDevices({
      deviceA: a,
      deviceB: testDevice(id: deviceB, name: 'Travel cot'),
    });
    final container = ProviderContainer(
      overrides: [
        connectedDevicesProvider.overrideWith(() => devices),
        connectedDevicesTrackerProvider.overrideWith(
          () => ReadyDevices({deviceA, deviceB}),
        ),
        bleStatusNotifierProvider.overrideWith(
          () => ReadyBluetooth(BleStatus.ready),
        ),
        appInitializerProvider.overrideWith(ReadyInitializer.new),
        phoneAlertsProvider.overrideWith(
          allowed ? ReadyPhoneAlerts.new : Denied.new,
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(selectedDeviceProvider.notifier)
        .setSelectedDevice(deviceA);
    await container
        .read(notificationsProvider.notifier)
        .addNotification(
          NotificationSF(
            id: 'event-b',
            deviceId: deviceB,
            device: 'Travel cot',
            value: 1,
          ),
        );
    await container
        .read(notificationsProvider.notifier)
        .addNotification(
          NotificationSF(
            id: 'event-a',
            deviceId: deviceA,
            device: 'Nursery',
            value: 1,
          ),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: key,
          child: Builder(
            builder:
                (context) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeManager.appTheme(context),
                  builder:
                      (context, child) => MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(textScaler: TextScaler.linear(scale)),
                        child: child!,
                      ),
                  routes: {
                    NotificationScreen.id: (_) => const NotificationScreen(),
                  },
                  home: const BLEBottomBar(),
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    levels.add(42);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return container;
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  }

  testWidgets(
    'notification cold launch restores the targeted room, then history routes correctly',
    (tester) async {
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      harness.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'getNotificationAppLaunchDetails') {
          return {
            'notificationLaunchedApp': true,
            'notificationResponse': {
              'notificationResponseType': 0,
              'payload': const AlertTarget(deviceB, 'event-b').encode(),
            },
          };
        }
        return null;
      });
      final container = await home(tester);
      expect(container.read(selectedDeviceProvider), deviceB);
      expect(find.text('Sound alert'), findsOneWidget);
      final badge = find.byKey(const ValueKey('history-badge'));
      expect(tester.widget<Badge>(badge).isLabelVisible, true);
      await tap(tester, badge);
      await tap(tester, find.byKey(const ValueKey('event-a')));
      expect(container.read(selectedDeviceProvider), deviceA);
      expect(tester.widget<Badge>(badge).isLabelVisible, false);
      container.read(navigationProvider.notifier).toggle(2);
      await tester.pumpAndSettle();
      NotificationManager.instance.tapped.value = const AlertTarget(
        deviceB,
        'event-b',
      );
      await tester.pumpAndSettle();
      expect(container.read(navigationProvider), 0);
      expect(container.read(selectedDeviceProvider), deviceB);
      await app.prefs.setBool('forgotten_$deviceA', true);
      NotificationManager.instance.tapped.value = const AlertTarget(
        deviceA,
        'event-a',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('no longer available'), findsOneWidget);
      expect(container.read(selectedDeviceProvider), deviceB);
      await finish(tester);
    },
  );
  for (final (size, scale) in [
    (const Size(375, 667), 1.6),
    (const Size(320, 568), 1.6),
    (const Size(320, 568), 2.0),
    (const Size(667, 375), 1.6),
  ]) {
    testWidgets(
      'all Home controls remain reachable at $size x $scale with denied notifications',
      (tester) async {
        final container = await home(
          tester,
          size: size,
          scale: scale,
          allowed: false,
        );
        await container
            .read(deviceNamesProvider.notifier)
            .setDeviceName(deviceA, 'The upstairs nursery by the window');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Phone notifications are off'),
          findsOneWidget,
        );
        await tap(tester, find.text('Travel cot'));
        for (final target in [
          find.text('Manage device'),
          find.text('Alerts'),
          find.byType(Slider),
        ]) {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          expect(target.hitTestable(), findsOneWidget);
        }
        await tap(tester, find.text('Show on meter'));
        expect(container.read(selectedDeviceProvider), deviceB);
        await finish(tester);
      },
    );
  }
  testWidgets(
    'Home keeps a saved name visible and manageable throughout a reconnect',
    (tester) async {
      final container = await home(tester);
      await container
          .read(deviceNamesProvider.notifier)
          .setDeviceName(deviceB, 'Guest room');
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey(deviceB));
      final name = find.descendant(of: card, matching: find.text('Guest room'));
      final connectedColor = tester.widget<Text>(name).style!.color;
      final tracker = container.read(connectedDevicesTrackerProvider.notifier);
      tracker.markDisconnected(deviceB);
      await tester.pumpAndSettle();
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      expect(name.hitTestable(), findsOneWidget);
      expect(tester.widget<Text>(name).style!.color, ColorManager.slate90);
      expect(find.text('Disconnected'), findsOneWidget);
      await capture(tester, 'home-disconnected');

      // Bluetooth retries set loading while the next connection is pending.
      container.read(connectionDesiredProvider(deviceB).notifier).state = true;
      container.read(loadingProvider(deviceB).notifier).toggle(true);
      await tester.pump();
      expect(find.text('Disconnected · Retrying'), findsOneWidget);
      expect(tester.widget<Text>(name).style!.color, ColorManager.slate90);
      await tap(tester, name);
      await tap(tester, find.text('Manage device'));
      expect(find.text('Rename'), findsOneWidget);
      expect(find.text('Forget device'), findsOneWidget);
      Navigator.pop(tester.element(find.text('Rename')));
      await tester.pumpAndSettle();

      container.read(loadingProvider(deviceB).notifier).toggle(false);
      tracker.markConnected(deviceB);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(name).style!.color, connectedColor);
      expect(find.textContaining('Retrying'), findsNothing);
      expect(find.text('Show on meter'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'A selected disconnected device keeps its full saved name at large text sizes',
    (tester) async {
      final container = await home(
        tester,
        size: const Size(320, 568),
        scale: 2,
      );
      const label = 'The nursery beside the kitchen';
      await container
          .read(deviceNamesProvider.notifier)
          .setDeviceName(deviceA, label);
      container
          .read(connectedDevicesTrackerProvider.notifier)
          .markDisconnected(deviceA);
      container.read(connectionDesiredProvider(deviceA).notifier).state = true;
      await tester.pumpAndSettle();

      await tap(tester, find.byKey(const ValueKey('choose-device')));
      final choice = find.byKey(const ValueKey('pick-$deviceA'));
      expect(
        find.descendant(of: choice, matching: find.text('Disconnected')),
        findsOneWidget,
      );
      await tap(tester, choice);
      final name = find.descendant(
        of: find.byKey(const ValueKey(deviceA)),
        matching: find.text(label),
      );
      await tester.ensureVisible(name);
      await tester.pumpAndSettle();
      expect(
        tester.renderObject<RenderParagraph>(name).didExceedMaxLines,
        isFalse,
      );
      expect(find.text('Selected'), findsOneWidget);
      await capture(tester, 'home-reconnecting-large');
      await tap(tester, name);
      await tap(tester, find.text('Manage device'));
      expect(find.text('Rename'), findsOneWidget);
      expect(find.text('Forget device'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'device management remains scrollable with large text and a keyboard',
    (tester) async {
      final container = await home(
        tester,
        size: const Size(320, 568),
        scale: 1.6,
      );
      await tap(tester, find.byTooltip('Manage Nursery'));
      await tap(tester, find.text('Rename'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Quiet room');
      await tap(tester, find.text('Save'));
      expect(container.read(deviceNamesProvider)[deviceA], 'Quiet room');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Forget device'));
      await tap(tester, find.text('Keep device'));
      expect(container.read(connectedDevicesProvider).length, 2);
      await finish(tester);
    },
  );

  testWidgets(
    'room picker keeps rename, forget confirmation, meter and alert controls',
    (tester) async {
      final container = await home(tester);
      await capture(tester, 'home');
      await tap(tester, find.byKey(const ValueKey('choose-device')));
      await tap(tester, find.byKey(const ValueKey('pick-$deviceB')));
      expect(container.read(selectedDeviceProvider), deviceB);
      await tap(tester, find.byTooltip('Manage Travel cot'));
      expect(find.text('Rename'), findsOneWidget);
      await tap(tester, find.text('Forget device'));
      await tap(tester, find.text('Keep device'));
      expect(container.read(connectedDevicesProvider).length, 2);
      Navigator.pop(tester.element(find.text('Rename')));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Travel cot').last);
      final toggle = find.descendant(
        of: find.widgetWithText(BleToggleRow, 'Alerts'),
        matching: find.byType(BLEToggle),
      );
      await tap(tester, toggle);
      expect(app.prefs.getBool('${deviceB}s'), false);
      expect(app.prefs.getBool('${deviceB}v'), false);
      expect(app.prefs.getBool('${deviceA}s'), isNull);
      expect(find.text('Alerts are off for this device'), findsOneWidget);
      await tap(tester, toggle);
      expect(find.text('Sound alerts enabled'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('Manage device'), findsOneWidget);
      expect(find.text('Listen live'), findsNothing);
      await finish(tester);
    },
  );
  testWidgets('settings sends a labelled test without altering event history', (
    tester,
  ) async {
    final container = await home(tester);
    await tap(tester, find.text('Settings'));
    await tap(tester, find.text('Send test alert'));
    expect(find.text('Did you hear it?'), findsOneWidget);
    expect(harness.shownNotifications.single['title'], contains('test alert'));
    expect(harness.history(container), hasLength(2));
    await tap(tester, find.text('Done'));
    await tap(tester, find.text('Sound threshold'));
    await tap(tester, find.text('Send test alert'));
    expect(find.text('Test alert unavailable'), findsOneWidget);
    expect(harness.shownNotifications, hasLength(1));
    await finish(tester);
  });
}
