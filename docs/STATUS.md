# Status

**Now:** Task 12 on feat/v1. Check the latest Actions head and inspect screenshots before ticking native checks. See docs/plan.md for remaining steps.

## Tasks

| Task | State | Commit | How it was checked |
|---|---|---|---|
| 1. Simulator playback | Done | f949b5d | [Run 52874960601](https://github.com/skynette/matinee/actions/runs/52874960601) passed all 3 jobs. Verified colour pattern and timecode on iPhone 17 Pro Max with elapsed time 3 s. IPA 18,618,326 bytes, embedded framework, no Fixtures or signatures. |
| 2. Filename parser | Done | 927b07b | 4 Swift tests passed including 17 filename cases and 7 safety cases. |
| 3. Library and subtitles | Done | 276be19 | 8 tests passed. 5,000-file grouping took 0.252 s on Linux after compiling season expressions once. |
| 4. Progress, storage and home feed | Done | eabeb4d | 12 tests passed including fresh-store reads and corrupt backup recovery. |
| 5. TMDB | Done | b3cc459 | 16 tests passed. Fake HTTP verified auth, 401 stop, 429 retry, four-request ceiling, title privacy and cache age. |
| 6. Home | Native checks passed, live preview unavailable | 3810034, efe6350 | Reviewed runs 52878319252 and 52879732080 including Welcome, Home, compact 375 × 667 bounds, large text, rows, clips and MKV. Moved poster titles onto darker area. |
| 7. Details and Search | In progress | 7b26aeb | 18 Core tests passed. Native review pending. |
| 8. Player controls | Native checks pending | 354073d | 20 Core tests passed including clock, stacked seeks, scrubber and next episode rules. |
| 9. Playback engines | Native checks pending | 2cb1f2a | Added fixture tests for tracks, subtitles, episode transition, broken files and termination. |
| 10. Folders and Photos | Native checks pending | 1d01beb | 21 Core tests passed, including ScanDiff. Added a reconnect UI test and cached library startup. |
| 11. Video artwork | Native checks pending | d828bde | Added a UI check for both red and green fixture bars on Home without a key. |
| 12. Settings and About | Native checks pending | a330ab2 | Keychain, controls, notices and source removal. Run 52884845037 rendered the 1024 px icon with CoreGraphics. Checked the original and a 60 px thumbnail. |

## Workspace

- Installed Swift version 6.2.4 (swift-6.2.4-RELEASE), target x86_64-unknown-linux-gnu, from the signed Debian 12 archive.
- `gh auth status` reported an active HTTPS account. `git push -u origin feat/v1` created the branch from `main` at e74f09c. `gh run list --branch feat/v1` succeeded with no previous runs.

## Decisions

- The app job renders the icon when missing or dispatched manually. This allows the initial render on the feature branch without editing main.

- Fetch visible artwork lazily. Keep cache eviction off the main actor and use at most two frame requests. Recheck frames after closing the player.

- Hold a lease on the selected folder while scanning, downloading or playing. Handle limited Photos by rescanning the authorised subset. Return to booting after package restore because pre-boot increased cache time.

- Keep fixture progress separate in Application Support. Only clear the test history when launched with -fresh.

- Swift 6.2.0 on Debian failed linking libswiftObservation with GNU ld. Use the signed 6.2.4 patch release, verified twice with the default linker.

- Core-only pushes use local Swift Testing and the Linux job. New pushes cancel superseded macOS runs. Only completed runs with reviewed screenshots count for UI validation.

- Reuse expired metadata during temporary network errors and retry later. No live key is needed for tests.

- Specials stay out of automatic play when a show has regular seasons. Recent titles are capped at 20. Photos appear only in Your videos.

- Break size ties by source and relative path for repeatable selection. Use decimal KB and MB thresholds.

- A name containing no readable characters becomes Untitled. A backwards episode range retains its first episode.

- Remove Xcode 26’s index and UUID suffix from screenshot names. Verified against the downloaded smoke attachment.

- Run 52873987750 passed Core but stopped during asset compilation. Leave the app icon setting empty until Task 12 supplies AppIcon. Save the large package cache after resolution so a failed test build can reuse it.
- Run 52874457732 compiled both targets and copied VLCKit.framework, then failed on a second copy of a nonexistent bare VLCKit file. Rely on SwiftPM for embedding and check the packaged binary in CI.

- Use an asset named Ink for the launch colour. Exclude the Fixtures folder resource from Release and enforce this in the packaging job.
- Start playback only once the drawable is in a window and has nonzero bounds. The counter reads the player's millisecond clock.

## Preview limits found

This machine lacks the managed SwiftUI preview compiler volume and exposes only SSH. Use the same DemoRoot in simulator tests for small and large iPhones. Live preview remains unverified.

## Known problems

Run 52884548928 found NSMetadataItem(url:) unavailable on iOS. Use NSMetadataQuery for iCloud progress. Run 52883355499 stopped at a Swift optional audio property. Use optional chaining for VLCAudio. Run 52881518862 passed Details, Search and Home. Screenshot upload rejected quoted diagnostic names. Start the demo near the end directly to avoid the finished rule and rotate before tapping Play. Rerun and inspect.

## Only a real iPhone can confirm

Sustained 10-bit HEVC playback and heat, Picture in Picture, lock-screen controls,
interruptions by phone calls, On My iPhone folder access, iCloud downloads and performance with a large library.
