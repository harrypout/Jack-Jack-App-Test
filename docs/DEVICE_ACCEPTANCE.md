# Physical-device acceptance record

Status as of 3 December 2026. Harry reported that an older Jack Jack was recognised and later reported getting the setup working. The phone, app build and firmware identity for the latest observation are pending.

Build 5 failed discovery on 20 September with “Monitoring could not start. Retry setup.” Build 6 includes the iOS notification-initialization fix and reached TestFlight on 22 September.

| Unit | Current evidence | Next check |
| --- | --- | --- |
| Older Jack Jack | Recognised by the app, per Harry | Verify it appears in a fresh scan, connect, confirm sound readings change and trigger one alert. Record the board and installed firmware if known. |
| Newer Jack Jack | Setup now reported working. Exact board and results to record. | Use the same iPhone and app build as the older unit. Record the startup LED, visible BLE advertisement, discovery in Jack Jack, connection, changing sound readings and first alert as separate steps. |

Start with one unit powered at a time. If a BLE scanner sees the newer unit and Jack Jack does not, compare the advertised service with the app's scan filter. If the unit produces neither a startup LED nor an advertisement, check battery, supply and boot on the bench. See [firmware identity and pairing](FIRMWARE.md) for the build evidence to collect.

Record: app version/build and Git commit; installed firmware image/hash and microphone; board revision; iPhone model/iOS version; real BLE configuration; permissions; battery state; tester/date; measured result and log/screenshot reference. Include an Android baseline only if preparing an Android release.

| Scenario | Pass condition | Status |
| --- | --- | --- |
| First install; permission granted / denied / changed in Settings | Bluetooth discovery is independent of phone-alert permission and startup. The app reports the failing step. | Build 5 failed discovery. Older unit now recognised. Confirm exact builds and retest the newer unit. |
| Threshold save and power cycle | Device readback, UI and persisted threshold agree; failed reads/writes never overwrite the device setting | Not run |
| Known quiet/noisy inputs for the exact microphone | Readings respond to sound and the configured alert threshold; no reliance on the MAX nominal calibration without checking the input path | Not run |
| Foreground, screen locked and another app foregrounded | Alerts and history arrive at the intended cadence with live listening hidden | Not run |
| Overnight locked-screen run | Record elapsed hours, test-sound times, actual alert times, missed/duplicate events, battery drain and connection state | Not run |
| Range loss / return, Bluetooth off / on, repeated app resume | Automatic recovery reaches monitoring-ready and produces a fresh threshold alert after every recovery | Not run |
| System termination / user force-quit | Record each case separately and document measured OS limitations; no unsupported background promise | Not run |
| Rename and forget while connected or disconnected | Name persists across relaunch. Forget stops reconnecting and removes the saved device, including with Bluetooth off. An advertising device can be paired again manually. | Hardware check pending |
| Two Jack Jack devices with different names/settings | Independent cooldowns/alerts, correct history identity and selection, no settings transferred when a row disappears | Not run |
| Alerts off | No phone banner/sound/vibration, history retained, and turning back on works with the agreed repeat policy | Not run |
| Notification types and sounds | Each of the four switches is on by default. Test each fixed sound and switch independently, including Silent Mode and an active Focus. | Hardware check pending |
| Repeat sound alerts | Default sends once. With Repeat on and the sensor connected, verify up to three notifications about 15 seconds apart, one history entry, and rearming after the end packet. | Hardware check pending |
| Battery estimate | Compare USB-only with the cell disconnected, USB with a cell attached, and battery-only. Record the raw BLE percentage and fuel-gauge logs after the first and next reads. Verify one warning below 20% and rearming at 25%. | 25% reported on USB even without a cell. Board and firmware ID pending. |
| Meter: quiet → noisy → quiet; lost packets; device switch | Verify the approved fast rise/shorter fall, two-second missing-data timeout, device changes, Reduce Motion and separate recorded-alert timestamp against real firmware; no stale reading assigned to another device | Not run |
| Fresh install offline | Core screens and help work; no font/network failure obscures monitoring controls | Not run |
| Distribution baseline | Full tests pass; unsigned builds pass; actual release signing/configuration and firmware pair are verified | Not run |

A successful simulated test or simulator compile does not mark a row here as passed. For background tests, exercise actual local notifications on the phone and compare them with firmware event logs where available. The two-minute firmware latch can legitimately outlast the noise, so assess measured sound and active alert-window state separately.
