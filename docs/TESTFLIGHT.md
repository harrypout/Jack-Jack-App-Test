# TestFlight upload walkthrough

Apple marked **1.0.2 (9)** from `7758f5d` ready for internal testing on 30 December 2026. The Mac archive used a build number override. Transporter delivered the signed IPA. Apple flagged the upcoming iOS 27 SDK requirement (ITMS-90725). Check Apple’s history before the next upload.

## Current candidate

- Working folder: `/Users/Harry/Projects/jackjack`.
- GitHub repository: `harrypout/Jack-Jack-App-Test`.
- Build 9 source: `main` at `7758f5d`.
- Flutter: **3.41.4**; retain `pubspec.lock`, `ios/Podfile.lock`, `Gemfile.lock` and the existing BLE/SwiftProtobuf pins. Use Ruby 3.4.4 with the pinned CocoaPods/JSON tools through Bundler.
- Run the full [validation gate](TESTING.md) on the exact source for the next archive. For the Xcode 27 check, run **Validate Jack Jack** with the `xcode-27` runner option.
- The local `.env` contains real BLE identifiers. All six active service/characteristic pairs match both supplied August firmware source variants. It is ignored by Git.
- Current source version is **1.0.2+8**. Target **iOS 15 or later** with `UIScene`.
- Harry confirmed the app identity is **`com.jackjack`**. The build 6 archive prepared on 22 September uses that identifier and **Jack Jack Pty Ltd / L9MCWXCMY7**. Preserve this identity for the next build.
- The older Jack Jack is recognised by the app. Record its build and verify connection and alerts, then retry the newer unit with the same phone and app build.

## Xcode Cloud

The [post-clone script](../ios/ci_scripts/ci_post_clone.sh) prepares a fresh checkout before Xcode reads the workspace. It installs the pinned Flutter SDK when absent, generates Dart and Flutter build files, installs the locked pods with Bundler and checks the four Release file lists. Signing and distribution stay under Apple’s workflow settings.

1. In App Store Connect, select **Jack Jack** with bundle ID `com.jackjack`. Verify that the workflow belongs to this app. The older JackJackTest entry is a separate product.
2. Select the **Runner** scheme in **ios/Runner.xcworkspace**. Set a branch change on `main` to run **Archive – iOS**. Use the existing distribution policy. Use a unique next build number above all prior uploads for the version. Xcode Cloud supplies `CI_BUILD_NUMBER` to Flutter.
3. In the trusted archive workflow’s Environment settings, add **JACKJACK_BLE_ENV** and select **Secret**. Use the real local `.env` from the working device build. Supply one line of space-separated `NAME=UUID` pairs. On the build Mac, run the following in the app root and paste the result from the clipboard into the secret field. Keep the value out of Git, logs and pull-request workflows.

   ```sh
   tr '\n' ' ' < .env | pbcopy
   ```

4. Check that the next cloud run completes the post-clone step and archives the correct bundle and build number. Verify the signed build with a real Jack Jack before broader distribution. A successful GitHub build covers the simulator path only.

The hook creates an owner-only `.env` in a fresh checkout. An archive stops early if the product is wrong, the variable is absent or malformed, or a test identifier appears. Test and analysis jobs use the synthetic fixture. Run `python3 -B tool/test_cloud_ble.py` to check this separation locally.

