"""Bound CoreSimulator operations on a single selected disposable device."""
import json
import subprocess
import sys
import time


def run(*args, timeout=45, capture=False):
    return subprocess.run(["xcrun", "simctl", *args], timeout=timeout, check=True,
                          stdout=subprocess.PIPE if capture else None, text=True).stdout


def state(device, timeout=45):
    devices = json.loads(run("list", "devices", "available", "-j", timeout=timeout, capture=True))["devices"]
    for rows in devices.values():
        for row in rows:
            if row["udid"] == device:
                return row["state"]
    raise RuntimeError("Selected Simulator unavailable. No substitute device or fresh container allowed.")


def settled_state(device):
    current = state(device)
    print(f"Selected Simulator {device} state={current}", flush=True)
    deadline = time.monotonic() + 60
    while current == "Shutting Down":
        if time.monotonic() >= deadline:
            raise RuntimeError("Selected Simulator stuck shutting down")
        time.sleep(1)
        current = state(device)
    return current


def bootstatus(device):
    # -b boots a shutdown device without erasing the existing app.
    run("bootstatus", device, "-b", timeout=360)
    # On a cold hosted boot the System App may finish while the device
    # registry is still busy. Bound only that read separately from live checks.
    start = time.monotonic()
    after = state(device, timeout=120)
    print(f"Post-boot registry check for {device} took {time.monotonic()-start:.1f}s", flush=True)
    if after != "Booted":
        raise RuntimeError(f"Expected Booted after bootstatus, found {after}")
    print(f"Selected Simulator {device} ready", flush=True)


def ready(device, installing=False):
    before = settled_state(device)
    if installing or before != "Booted":
        bootstatus(device)


def containers(device, bundle):
    paths = []
    for kind in ("app", "data"):
        path = run("get_app_container", device, bundle, kind, capture=True).strip()
        if not path.startswith("/") or path == "/" or "\n" in path or path in paths:
            raise RuntimeError(f"Could not verify {kind} container for {bundle}")
        paths.append(path)
    return paths


def recover_termination(device, bundle, timeout):
    # A timeout leaves the process state unknown. Require a verified cold
    # boundary on this device. Never retry terminate, launch or the trial.
    print(f"::warning::simctl terminate timed out after {timeout}s for {bundle} on {device}. "
          "Checking installation and restarting the same Simulator once.", flush=True)
    current = state(device)
    if current != "Booted":
        raise RuntimeError(f"Expected Booted before termination recovery, found {current}")
    installed = containers(device, bundle)
    run("shutdown", device, timeout=120)
    after = settled_state(device)
    if after != "Shutdown":
        raise RuntimeError(f"Cannot confirm termination. Expected Shutdown, found {after}")
    print(f"Selected Simulator {device} reached Shutdown after terminate timeout", flush=True)
    bootstatus(device)
    if containers(device, bundle) != installed:
        raise RuntimeError(f"App or data container changed during termination recovery for {bundle}")
    print(f"Verified termination by restart with unchanged app and data containers for {bundle}", flush=True)


def execute(operation, *args):
    device = next(arg for arg in args if not arg.startswith("--"))
    if operation == "check":
        current = state(device)
        if current != "Booted":
            raise RuntimeError(f"Expected Booted during trial, found {current}")
        return
    if operation in ("ready", "install", "launch"):
        ready(device, installing=operation == "install")
    if operation == "ready":
        return
    try:
        run(operation, *args, timeout=360 if operation in ("install", "launch") else 60)
    except subprocess.TimeoutExpired as error:
        if operation != "terminate" or len(args) != 2:
            raise
        recover_termination(device, args[1], error.timeout)
    except subprocess.CalledProcessError:
        # Shutdown can race the state check. Never retry a launch or an
        # ambiguous timeout, and never discard the first installation error.
        current = state(device)
        if operation != "install" or current != "Shutdown":
            raise RuntimeError(f"{operation} failed, current state={current}") from None
        print("::warning::Simulator shut down during install. Rebooting same device once.", flush=True)
        ready(device, installing=True)
        run(operation, *args, timeout=180)


if __name__ == "__main__":
    try:
        execute(*sys.argv[1:])
    except (RuntimeError, subprocess.SubprocessError, OSError, ValueError, KeyError) as error:
        print(f"::error::CoreSimulator {sys.argv[1]} infrastructure failure: {error}", file=sys.stderr)
        sys.exit(1)
