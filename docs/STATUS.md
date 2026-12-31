# Status

**Now:** Task 13 on feat/v1. Check the latest Actions head and inspect screenshots before ticking native checks. See docs/plan.md for remaining steps.

## Tasks

| Task | State | Commit | How it was checked |
|---|---|---|---|
| 1. Simulator playback | Done | f949b5d | [Run 52874960601](https://github.com/skynette/matinee/actions/runs/52874960601) passed all 3 jobs. Verified colour pattern and timecode on iPhone 17 Pro Max with elapsed time 3 s. IPA 18,618,326 bytes, embedded framework, no Fixtures or signatures. |
| 2. Filename parser | Done | 927b07b | 4 Swift tests passed including 17 filename cases and 7 safety cases. |
| 3. Library and subtitles | Done | 276be19 | 8 tests passed. 5,000-file grouping took 0.252 s on Linux after compiling season expressions once. |
| 4. Progress, storage and home feed | Done | eabeb4d | 12 tests passed including fresh-store reads and corrupt backup recovery. |
| 5. TMDB | Done | b3cc459 | 16 tests passed. Fake HTTP verified auth, 401 stop, 429 retry, four-request ceiling, title privacy and cache age. |
| 6. Home | Native checks passed, live preview unavailable | 3810034, efe6350 | Reviewed runs 52878319252 and 52879732080 including Welcome, Home, compact 375 × 667 bounds, large text, rows, clips and MKV. Moved poster titles onto darker area. |
| 7. Details and Search | Native checks passed | 7b26aeb | 18 Core tests. Run 52884845037 passed all three Details and Search tests. |
| 8. Player controls | Native checks passed | 354073d | 20 Core tests. Reviewed landscape player, hidden controls, tracks, next episode and failure in 52884845037. |
| 9. Playback engines | Done | 2cb1f2a, 75eb1a7 | Run 52903397452 shows the second subtitle after seeking and during continuous playback, episode two playing, external subtitles and the broken file screen. Resume passed in 52890550556. Rechecking after a launch timeout and hidden controls. |
| 10. Folders and Photos | Done | 1d01beb | ScanDiff and native reconnect, empty folder, deleted file and relaunch passed on 52890550556. |
| 11. Video artwork | Done | d828bde | Reviewed the frame from local-artwork in 52890550556. Both colour checks passed. |
| 12. Settings and About | Done | a330ab2, 5e6e9ce | Keychain, controls, notices and source removal. Run 52884845037 rendered the 1024 px icon with CoreGraphics. Checked the original, a 60 px thumbnail and the Settings, About and source removal screenshots. Both Settings tests passed. |
| 13. PiP and final review | In progress | e5e69ae, 91902cb, 96c84f1 | 24 Core tests passed. Added two PiP paths, five accessibility audits with Reduce Motion, empty folder and vanished file tests. |

## Workspace

- Installed Swift version 6.2.4 (swift-6.2.4-RELEASE), target x86_64-unknown-linux-gnu, from the signed Debian 12 archive.
- `gh auth status` reported an active HTTPS account. `git push -u origin feat/v1` created the branch from `main` at e74f09c. `gh run list --branch feat/v1` succeeded with no previous runs.

## Decisions

- Treat names containing only symbols as distinct titles. Stop a pending auto-advance when background playback pauses. Ignore callbacks from a closed player.
- Bridge the three Objective-C drawable protocols in VLCEngineDrawable. Keep references to the view, player and PiP controller weak. AVPlayer uses its native layer controller.
- Photos cards try a frame at 30% then 50%, using the Photos poster if extracting a frame requires the entire iCloud video. Photos playback supports plain UTF-8 timed subtitles up to 8 MB in the app, without styling in the floating PiP window.
- Resolve bookmarks away from the main actor. Suppress cached Photos entries until a restricted library has been rescanned.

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

Run 52910807739 passed every accessibility audit and all playback tests. Reviewed all 33 screenshots against the spec. Details now shows the third episode and the Home heading clears the tabs. The watched screenshot already shows Play S1 E5, so an unconditional downward swipe dismissed Details before checking the button. Scroll only if the button is outside the viewport. Reviewed player shutdown and observation cancellation, late callbacks, folder leases, background file work and surfaced errors.

Run 52907564195 passed 25 Core tests and 22 of 23 simulator tests. All playback, termination, reconnect, art, Dynamic Type, Search, Player and Settings checks passed. Reviewed all 33 named shots and three contrast issue crops. The only errors were text rectangles under the tab bar on Home and Details. Clipping, lazy stacks and accessibility visibility left those rectangles in the inspector. Size the hero against usable height above the bar, and let Details own the full screen with standard back navigation. Restore all headings and episodes to VoiceOver. Run every audit without exclusions.

Run 52906132592 passed Core. Swift 6 rejected a transfer of AVAsset from a Photos completion handler. Transfer a single immutable input to the frame actor. The callback never uses it again.

Run 52903397452 timed out on the first six simulator launches while acquiring background assertions. Wait for simulator boot after resolving dependencies and use the booted device for the suite. Preserve VoiceOver controls when checking elapsed time after termination. Keep ordinary auto-hide coverage in PlayerTests. Use sendable Photos callbacks to isolate background deliveries from the main actor and the frame request actor.

Run 52900477169 confirmed the MKV subtitle on continuous playback and a skipped cue on direct seek. The cue starts at 10 s and precedes the 10.417 s keyframe. Read indexed UTF-8 cues that span the last video keyframe and finish them at their own end time. Leave other subtitle rendering with the player. Core now passes 25 tests, including the original file and broken MKV. The attached subtitle selection needs asynchronous verification. Wait for the missing-file screen to finish closing before checking Home. Recheck offscreen contrast and Dynamic Type using stable stacks and native scroll visibility.

Run 52896795002 passed 21 of 23 tests. The episode-two screenshot shows S1 E2 playing. The track test missed Pause during rotation. Run it with VoiceOver controls and reserve space for subtitles. Reviewed the five remaining element captures and Apple’s XCUIApplication.performAccessibilityAudit documentation after three audit rounds. Tried contrast panels, clipping scroll views and clear space above the tab bar. Some text behind the bar was still being measured. Use lazy vertical rows, grouped episode labels, a separate search prompt and native navigation pickers. Keep every audit type enabled.

Run 52894077969 confirmed rotation and selecting Japanese and English. At 15 s the expected caption was missing despite the tick. Use the VLCKit text track list API, recheck selection after playback and compare a direct seek with playing through the cue. Rotation let controls hide during XCTest taps. Test next, resume and outside subtitles with VoiceOver controls kept open, preserving the regular hide tests. Audit round two improved player contrast. Give poster text its own panel, use a scalable search field, fit action labels by scrolling and keep content clear of the tab bar.

Run 52890550556 reached the simulator and passed 20 of 23 tests. Verified real playback, the corrupt file alert, external English subtitle, Japanese and subtitle checkmarks, resume after termination and episode advancement in the recording. The next episode title hid during rotation. Reveal controls to check the second episode and distinguish the player Play control from Home. Address contrast, clipping and scaling reported by the five audits. Retest and inspect the actual subtitles.

## Earlier diagnostics

Run 52890074204 compiled the AVKit path. Make the nested drawable callback references explicit for Swift 6.

Run 52888485070 passed 24 Core tests. The app compiler required nonisolated AVKit delegate callbacks. Marshal state changes to the main actor and ignore callbacks after close.

Run 52884845037 passed 13 of 20 simulator tests. Reviewed all 21 screenshots and the crash reports. The lock-screen artwork request ran off the main actor and tripped a queue assertion. Use a sendable image provider. The artwork screenshot showed an overcropped frame and the Search hierarchy showed oversized images catching neighbours’ touches. Constrain hit regions and use a wide hero frame. Recheck fixture playback and the new access tests.

Run 52884548928 found NSMetadataItem(url:) unavailable on iOS. Use NSMetadataQuery for iCloud progress. Run 52883355499 stopped at a Swift optional audio property. Use optional chaining for VLCAudio. Run 52881518862 passed Details, Search and Home. Screenshot upload rejected quoted diagnostic names. Start the demo near the end directly to avoid the finished rule and rotate before tapping Play. Rerun and inspect.

## Failure cases from section 9

| Case | Verification |
|---|---|
| Missing folder | ScanDiff and testProgressSurvivesMissingSource retain titles and progress. Device picker needed for a real provider revocation. |
| iCloud placeholder | A real iCloud Drive account is required to check progress, cancellation and replay. |
| Deleted after scan | testMissingVideoAfterScan checks Close and Rescan. |
| Broken video | testBrokenReel plays a real invalid file. The engine has a nine-second opening deadline. |
| Photos denied or limited | Check both on an iPhone with a Photos library, including changing the permitted subset in Settings. |
| Offline | Fake HTTP tests exercise the optional metadata path. Fixture tests play local media without a key. |
| Empty folder | testEmptyFolder scans an empty directory and checks the picker action. |
| Phone call or disconnected headphones | Requires actual audio interruptions and hardware routes. |
| Process terminated | testResumeAfterTermination relaunches after a periodic write. |

## Only a real iPhone can confirm

### Ten-minute device check

Prepare a 10-bit HEVC clip, a large folder, a cloud-only file and headphones.

1. **0–2 min** Choose a folder under On My iPhone. Play HEVC, rotate, seek, change audio and subtitles. Check smoothness, audio sync and heat throughout.
2. **2–3 min** Start Picture in Picture. Switch apps, pause, seek and return. Repeat with a Photos video.
3. **3–4 min** Check title, cover, play, pause and ten-second skips on the lock screen and headphones. Disconnect headphones and check that playback pauses.
4. **4–5 min** Take a call during a film. Confirm that playback stays paused until you resume.
5. **5–6 min** Relaunch and check the folder and progress. Move it in Files, reconnect if prompted and verify the same episode resumes.
6. **6–7 min** Play an iCloud placeholder. Cancel during progress and try again. Confirm playback after download.
7. **7–8 min** Deny Photos access, then grant limited access. Choose more videos and play an iCloud clip.
8. **8–10 min** Add a large library, scroll while scanning, search and play immediately. Try VoiceOver and Reduce Motion, and repeat playback offline. Check sustained heat again during a full-length film.
