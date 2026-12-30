import AVFoundation
import Flutter
import UIKit
import UserNotifications
import XCTest
import flutter_local_notifications

class RunnerTests: XCTestCase {
  func testFixedNotificationSoundsAreBundled() throws {
    // The noise and disconnection sounds each play two patterns per notification.
    let expectedDurations = [
      ("jackjack_sound_threshold", 2.10),
      ("jackjack_connected", 0.285),
      ("jackjack_disconnected", 2.22),
      ("jackjack_low_battery", 0.26),
    ]
    for (name, expected) in expectedDurations {
      let url = try XCTUnwrap(
        Bundle.main.url(forResource: name, withExtension: "wav"), "Missing \(name).wav"
      )
      let file = try AVAudioFile(forReading: url)
      let seconds = Double(file.length) / file.fileFormat.sampleRate
      XCTAssertEqual(seconds, expected, accuracy: 0.01, "Unexpected duration for \(name).wav")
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
