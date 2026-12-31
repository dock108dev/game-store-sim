"""Replay CoreSimulator state changes with no Apple host or real app data."""
import subprocess
import unittest
from unittest.mock import call, patch

from duo import simctl


class SimulatorTests(unittest.TestCase):
    def setUp(self):
        runner = patch.object(simctl, "run")
        self.run_simctl = runner.start()
        self.addCleanup(runner.stop)
        status = patch.object(simctl, "state")
        self.state = status.start()
        self.addCleanup(status.stop)

    def test_boot_after_shutdown_on_selected_device_only(self):
        self.state.side_effect = ["Shutdown", "Booted"]
        simctl.execute("install", "selected", "App")
        self.assertEqual(self.run_simctl.call_args_list, [
            call("bootstatus", "selected", "-b", timeout=360),
            call("install", "selected", "App", timeout=360)])

    @patch("duo.simctl.time.sleep")
    def test_wait_for_inflight_shutdown(self, sleep):
        self.state.side_effect = ["Shutting Down", "Shutdown", "Booted"]
        simctl.execute("install", "selected", "App")
        sleep.assert_called_once_with(1)
        self.run_simctl.assert_has_calls([
            call("bootstatus", "selected", "-b", timeout=360),
            call("install", "selected", "App", timeout=360)])

    def test_failing_boot_cannot_reach_install(self):
        self.state.return_value = "Shutdown"
        with self.assertRaisesRegex(RuntimeError, "after bootstatus"):
            simctl.execute("install", "selected", "App")
        self.run_simctl.assert_called_once_with("bootstatus", "selected", "-b", timeout=360)

    def test_shutdown_during_install_retries_once_without_uninstall(self):
        self.state.side_effect = ["Booted", "Booted", "Shutdown", "Shutdown", "Booted"]
        self.run_simctl.side_effect = [None, subprocess.CalledProcessError(149, "install"), None, None]
        simctl.execute("install", "selected", "App")
        self.assertEqual([c.args for c in self.run_simctl.call_args_list], [
            ("bootstatus", "selected", "-b"), ("install", "selected", "App"), ("bootstatus", "selected", "-b"),
            ("install", "selected", "App")])

    def test_timeout_never_replays_launch(self):
        self.state.return_value = "Booted"
        self.run_simctl.side_effect = subprocess.TimeoutExpired("launch", 360)
        with self.assertRaises(subprocess.TimeoutExpired):
            simctl.execute("launch", "--stderr=log", "selected", "org.example.shop")
        self.state.assert_called_once_with("selected")
        self.run_simctl.assert_called_once()
