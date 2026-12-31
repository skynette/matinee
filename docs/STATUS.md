# Status

**Now:** Task 1 on `feat/v1`. Check the iOS workflow for the current head, inspect
the smoke screenshot, and verify the IPA before starting Task 2. Read AGENTS.md,
docs/spec.md, docs/plan.md and the VLCKit 4 headers before continuing.

## Tasks

| Task | State | Commit | How it was checked |
|---|---|---|---|
| 1. Simulator playback | Awaiting Actions | feat: play an MKV through VLCKit on CI | Swift 6.2 on Linux passed 1 Core test. Both packages built, app and UI tests parsed, actionlint passed. Simulator selector and attachment exporter checked with sample inputs. |

## Workspace

- Installed Swift version 6.2 (swift-6.2-RELEASE), target x86_64-unknown-linux-gnu, from the signed Debian 12 archive.
- `gh auth status` reported an active HTTPS account. `git push -u origin feat/v1` created the branch from `main` at e74f09c. `gh run list --branch feat/v1` succeeded with no previous runs.

## Decisions

- Use an asset named Ink for the launch colour. Exclude the Fixtures folder resource from Release and enforce this in the packaging job.
- Start playback only once the drawable is in a window and has nonzero bounds. The counter reads the player's millisecond clock.

## Preview limits found

DemoRoot is scheduled for Task 6.

## Known problems

Native compilation, playback and packaging still need validation. Do not proceed to Tasks 2–13 until Task 1 passes.

## Only a real iPhone can confirm

Sustained 10-bit HEVC playback and heat, Picture in Picture, lock-screen controls,
interruptions by phone calls, On My iPhone folder access, iCloud downloads and performance with a large library.
