import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jackjack/services/alert_settings.dart';
import 'package:jackjack/main.dart' as app;
import 'package:jackjack/providers/navigation_provider.dart';
import 'package:jackjack/screens/settings/settings_screen.dart';
import 'package:jackjack/utils/theme_manager.dart';
import 'package:jackjack/widgets/ble_bottom_bar.dart';
import 'package:jackjack/widgets/ble_toggle.dart';
import 'package:jackjack/screens/settings/widgets/settings_item.dart';
import '../support/app_test_harness.dart';

void main() {
  AppTestHarness().install();
  final captureKey = GlobalKey();
  const capture = bool.fromEnvironment('CAPTURE_UI');
  setUpAll(() async {
    for (final (family, asset) in [
      ('Nunito Sans', 'assets/fonts/nunitosans-400.ttf'),
      ('Fredoka', 'assets/fonts/fredoka-600.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });

  Future<ProviderContainer> screen(
    WidgetTester tester, {
    double width = 393,
    double textScale = 1,
  }) async {
    debugDefaultTargetPlatformOverride = null;
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(navigationProvider.notifier).toggle(2);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: captureKey,
          child: Builder(
            builder:
                (context) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeManager.appTheme(context),
                  builder:
                      (context, child) => MediaQuery(
                        data: MediaQuery.of(
                          context,
                        ).copyWith(textScaler: TextScaler.linear(textScale)),
                        child: child!,
                      ),
                  home: const Scaffold(
                    body: SettingsScreen(),
                    bottomNavigationBar: CustomBottomNav(),
                  ),
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> snapshot(WidgetTester tester, String name) async {
    if (!capture) return;
    await tester.runAsync(() async {
      final boundary =
          captureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('coverage/ui/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> choose(WidgetTester tester, Finder menu, String choice) async {
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: menu, matching: find.byType(TextField)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(choice).hitTestable().last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets(
    'Home is the centre action; Connect and Settings keep their routes',
    (tester) async {
      final container = await screen(tester);
      final home = find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == 'Home',
      );
      expect(tester.getCenter(home).dx, closeTo(393 / 2, 1));
      expect(tester.getCenter(find.text('Connect')).dx, lessThan(393 / 2));
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(container.read(navigationProvider), 1);
      await tester.tap(home);
      await tester.pumpAndSettle();
      expect(container.read(navigationProvider), 0);
      await tester.tap(find.widgetWithText(NavBarButton, 'Settings'));
      await tester.pumpAndSettle();
      expect(container.read(navigationProvider), 2);
      await snapshot(tester, 'settings-navigation');
    },
  );

  testWidgets(
    'Settings persists independent notification switches and event gap',
    (tester) async {
      await screen(tester);
      await choose(tester, find.byType(DropdownMenu<Duration>), '30 seconds');
      expect(find.byType(DropdownMenu<String>), findsNothing);
      for (final kind in AlertKind.values) {
        final row = find.widgetWithText(SettingsItem, kind.label);
        final toggle = find.descendant(
          of: row,
          matching: find.byType(BLEToggle),
        );
        expect(tester.widget<BLEToggle>(toggle).value, true);
      }
      final soundRow = find.widgetWithText(
        SettingsItem,
        AlertKind.soundThreshold.label,
      );
      await tester.ensureVisible(soundRow);
      await tester.pumpAndSettle();
      await tester.tap(find.text(AlertKind.soundThreshold.label));
      await tester.pumpAndSettle();
      expect(app.prefs.getBool(AlertKind.soundThreshold.preferenceKey), false);
      expect(AlertSettings(app.prefs).enabled(AlertKind.connected), true);
      expect(
        AlertSettings(app.prefs).notificationTimeout,
        const Duration(seconds: 30),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await screen(tester);
      final toggle = find.descendant(
        of: soundRow,
        matching: find.byType(BLEToggle),
      );
      expect(tester.widget<BLEToggle>(toggle).value, false);
    },
  );

  testWidgets('Repeat sound alerts defaults off and persists an opt-in', (
    tester,
  ) async {
    await screen(tester);
    final row = find.widgetWithText(SettingsItem, 'Repeat sound alerts');
    final toggle = find.descendant(of: row, matching: find.byType(BLEToggle));
    expect(tester.widget<BLEToggle>(toggle).value, false);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repeat sound alerts'));
    await tester.pumpAndSettle();
    expect(AlertSettings(app.prefs).repeatAlerts, true);
    await tester.pumpWidget(const SizedBox.shrink());
    await screen(tester);
    expect(tester.widget<BLEToggle>(toggle).value, true);
  });

  testWidgets('Notifications and the Silent Mode message fit enlarged text', (
    tester,
  ) async {
    await screen(tester, width: 320, textScale: 1.6);
    await choose(tester, find.byType(DropdownMenu<Duration>), '2 minutes');
    for (final message in [
      'Send up to 3 notifications',
      'Turn off Silent Mode',
    ]) {
      final description = find.textContaining(message);
      await tester.ensureVisible(description);
      await tester.pumpAndSettle();
      expect(tester.getRect(description).left, greaterThanOrEqualTo(20));
      expect(tester.getRect(description).right, lessThanOrEqualTo(300));
      expect(tester.takeException(), isNull);
    }
    await snapshot(tester, 'settings-large-text');
  });
}
