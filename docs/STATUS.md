# Matinee v1 status

All 13 implementation tasks are on `feat/v1`. [Pull request #1](https://github.com/skynette/matinee/pull/1) targets `main`. Leave it open for review.

[Run 52913133595](https://github.com/skynette/matinee/actions/runs/52913133595) passed all three jobs on `93ef556`. Linux ran 25 Core tests. The iPhone simulator passed 23 UI tests, including unfiltered accessibility audits on Home, Details, Player, Search and Settings. Reviewed 33 screenshots. The unsigned iPhone IPA was 19,635,377 bytes. Verified ZIP integrity, the executable, iOS 18 target, asset catalog, separate VLCKit framework, and absence of Fixtures, signing folders and a provisioning profile.

The [PR checks](https://github.com/skynette/matinee/pull/1/checks) track subsequent pushes, including this documentation and the three README screenshots. Use the run matching the current head for downloads. The IPA needs signing. See the [README](../README.md) for installation.

## Logo redesign

The new mark is a setting sun with a play cutout and two reflections. Keep the full icon opaque and the in-app mark transparent. Both share the paths and gradient in `scripts/make-icon.swift`. Run `swift scripts/make-icon.swift` from the repository root on a Mac to regenerate both. Pass `--svg` to export the full icon to standard output instead of writing the PNG. Check the raster at 1024, 180, 60 and 28 px and inspect Welcome, Home and About on the PR head. The separate launch film adds no startup work or video assets to the app.

## Device feedback and follow-up

The installed v1 build played MKV and MP4, restored PiP for folder and limited Photos playback, resumed, changed speed selection, and supported manual next, cancelling the countdown and marking episodes. Large embedded captions were visibly larger than Medium. The owner removed the temporary Photos source and revoked access. Keep tests independent of that library.

The same build lost the subtitle picker on both engines, even after nine seconds. It also obscured captions with the controls. Replace the fixed delay and global presenter with an explicit dismissal handoff and document pickers attached to the requesting screen. Reserve the measured control area only when needed. Preserve the native subtitle scale and use scaled fonts for app-drawn cues. An undetermined language tag can mask a useful track title. Prefer meaningful metadata, then a numbered track. Keep English and Japanese selection independent.

An empty provider root and slow picker were observed. The precise provider behaviour is unknown. Coordinate reads on a background task, report partial scans, prefer localized names, distinguish empty and filtered sources, and let an empty parent grant yield to a specific subfolder. Acknowledge opening Files immediately. Load the language list only when requested. Provide visible episode actions alongside long press and keep secondary labels scalable. One mirrored Search clear appeared stale. Retest with a physical keyboard and touch before attributing it to the app. Only the hit area and test identifier changed for Clear.

Local checks passed for 31 Core tests. Run 52933236236 found the missing Home notice case at the SwiftUI boundary. The Core tests now exercise that mapping directly. New simulator checks cover Files presentation, cancellation and real SRT selection, including a local AVPlayer item using the Photos playback path. Also check search clearing, large text, season switching, the actions menu, subtitle size after a direct seek, a provider root and 1.5× clock speed. Confirm native results on the PR head before installing. On the phone retest Files with a real provider, the caption layout and labels on the original material, picker responsiveness, touch-only search clearing and native accessibility settings.

Run 52937712513 passed 28 of 32 UI tests. Reviewed the screenshots and four failure recordings. Two successive clears reset the text and grid. Season switching, visible watched actions, Japanese audio selection, accessible sizes, all five audits and both caption sizes passed. Files opened for MKV, but the imported track stayed off. Only the document picker delegate now completes a pick. Confirm the new track even while paused and show its filename. Use the applied rate event to update the speed tick after the clock test measured 1.5× but the menu still showed 1×. The folder test needs to navigate back to Cancel and the AVPlayer test needs to handle controls fading during rotation.

[Run 52941607939](https://github.com/skynette/matinee/actions/runs/52941607939) verified the feedback fixes on `2545dc8`. All 31 Core and 32 simulator tests passed. Reviewed all 49 screenshots, including the imported SRT in both players, and verified the unsigned device archive.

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
| 9. Playback engines | Done | 2cb1f2a, 75eb1a7 | Run 52903397452 shows the second subtitle after seeking and during continuous playback, episode two playing, external subtitles and the broken file screen. Resume passed after termination with the player controls visible across launches. |
| 10. Folders and Photos | Done | 1d01beb | ScanDiff and native reconnect, empty folder, deleted file and relaunch passed on 52890550556. |
| 11. Video artwork | Done | d828bde | Reviewed the frame from local-artwork in 52890550556. Both colour checks passed. |
| 12. Settings and About | Done | a330ab2, 5e6e9ce | Keychain, controls, notices and source removal. Run 52884845037 rendered the 1024 px icon with CoreGraphics. Checked the original, a 60 px thumbnail and the Settings, About and source removal screenshots. Both Settings tests passed. |
| 13. PiP and final review | Native checks passed | e5e69ae, 0bcb57d, 32efd3b, 93ef556 | Implemented both PiP paths. All five accessibility audits passed with Reduce Motion. Reviewed the spec against the screenshots and checked shutdown, access leases and error handling. Device checks below. |

## Preview limits found

The cloud computer has no managed SwiftUI preview compiler and exposes only SSH. There is no live phone preview. For Tasks 6–8, exercised `DemoRoot` in the native simulator, including 375 × 667 bounds, iPhone 17 Pro Max, large text, scrolling, card interactions and landscape playback. Use the debug launch argument `-demo` in Xcode for the interactive library, or `-demo-empty` for Welcome.

## Decisions

- Use the verified Swift 6.2.4 toolchain on Debian 12. The original 6.2.0 archive failed to link Observation. Run `swift test --package-path Packages/MatineeCore` after every Core change.
- Let SwiftPM embed the exact VLCKit binary. Keep the asset catalog and exclude test videos from Release. Boot the simulator after dependency resolution. Superseded runs on a branch may be cancelled. Only completed runs with inspected screenshots count as native evidence.
- Use decimal file size limits. Keep the first episode of a backwards range. Unreadable names become Untitled and symbol-only titles stay distinct. Break size ties by source and path.
- Skip Specials during automatic play when there are regular seasons. Cap Recently added at 20. Keep Photos clips in Your videos. Preserve fixture history separately until a fresh test launch.
- Resolve bookmarks away from the main actor. Hold a scoped lease on the chosen folder while scanning, probing, taking frames, downloading or playing. Hide cached Photos clips until a restricted library has been rescanned.
- Use two concurrent frame requests at most. Stop requesting frames during playback. For Photos, try a local frame at 30% then 50%, or a poster if the full file is in iCloud. Keep stale metadata available through temporary network errors.
- On an MKV seek, recover only indexed UTF-8 cues spanning the video keyframe. Let the playback engine handle other formats. Photos accepts UTF-8 sidecar captions up to 8 MB without styling or floating-window overlays.
- Start playback when the drawable has a window and usable bounds. Use weak references in the Objective-C PiP bridge and native AVPlayerLayer support for Photos. Ignore late callbacks, detach observers and release access leases on close. Cancel automatic advance when background playback pauses.
- Show Details full screen. Size the Home hero above the tab bar. Keep the VoiceOver controls visible for tests that need to inspect an elapsed time during rotation or after relaunch. Test ordinary auto-hide separately.

## Review and known limits

- The native review found an overcropped local frame, poster labels on bright backgrounds, touches spilling into adjacent cards, and controls obscuring captions. Updated the frame crop, darkened the title area, constrained hit regions and reserved subtitle space.
- After three accessibility rounds, reviewed Apple's audit documentation and the element crops. Clipping, lazy rows and changing accessibility visibility left text under the floating tabs. Full-screen Details and the adjusted hero resolved the remaining contrast findings. Adaptive labels and stable Settings groups resolved Dynamic Type findings. No audit filters are applied.
- Reviewed a lock-screen artwork callback crash and isolated background image providers and Photos callbacks. A direct seek to 12 seconds skipped the 10-second cue before the 10.417-second keyframe. Both direct seek and continuous playback now show the actual second cue.
- The simulator verifies local playback, failure paths and accessible controls. Use the checklist for hardware, provider and account behaviour. TMDB tests use a fake HTTP client. A live API key has not been used. VLCKit is an unmodified beta and Xcode emits third-party header warnings.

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
