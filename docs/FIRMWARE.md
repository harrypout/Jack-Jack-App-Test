# Firmware identity and device pairing

Record the firmware source revision or package hash, SDK and toolchain versions, combined image SHA-256, board revision and microphone on each bench run. Record the exact app build and commit, phone and OS beside that result in [device acceptance](DEVICE_ACCEPTANCE.md). Label an installed image as unknown until the programming record or a readback confirms it.

## Supplied ICS package

The August ICS-43434 sysbuild package includes a signed application and MCUboot in `Ics_v2/build/merged.hex`. The inspected combined image has SHA-256 `1c7acdd111acdea8ed08edab75852e1771c3ad83c75642ab67d1951b471bafff`. Its application uses the internal low-frequency RC clock and MCUboot selects an external crystal. The documented V0.3 board lacks that crystal. The actual board revision and installed image on the newer unit still need to be identified.

On the hardware bench, measure battery and +3.3 V during a battery-only start. Where power is present, check early boot and whether the application reaches the power latch. Confirm the board and microphone against the build before choosing any replacement image.

## Verify a rebuilt V0.3 ICS image

For the documented crystal-less V0.3 board with an ICS-43434, use a pristine sysbuild with internal RC configured for both MCUboot and the application. The package's build metadata names nRF Connect SDK 3.2.4. Confirm the matching toolchain before building. The resulting project should contain `build/merged.hex`, the two per-image `zephyr/.config` files, and their generated HEX files.

```sh
python3 tool/verify_ics_firmware.py "$ICS_PROJECT" \
  --version "$FIRMWARE_VERSION" \
  --source-revision "$FIRMWARE_SOURCE_REVISION" \
  --sdk "$FIRMWARE_SDK_AND_TOOLCHAIN" > firmware-manifest.json
```

Keep the JSON alongside the exact image. Exit status 0 means both generated configurations select internal RC. Exit status 1 records a clock mismatch. Compare the manifest's combined image hash to the file selected for programming, then verify cold starts and Bluetooth advertising on the matching board. A MAX9814 build or a different board revision needs the clock configuration and microphone path for that hardware.

## Battery and USB-only operation

Both inspected August source variants expose a single `battery_level` byte over BLE. Their fuel-gauge work handler uses the BQ27426 state of charge when it is plausible, otherwise estimates it from voltage. The voltage table maps 3,600 mV to 25%. An unsuccessful read keeps the previous percentage. The BLE payload carries no validity, USB, charging or battery-presence flag. A persistent 25% on a USB-powered unit without a cell is consistent with a gauge estimate or retained reading. The exact cause on the reported board needs a gauge log and a check of the installed image.

Host tests with both original battery handlers reproduced 25% at 3,600 mV when the gauge reported zero state of charge. A subsequent simulated voltage read error retained 25%. A valid state-of-charge reading took precedence over the voltage estimate.

Compare battery-only, USB with a battery and USB with the battery disconnected. Capture the gauge voltage, state of charge, flags and the BLE byte. Allow for the firmware's first read delay of eight seconds and its 60-second polling interval. Verify how the board wires the gauge's battery-insertion pin and charger status signals before relying on them. A firmware update should report whether a battery is present and whether the reading is valid, with charging and USB power separately when the board exposes them. The app already treats percentage values outside 0–100 as unknown. [TI BQ27426 data sheet](https://www.ti.com/lit/ds/symlink/bq27426.pdf)

## Live listening

The recent ICS and MAX builds send sound levels and alert flags to the app. Their GATT tables lack the live audio stream and control characteristics. The older prototype also uses its stream characteristic for sound levels. The Flutter code contains a hidden listening screen. A supported implementation needs an audio stream in the current firmware, a matching packet format and app playback, then physical testing for audio quality, connection recovery and battery use. Begin with foreground playback on a confirmed hardware and firmware pair.
