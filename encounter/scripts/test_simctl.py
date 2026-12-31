"""Replay CoreSimulator state changes with no Apple host or real app data."""
import subprocess
import unittest
from unittest.mock import call, patch

from duo import simctl


class RegistryTests(unittest.TestCase):
    def test_registry_wait_only_changes_after_boot(self):
        with patch("builtins.print"), patch("duo.simctl.subprocess.run") as command:
            command.return_value.stdout = '{"devices":{"runtime":[{"udid":"selected","state":"Booted"}]}}'
            simctl.execute("install", "selected", "App")
            simctl.execute("check", "selected")
            self.assertEqual([(c.args[0][2], c.kwargs["timeout"]) for c in command.call_args_list],
                             [("list", 45), ("bootstatus", 360), ("list", 120), ("install", 360), ("list", 45)])


class SimulatorTests(unittest.TestCase):
    def setUp(self):
        runner = patch.object(simctl, "run")
        self.run_simctl = runner.start()
        self.addCleanup(runner.stop)
        status = patch.object(simctl, "state")
        self.state = status.start()
        self.addCleanup(status.stop)
        # Keep simulated warnings out of real CI annotations.
        output = patch("builtins.print")
        self.output = output.start()
        self.addCleanup(output.stop)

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

    def test_post_boot_registry_timeout_stops_before_install(self):
        self.state.side_effect = ["Shutdown", subprocess.TimeoutExpired("list", 120)]
        with self.assertRaises(subprocess.TimeoutExpired):
            simctl.execute("install", "selected", "App")
        self.assertEqual(self.state.call_args_list, [call("selected"), call("selected", timeout=120)])
        self.run_simctl.assert_called_once_with("bootstatus", "selected", "-b", timeout=360)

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

    def test_timeout_never_replays_install(self):
        self.state.return_value = "Booted"
        self.run_simctl.side_effect = [None, subprocess.TimeoutExpired("install", 360)]
        with self.assertRaises(subprocess.TimeoutExpired):
            simctl.execute("install", "selected", "App")
        self.assertEqual(self.run_simctl.call_args_list, [
            call("bootstatus", "selected", "-b", timeout=360),
            call("install", "selected", "App", timeout=360)])

    @patch("duo.simctl.time.sleep")
    def test_terminate_timeout_proves_shutdown_and_same_installation(self, sleep):
        self.state.side_effect = ["Booted", "Shutting Down", "Shutdown", "Booted"]
        self.run_simctl.side_effect = [
            subprocess.TimeoutExpired("terminate", 60), "/app", "/data", None, None, "/app", "/data"]
        simctl.execute("terminate", "selected", "org.example.shop")
        self.assertIn("::warning::simctl terminate timed out after 60s", self.output.call_args_list[0].args[0])
        sleep.assert_called_once_with(1)
        self.assertEqual(self.state.call_args_list, [call("selected")] * 3 + [call("selected", timeout=120)])
        installed = [call("get_app_container", "selected", "org.example.shop", kind, capture=True)
                     for kind in ("app", "data")]
        self.assertEqual(self.run_simctl.call_args_list, [
            call("terminate", "selected", "org.example.shop", timeout=60), *installed,
            call("shutdown", "selected", timeout=120), call("bootstatus", "selected", "-b", timeout=360),
            *installed])

    def test_ordinary_terminate_failure_is_not_a_timeout(self):
        self.state.return_value = "Booted"
        self.run_simctl.side_effect = subprocess.CalledProcessError(3, "terminate")
        with self.assertRaisesRegex(RuntimeError, "terminate failed"):
            simctl.execute("terminate", "selected", "org.example.shop")
        self.run_simctl.assert_called_once_with("terminate", "selected", "org.example.shop", timeout=60)

    def test_ambiguous_termination_recovery_fails_without_retry(self):
        for states, results, error in [
            (["Shutdown"], [], "before termination recovery"),
            (["Booted"], ["/app", ""], "verify data container"),
            (["Booted"], ["/app", "/app"], "verify data container"),
            (["Booted", "Booted"], ["/app", "/data", None], "Expected Shutdown"),
            (["Booted", "Shutdown", "Booting"], ["/app", "/data", None, None], "after bootstatus"),
            (["Booted", "Shutdown", "Booted"], ["/app", "/data", None, None, "/new", "/data"], "changed"),
            (["Booted", "Shutdown", "Booted"], ["/app", "/data", None, None, "/app", "/new"], "changed"),
        ]:
            with self.subTest(states=states, results=results):
                self.state.side_effect = states
                self.run_simctl.side_effect = [subprocess.TimeoutExpired("terminate", 60), *results]
                with self.assertRaisesRegex(RuntimeError, error):
                    simctl.execute("terminate", "selected", "org.example.shop")

    @patch("duo.simctl.time.monotonic", side_effect=[0, 61])
    def test_stuck_shutdown_never_reaches_boot(self, _clock):
        self.state.side_effect = ["Booted", "Shutting Down"]
        self.run_simctl.side_effect = [subprocess.TimeoutExpired("terminate", 60), "/app", "/data", None]
        with self.assertRaisesRegex(RuntimeError, "stuck shutting down"):
            simctl.execute("terminate", "selected", "org.example.shop")
        self.assertEqual(self.run_simctl.call_args, call("shutdown", "selected", timeout=120))

    def test_recovery_timeout_propagates(self):
        self.state.return_value = "Booted"
        self.run_simctl.side_effect = [subprocess.TimeoutExpired("terminate", 60), "/app", "/data",
                                       subprocess.TimeoutExpired("shutdown", 120)]
        with self.assertRaises(subprocess.TimeoutExpired) as failure:
            simctl.execute("terminate", "selected", "org.example.shop")
        self.assertEqual(failure.exception.cmd, "shutdown")