See [Flutter’s Xcode Cloud setup](https://docs.flutter.dev/deployment/cd#xcode-cloud) and [Apple’s workflow variables](https://developer.apple.com/documentation/xcode/environment-variable-reference).

## 1. Confirm the existing Apple app

Sign in to [App Store Connect](https://appstoreconnect.apple.com/), open **Apps → the existing Jack Jack app** and check:

- **App Information → Bundle ID**.
- **TestFlight → iOS → latest uploaded version and build**, including builds still processing.
- The selected organization is **Jack Jack Pty Ltd**.

Record these values here when verified. Use the existing app record so the upload reaches the current testers.

## 2. Save and push the tested source

Commit the amendments on the candidate branch and push it to GitHub. The **Validate Jack Jack** workflow runs tests, an unsigned iOS simulator compile and an Android debug compile. Its synthetic `.env` is for CI only; its outputs are unsuitable for device distribution.

Build the TestFlight archive from this working folder with the real `.env`. Preserve the uploaded Git commit in the acceptance record. A Git push saves the source; the Apple upload is a separate operation.

## 3. Set the version and signing

Check the existing Apple build history before archiving. For later builds, increment the build number in `pubspec.yaml` and retain the marketing version unless a version change is planned.

Open `/Users/Harry/Projects/jackjack/ios/Runner.xcworkspace` in Xcode. Select the **Runner app target → Signing & Capabilities**, enable automatic signing, and use the verified bundle ID and **Jack Jack Pty Ltd** team for the app's build configurations. Resolve any account sign-in prompt in Xcode's **Settings → Accounts**. Keep credentials out of the repository and chat.

Commit and push the confirmed version/signing changes before making the final archive.

## 4. Create the release archive

From the project folder, using Flutter 3.41.4 and Ruby 3.4.4:

```bash
bundle install
flutter pub get --enforce-lockfile
dart run build_runner build --delete-conflicting-outputs
bundle exec pod install --deployment --project-directory=ios
bundle exec flutter build ipa --release --export-method app-store
```

This creates an archive in `build/ios/archive/` and, when export succeeds, an IPA in `build/ios/ipa/`. If signing/export fails, keep the log and resolve the exact reported issue; do not delete the dependency locks or create a different Apple app to bypass the error.

## 5. Validate and upload

Open the newly created `.xcarchive` in Xcode Organizer. Confirm its version, build, bundle ID and team against step 1, then **Validate App**. After validation succeeds, use **Distribute App → App Store Connect → Upload** (the current Organizer may offer a direct App Store Connect distribution choice). Keep symbol upload enabled.

If using **TestFlight Internal Only**, that archive can only be assigned to internal testers. Use the ordinary App Store Connect upload when the intended tester group is external. Existing tester groups can have automatic distribution enabled, so check group settings before uploading when access needs to remain limited.

Uploading to App Store Connect does not submit the app for a public App Store release.

## 6. Make it available in TestFlight

Wait for Apple processing to finish. In the app's **TestFlight** tab, open the new build and check for processing, compliance or other outstanding messages. The app currently declares `ITSAppUsesNonExemptEncryption = false`; assess any new Apple question against the actual app rather than automatically accepting a different declaration.

Add the build to the intended existing tester group and add the notes below. External testing may require Beta App Review. On the iPhone, open TestFlight, select Jack Jack, install/update, and verify that the displayed version/build is the new one.

## What to Test

This build keeps the existing device controls and adds a device picker above the meter. Use the dots beside the selected name or expand a device and choose **Manage device** for Rename and Forget. Tap **Settings → Send test alert** to check phone sound. The test uses your current settings and leaves history and repeat timing alone.

Please check:

1. Try the older and newer Jack Jack on the same iPhone. For each, record discovery, connection, changing sound readings, the first alert and threshold readback after a power cycle.
2. Trigger sound alerts with the app visible, the screen locked and another app open. Check one notification by default and up to three about 15 seconds apart with Repeat sound alerts on.
3. Move out of Bluetooth range and back, then turn Bluetooth off and on; confirm monitoring and alerts recover.
4. Turn Alerts off; confirm phone banners, sound and vibration stop while history continues. Turn Alerts back on.
5. Check meter rise/fall, missing-reading state, battery refresh and two-device selection where hardware is available.
6. Rename and forget a disconnected device from **Manage device**. Verify the name persists and the forgotten device stays out of the saved list after relaunch.
7. Check the four notification switches and fixed sounds. Compare sound with Silent Mode off and on.
8. With two rooms, open a notification and a saved event from the other room. Check the room, event time and live level. Try a forgotten device and confirm the app stays in history.
9. Check the unread dot clears after opening history. Relaunch and confirm each room’s last sound alert is restored. Try larger text and a long room name.

Record the app build, iPhone/iOS version, Jack Jack microphone and exact installed firmware, together with actual results, in [DEVICE_ACCEPTANCE.md](DEVICE_ACCEPTANCE.md). Complete its longer overnight, permission and interruption checks before broader release sign-off.

## References

- [Flutter's iOS archive and TestFlight guide](https://docs.flutter.dev/deployment/ios).
- [Apple's SDK and deployment-target requirements for April 2027](https://developer.apple.com/app-store/submitting/).
- [Apple: Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/).
- [Apple: Add testers to builds](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-testers-to-builds/).
