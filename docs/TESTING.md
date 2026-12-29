# Testing Jack Jack

The 1.0.2 (8) candidate passed 158 Flutter tests. These include storage failures during alerts, meter recovery, background handoffs, device-specific notification taps, history persistence, test alerts and switching rooms. The Home widget tests exercise 320 × 568 screens, 200% text, landscape, denied permissions and renaming with the keyboard open. The nine existing analyzer notices are confined to the unused audio player and platform-channel helper.

The simulator build and three native tests passed with Xcode 26.3 on an iOS 26.3 simulator. The tests verify that each fixed WAV is readable in the app bundle, that the scene launches and that the native notification plugin initialises. The Xcode 27 run is pending.

## Run the gate

Use Flutter **3.41.4**, matching `.fvmrc`:

```sh
bash tool/check.sh full
```

With dependencies already cached:

```sh
JACKJACK_OFFLINE=1 bash tool/check.sh full
```

The command verifies the SDK, enforces `pubspec.lock`, regenerates Riverpod code, checks formatting and analysis, then runs every test with coverage. `baseline` and `known` remain historical diagnostic options; there are currently no `known_issue` tests. Only `full` is the release gate. A subset or an unsigned compile is not release approval.

If `.env` is missing, the script creates it from `test/fixtures/ble.env` with synthetic UUIDs. It does not replace an existing `.env`. **Use the real BLE configuration before physical testing or distribution.** Tests never contact a real Jack Jack.

## Coverage of behaviour

- Real threshold provider: readback, failed writes/reads, missing devices, per-device state and write-before-read ordering.
- Real foreground alert provider and background worker: positive/reset packets, one history entry per event, up to three phone notifications, the 15-second reminder spacing, the gap between separate events, category muting, persisted reminder counts through handoff and missed end packets.
- Connection controller and actual GATT/provider integration: repeated recovery, native errors/completion, timeout, Bluetooth off/on, duplicate requests, failed setup, stopping during backoff, late completions, forget and manual-disconnect races.
- Battery: reactive provider updates, unknown failed readings, independent persistent low-battery episodes, hysteresis and invalid values.
- Readiness: denied/revoked Bluetooth, denied notifications, initialization failure and retry without extra permission prompts. Startup through actual discovery is covered with the iOS plugin’s `initialize=false` response, including resume and recovery. The shared native test double reproduces that response.
- Settings and navigation: independent persisted selections and repeat toggle state, explanatory copy, 320-point layouts at 160% text size, centre Home action and left Connect action. Legacy device names render as Jack Jack in cards, notifications and stored history.
- History: corruption tolerance, stable identity, ordering, Unicode, clear, 30-day expiry and the newest 1,000 entries.
- Meter and Home widgets: approved animation/freshness/identity/accessibility cases, direct selection, row state after removal and narrow-card text layout.
- Unsupported audio countdown cancellation and notification event labelling.

Only platform boundaries are faked. These tests run production providers, BLE service construction, retry logic, alert recording and worker command handlers. They cannot establish OS delivery, radio recovery, microphone calibration or suspended iOS execution.

## Build checks

On macOS, install the Ruby build tools from the committed `Gemfile.lock` using Ruby 3.4.4. Run both CocoaPods and Flutter through Bundler so any CocoaPods subprocess uses the same versions:

```sh
bundle install
bundle exec pod install --deployment --project-directory=ios
bundle exec flutter build ios --simulator --debug --no-pub
bash tool/test_ios_native.sh
```

Android compilation requires Java 17 and an Android SDK:

```sh
flutter build apk --debug --no-pub
```

