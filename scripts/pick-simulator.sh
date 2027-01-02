#!/usr/bin/env bash
set -euo pipefail
xcrun simctl list devices available --json | python3 -c '
import json, sys

prefix = "com.apple.CoreSimulator.SimRuntime.iOS-"
phones = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if not runtime.startswith(prefix):
        continue
    version = tuple(map(int, runtime[len(prefix):].split("-")))
    for device in devices:
        name = device["name"]
        if name.startswith("iPhone") and device.get("isAvailable", True):
            phones.append((version, "Pro" in name, name, device["udid"]))
if not phones:
    sys.exit("No available iPhone simulator")
print(max(phones)[-1])
'
