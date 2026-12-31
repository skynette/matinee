"""Give xcresulttool attachments stable, readable names without losing duplicates."""

import json
from pathlib import Path
import re
import sys

directory = Path(sys.argv[1])
manifest = json.loads((directory / "manifest.json").read_text())
for test in manifest:
    for attachment in test["attachments"]:
        source = directory / Path(attachment["exportedFileName"]).name
        name = Path(attachment["suggestedHumanReadableName"]).name
        if not name or name in {".", ".."}:
            continue
        if not name.lower().endswith(source.suffix.lower()):
            name += source.suffix
        # Xcode 26 appends an index and UUID to the original XCTAttachment name.
        stem = re.sub(r"_\d+_[0-9a-fA-F-]{36}$", "", Path(name).stem)
        stem = re.sub(r"[^a-zA-Z0-9 _.-]", "_", stem)[:140]
        name = stem + source.suffix
        destination = directory / name
        if destination == source:
            continue
        counter = 1
        while destination.exists():
            counter += 1
            destination = directory / f"{Path(name).stem}-{counter}{source.suffix}"
        source.rename(destination)
        attachment["exportedFileName"] = destination.name
(directory / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
