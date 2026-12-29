import AVFoundation
import Flutter
import UIKit
import UserNotifications
import XCTest
import flutter_local_notifications

class RunnerTests: XCTestCase {
  func testFixedNotificationSoundsAreBundled() throws {
    for name in [
      "jackjack_sound_threshold", "jackjack_connected",
      "jackjack_disconnected", "jackjack_low_battery",
    ] {
      let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "wav"))
      let file = try AVAudioFile(forReading: url)
      XCTAssertGreaterThan(file.length, 0)
      XCTAssertLessThan(Double(file.length) / file.fileFormat.sampleRate, 1)
    }
  }

  @MainActor
  func testFlutterSceneStartsWithNotificationPluginRegistered() throws {
    let scene = try XCTUnwrap(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .first { $0.delegate is FlutterSceneDelegate }
    )
    let flutterView = try XCTUnwrap(
      scene.windows.compactMap { $0.rootViewController as? FlutterViewController }.first
    )
    XCTAssertTrue(flutterView.pluginRegistry().hasPlugin("FlutterLocalNotificationsPlugin"))
    XCTAssertTrue(UNUserNotificationCenter.current().delegate === UIApplication.shared.delegate)
  }

  func testNotificationInitializationWithoutPermissionPromptReturnsFalse() {
    // Exercise the real native plugin contract behind the Dart startup test.
    // On iOS false means no permission was requested, not failed plugin setup.
    let plugin = FlutterLocalNotificationsPlugin()
    let completed = expectation(description: "Notification plugin initialized")
    let settings: [String: Any] = [
      "requestAlertPermission": false,
      "requestBadgePermission": false,
      "requestSoundPermission": false,
      "requestProvisionalPermission": false,
      "requestCriticalPermission": false,
      "requestProvidesAppNotificationSettings": false,
      "notificationCategories": [],
    ]
    let call = FlutterMethodCall(methodName: "initialize", arguments: settings)
    plugin.handle(call) { result in
      XCTAssertEqual(result as? Bool, false)
      completed.fulfill()
    }
    wait(for: [completed], timeout: 10)
  }
}
