#!/usr/bin/env bash
set -euo pipefail
xcode=/Applications/Xcode_26.6.app
if [[ ! -d "$xcode" ]]; then
    xcode=$(python3 - <<'PY'
from pathlib import Path
import re

choices = list(Path("/Applications").glob("Xcode_26*.app"))
if not choices:
    raise SystemExit("Xcode 26 is required")
print(max(choices, key=lambda app: tuple(map(int, re.findall(r"\d+", app.stem)))))
PY
)
fi
sudo xcode-select -s "$xcode/Contents/Developer"
xcodebuild -version
brew install xcodegen
if ! command -v xcbeautify >/dev/null; then
    brew install xcbeautify
fi
mkdir -p build
xcodegen generate