The iOS job compiles the simulator app and tests the Flutter scene launch and native notification plugin. On [Validate Jack Jack](https://github.com/harrypout/Jack-Jack-App-Test/actions/workflows/validate.yml), choose **Run workflow**, select the candidate branch and set **iOS build and simulator toolchain** to `xcode-27` for migration validation. The normal PR check uses `macos-15`. The job reports the Xcode and SDK versions. Complete the Xcode 27 run and verify startup, pause and resume on an iPhone before switching the archive toolchain. Apple requires the iOS 27 SDK and an iOS 15 minimum from April 2027. [Apple's submission requirements](https://developer.apple.com/app-store/submitting/)

The workflow pins Ruby 3.4.4, CocoaPods 1.16.2 and JSON 2.9.1 through Bundler. Android uses Java 17, AGP 8.11.1 and Gradle 8.13. Keep `--deployment` enabled and retain dependency locks.

The clean-source check uses a new temporary folder containing tracked/candidate source files, dependency locks and font assets, without `build`, `.dart_tool`, Pods or the real `.env`. Generated providers and Flutter assets are recreated. This checks clean assembly with cached dependencies; it does not claim fresh network dependency downloads or a clean native Android build.

## Evidence and remaining work

See `coverage/validation-reliability.log`, `coverage/tests-full.log`, `coverage/analyze-tests.log`, `coverage/validation-clean.log` and `coverage/ios-reliability-build.log`. `coverage/lcov.info` contains line coverage. Coverage percentage alone is not a reliability guarantee.

The full app analyzer still reports legacy notices in unused/deferred audio and platform utilities and the older dropdown. Amended core providers/services and tests are checked with fatal infos and warnings.

Use the requested TestFlight candidate to complete [DEVICE_ACCEPTANCE.md](DEVICE_ACCEPTANCE.md) before broader release sign-off. Confirm actual app version/build/signing, real BLE UUIDs, exact firmware hash, microphone and board. Test screen lock, overnight monitoring, interruptions, range loss/return, Bluetooth toggles, app resume, two devices and notification settings. Record system termination and user force-quit separately.

Apple marked 1.0.2 (8) ready for internal testing on 24 December 2026. Harry reports that the older Jack Jack is recognised. Record the exact build and retest the newer unit for discovery, connection and alerts.

## Android test builds

The normal build remains **Jack Jack** (`com.jackjack`). GitHub Actions builds it in debug mode with synthetic BLE identifiers. The **Jack Jack Test** APK (`com.jackjack.trial`) can be installed alongside an older build and keeps its own settings and saved devices.

The 29 December 2026 test APK used the shared 1.0.2 (8) code from `9de1188` with two local packaging changes, the application ID and launcher label. The `jackJackTrial` Gradle property now applies both together. From the project root with Java 17, the Android SDK and the real local `.env` in place, run the following in a POSIX shell.

```sh
test -s .env && ! cmp -s .env test/fixtures/ble.env &&
  flutter pub get --enforce-lockfile &&
  dart run build_runner build --delete-conflicting-outputs &&
  ORG_GRADLE_PROJECT_jackJackTrial=true flutter build apk --release --no-pub
```

Check the ID, name and signature of `build/app/outputs/flutter-apk/app-release.apk` before distributing privately. The release build type currently uses the local Android debug key. Keep the same key for updates to the test copy. Keep APKs, signing keys and device identifiers out of Git. Google Play signing and physical Android tests are pending.

On a Pixel and a Samsung device, test Nearby Devices, notification permission and older Android location permission where applicable. Check the connected-device service, notification channel sound and vibration, background and foreground transitions, battery saver, overnight screen lock, range loss and return, renamed devices and two-device selection. Verify that tapping an alert opens the right room from a cold start and with the app running. A routine foreground transition should be quiet. A real loss should alert once and a genuine recovery should alert once.

## Build 6 regression evidence

The five new iOS startup/discovery regressions all failed against build 5 code with `Notification initialization failed`; they pass after the fix. The native XCTest exercises the actual locked iOS plugin, confirming that successful setup with all permission prompts disabled returns false. Android failure checking remains enforced.

`coverage/ios-native-tests.log` records the native tests, `coverage/tests-full.log` records the current Dart run and `coverage/analyze-tests.log` records strict analysis of amended code. The physical test covers radio discovery, firmware communication and notification delivery on an iPhone.

Optional rendered UI previews: `flutter test --no-pub --dart-define=CAPTURE_UI=true test/widgets/settings_navigation_test.dart` writes screenshots under ignored `coverage/ui/`.

## Repeat-alert mode evidence — 22 September 2026

`coverage/alert-repeat-validation.log` records a passing full gate: 143 Dart tests, formatting and strict analysis of amended code. The nine existing analyzer notices in deferred code remain. `coverage/alert-repeat-ui.log` records the five Settings/navigation tests used to render the new toggle at normal and enlarged text sizes; previews are under `coverage/ui/`. The iOS simulator build also passes, recorded in `coverage/alert-repeat-ios-build.log`.

See [ALERT_MODES.md](ALERT_MODES.md) for the two-minute firmware event limitation and the bounded recovery when an end packet is missing. Physical notification timing and locked-screen delivery still require an iPhone and functioning Jack Jack. The previously archived TestFlight build 6 does not include this new setting.
