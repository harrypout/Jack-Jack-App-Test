"""Exercise the Xcode Cloud asset guard using only generated test data."""

import os
import tempfile
import unittest
import uuid
from pathlib import Path
from unittest.mock import patch

import prepare_cloud_ble as cloud


class CloudAssetTest(unittest.TestCase):
    def setUp(self):
        fixture = cloud.FIXTURE.resolve()
        self.sample = fixture.read_text()
        self.keys = [s.partition("=")[0] for s in self.sample.splitlines() if "=" in s]
        self.pairs = [f"{key}={uuid.uuid4()}" for key in self.keys]
        self.env = {
            "CI_XCODEBUILD_ACTION": "archive",
            "CI_BUNDLE_ID": "com.jackjack",
            "JACKJACK_BLE_ENV": " ".join(self.pairs),
        }
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.addCleanup(os.chdir, Path.cwd())
        os.chdir(temp.name)
        fixture_path = patch.object(cloud, "FIXTURE", fixture)
        fixture_path.start()
        self.addCleanup(fixture_path.stop)
        self.asset = Path(".env")

    def test_archive_recreates_only_the_expected_pairs(self):
        with patch.dict(os.environ, self.env, clear=True):
            cloud.prepare()
        self.assertEqual(self.asset.read_text().splitlines(), self.pairs)
        self.assertEqual(self.asset.stat().st_mode & 0o077, 0)

    def test_bad_archive_input_never_writes_an_asset_or_echoes_values(self):
        fixture_pair = next(s for s in self.sample.splitlines() if "=" in s)
        for value in (
            "",
            " ".join(self.pairs[1:]),
            " ".join(self.pairs + [self.pairs[0]]),
            " ".join(self.pairs + ["OTHER=value"]),
            " ".join(self.pairs[:-1] + [self.keys[-1] + "=broken"]),
            " ".join([fixture_pair] + self.pairs[1:]),
        ):
            with patch.dict(os.environ, dict(self.env, JACKJACK_BLE_ENV=value), clear=True):
                with self.assertRaises(ValueError) as caught:
                    cloud.prepare()
                self.assertNotIn(self.pairs[1], str(caught.exception))
                self.assertFalse(self.asset.exists())

    def test_wrong_product_and_unknown_action_fail_closed(self):
        for update in ({"CI_BUNDLE_ID": "example.other"}, {"CI_XCODEBUILD_ACTION": ""}):
            with patch.dict(os.environ, dict(self.env, **update), clear=True):
                with self.assertRaises(ValueError):
                    cloud.prepare()
                self.assertFalse(self.asset.exists())

    def test_never_overwrites_an_existing_asset(self):
        self.asset.write_text("keep")
        with patch.dict(os.environ, self.env, clear=True):
            with self.assertRaises(FileExistsError):
                cloud.prepare()
        self.assertEqual(self.asset.read_text(), "keep")

    def test_simulator_uses_the_fixture_even_if_a_secret_is_present(self):
        env = dict(self.env, CI_XCODEBUILD_ACTION="build-for-testing")
        with patch.dict(os.environ, env, clear=True):
            cloud.prepare()
        self.assertEqual(self.asset.read_text(), self.sample)


if __name__ == "__main__":
    unittest.main()
