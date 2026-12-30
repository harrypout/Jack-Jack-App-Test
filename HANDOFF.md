# Jack Jack working handoff

Work in `/Users/Harry/Projects/jackjack`. Apple marked iOS **1.0.2 (9)** from `7758f5d` ready for internal testing on 30 December 2026. It includes the revised noise and disconnection sounds and readable disconnected devices on Home.

Apple marked build 8 ready for internal TestFlight testing on 24 December 2026. The Android test APK was built on 29 December with a separate name and application ID. See [Android test builds](docs/TESTING.md#android-test-builds) to reproduce that setup. Physical testing is pending.

Build 8 improves alert delivery, monitoring recovery, Home and notification routing. It retains both device management routes, all alert switches and thresholds. Live listening stays hidden.

Harry reports that the app recognises his older Jack Jack. The newer unit needs a retest on the same iPhone and app build. Record each hardware result in [device acceptance](docs/DEVICE_ACCEPTANCE.md) and capture the matching [firmware identity](docs/FIRMWARE.md).

## Build baseline

- Flutter **3.41.4** is pinned in `.fvmrc`.
- Retain Dart, CocoaPods and Ruby (`Gemfile.lock`) dependency locks. Use Ruby 3.4.4, `bundle install`, and `bundle exec` for CocoaPods and Flutter iOS build commands. CocoaPods 1.16.2 and JSON 2.9.1 match the native lockfile checksums.
- Keep `flutter_reactive_ble: 5.4.0`, `reactive_ble_mobile: 5.4.0` and `SwiftProtobuf: 1.29.0` pinned. The historical native compatibility problem is documented in `pubspec.yaml` and `ios/Podfile`.
- Keep the real `.env` out of Git. Use it for device builds on both platforms. The synthetic identifiers in the test fixture are for automated checks.
- iOS build 9 used a local override of the shared `1.0.2+8` source version. Check App Store Connect for the next available build number. The existing app uses **`com.jackjack`** under **Jack Jack Pty Ltd / L9MCWXCMY7**. See the [Xcode Cloud setup](docs/TESTFLIGHT.md#xcode-cloud) before enabling a new archive workflow.
- The next build targets iOS 15 and uses `UIScene`. The [test guide](docs/TESTING.md) covers local validation and the Xcode 27 workflow option.

## Agreed scope

Prioritize iOS/TestFlight and preserve Android compatibility. Hide live listening. Alerts off suppresses phone presentation while keeping history. Keep the firmware's two-minute alert window and configurable repeats. Warn once below 20% battery per episode, re-arming at 25%. Retain 30 days or the newest 1,000 history entries. Meter refinements are approved and implemented.

## Historical source

The amendments start from main commit `181a8d19feafd85606cad9ddbe4c581669a3ee4b`, which includes the developer's adopted source, native dependency fixes, the UI redesign and the 1.0.2+4 build bump. Older instructions pointing to `~/Documents/Jack-Jack-App-Test`, Flutter 3.32.7 or deleting dependency locks have been superseded by this handoff.
