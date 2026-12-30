"""Create the ignored BLE asset in a fresh CI checkout, without logging its values."""

import os
import re
from pathlib import Path

UUID = re.compile(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}")
FIXTURE = Path("test/fixtures/ble.env")


def archive_asset(value, fixture):
    # Accept a single line of space-separated NAME=UUID pairs in the workflow.
    if not value:
        raise ValueError("Set JACKJACK_BLE_ENV as a secret on the archive workflow.")
    required = dict(
        line.split("=", 1) for line in fixture.splitlines()
        if line.strip() and not line.startswith("#")
    )
    synthetic = {v.lower() for v in required.values()}
    pairs = {}
    for item in value.split():
        name, _, uuid = item.partition("=")
        if name not in required or name in pairs or not UUID.fullmatch(uuid):
            raise ValueError("Invalid or duplicate Bluetooth setting in JACKJACK_BLE_ENV.")
        if uuid.lower() in synthetic:
            raise ValueError("Test Bluetooth identifiers cannot be used in an archive.")
        pairs[name] = uuid
    if pairs.keys() != required.keys():
        raise ValueError("JACKJACK_BLE_ENV is missing required Bluetooth settings.")
    return "".join(f"{k}={v}\n" for k, v in pairs.items())


def prepare():
    action = os.environ.get("CI_XCODEBUILD_ACTION")
    fixture = FIXTURE.read_text()
    if action == "archive":
        if os.environ.get("CI_BUNDLE_ID") != "com.jackjack":
            raise ValueError("Choose the Jack Jack product (com.jackjack) for this archive.")
        asset = archive_asset(os.environ.get("JACKJACK_BLE_ENV"), fixture)
    elif action in {"analyze", "build", "build-for-testing", "test-without-building"}:
        asset = fixture
    else:
        raise ValueError("Unknown or missing CI_XCODEBUILD_ACTION.")
    # Exclusive creation protects a developer's existing .env, including symlinks.
    fd = os.open(".env", os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w") as out:
        out.write(asset)


if __name__ == "__main__":
    try:
        prepare()
    except (ValueError, OSError) as exc:
        raise SystemExit(f"error: {exc}") from None
