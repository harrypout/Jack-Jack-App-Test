#!/usr/bin/env python3
"""Fingerprint a combined ICS firmware build for the crystal-less V0.3 board."""

import argparse
import hashlib
import json
from pathlib import Path


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def domain_report(build: Path, domain: str, image_name: str) -> dict:
    directory = build / domain / "zephyr"
    config = directory / ".config"
    settings = dict(
        line.split("=", 1)
        for line in config.read_text().splitlines()
        if line.startswith("CONFIG_") and "=" in line
    )
    return {
        "image_sha256": sha256(directory / image_name),
        "config_sha256": sha256(config),
        "internal_rc": settings.get("CONFIG_CLOCK_CONTROL_NRF_K32SRC_RC") == "y",
        "external_crystal": settings.get("CONFIG_CLOCK_CONTROL_NRF_K32SRC_XTAL") == "y",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, help="Ics_v2 project with a sysbuild build directory")
    parser.add_argument("--version", required=True, help="Firmware build or release identifier")
    parser.add_argument("--source-revision", required=True, help="Source commit or package hash")
    parser.add_argument("--sdk", required=True, help="Exact SDK and toolchain version")
    args = parser.parse_args()

    build = args.project / "build"
    try:
        image_sha256 = sha256(build / "merged.hex")
        domains = {
            "application": domain_report(build, "Ics_v2", "zephyr.signed.hex"),
            "mcuboot": domain_report(build, "mcuboot", "zephyr.hex"),
        }
    except OSError as exc:
        parser.exit(2, f"Could not read the firmware build inputs: {exc}\n")

    clock_ok = all(
        domain["internal_rc"] and not domain["external_crystal"]
        for domain in domains.values()
    )
    manifest = {
        "board_profile": "Sound Sensor V0.3 without an LF crystal",
        "microphone": "ICS-43434",
        "firmware_version": args.version,
        "source_revision": args.source_revision,
        "sdk": args.sdk,
        "merged_hex_sha256": image_sha256,
        "domains": domains,
        "clock_configuration_ok": clock_ok,
    }
    print(json.dumps(manifest, indent=2))
    return 0 if clock_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
