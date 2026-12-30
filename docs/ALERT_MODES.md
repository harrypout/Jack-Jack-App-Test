# Phone notifications

Settings has separate switches for sound threshold, device connected, device disconnected and low battery. Each starts on and has a fixed, bundled sound. Each sound threshold notification plays two rising three-tone patterns (2.1 seconds total). Each disconnection notification plays two falling two-tone patterns (2.22 seconds total). These patterns are part of the sound file and play even when **Repeat sound alerts** is off. Connection uses a soft rising chime and low battery uses a low tone. Turning off a notification type or a device's Alerts switch mutes phone presentation. Sound events and battery warnings still appear in history.

Turn off Silent Mode and check notification volume to hear alerts. The phone's notification permission and Focus settings also apply. On iOS, Apple-issued Critical Alerts entitlements and user authorization are required to play a notification sound through Silent Mode. [Apple's Critical Alerts documentation](https://developer.apple.com/documentation/usernotifications/unauthorizationoptions/criticalalert)

## Checking your phone

Choose the device on Home, then open **Settings → Send test alert**. This uses the normal sound threshold notification channel and its saved preferences. The test never enters history or starts the reminder timer. A successful request to the phone cannot confirm the alert was audible.

Open an alert to select its saved device and see the reported event time separately from current sound. A forgotten device stays in history. The Home bell indicates unseen history, including new events after a relaunch.

An eligible first notification is requested immediately. A failed history write is retried separately during the current session with the same event ID. A persistent storage failure can still cause missing history after restart.

## Sound threshold and reminders

The firmware reports a two-minute sound event as a sequence of positive packets, followed by a zero when it ends. The app sends one phone notification and writes one history entry for each eligible event. **Repeat sound alerts** starts off. Turning it on adds up to two reminders, each on the first positive packet at least 15 seconds after the previous notification. The app sends up to three notifications total. A connection interruption or an end packet can stop the sequence early.

**Time between events** sets the minimum gap between the first notifications for separate sound events from the same Jack Jack. It keeps existing saved timeout choices. A distinct event inside the gap is skipped with its reminders. The firmware can report a distinct new trigger after the previous two-minute event ends.

Reminders use per-device state saved across app resumes and Android handoff. Switching repeat or the alert type off stops further reminders once the app processes the change. Enabling repeats applies to the next event. Forgetting a device clears its saved alert state. If the firmware's end packet is missed, the app can recognise a subsequent positive packet as a new event after 121 seconds.

Verify actual banners and sounds on an iPhone with the screen locked. Check both repeat modes, Silent Mode and notification permissions in [device acceptance](DEVICE_ACCEPTANCE.md).
