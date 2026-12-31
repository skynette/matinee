# Matinee Implementation Plan

> **For agentic workers:** Do the tasks in order, in one run, following `AGENTS.md`. Steps use checkbox (`- [ ]`) syntax; tick them in this file as you go. If superpowers skills are installed, use superpowers:executing-plans.

**Goal:** An iPhone app that finds the owner's videos where they already are, shows them like a streaming service, and plays them with VLC's engine.

**Architecture:** Three layers. `MatineeCore` holds all logic and builds on Linux. `MatineeUI` holds all screens as plain SwiftUI fed by values, so it can run in the cloud preview with demo data. `App` supplies the real files, Photos and VLCKit.

**Tech stack:** Swift 6, SwiftUI, Swift Testing, XCTest for UI tests, XcodeGen, VLCKit 4.0.0-b1, GitHub Actions `macos-26` with Xcode 26.6.

**Spec:** `docs/spec.md`. Section numbers below (§) point into it.

## Global constraints

- iOS 18.0 minimum, iPhone only (`TARGETED_DEVICE_FAMILY = 1`), Swift 6 language mode.
- VLCKit pinned to exactly `4.0.0-b1`. No other dependency.
- `MatineeCore` imports Foundation and Observation only (`FoundationNetworking` behind `#if canImport`). `MatineeUI` imports SwiftUI and MatineeCore only.
- Bundle identifier `com.joshuasol.matinee`. Display name `Matinee`.
- Only free-Apple-ID capabilities. No entitlements file.
- Colours, sizes, timings and wording come from §8 and §9 exactly.
- No real titles, posters, names or keys anywhere in the repository.

## Review focus

The inputs most likely to hurt someone using this, and the task that owns the test for each:

1. The picked folder was moved or its permission lapsed: titles stay, progress stays, reconnect works. (Task 10)
2. A film whose title is a number or contains a year. (Task 2)
3. A corrupt file: an error with a way out inside 10 seconds. (Task 9)
4. The app is killed mid-film: position at most 5 seconds old. (Tasks 4 and 9)
5. Two copies of one episode in different quality: one card, largest file plays, one progress record per item. (Task 3)

---

### Task 1: A walking skeleton that plays video in the simulator

This comes first because it carries the most risk. Nothing else starts until a real MKV plays through VLCKit on GitHub's Mac.

**Files:** create `project.yml`, `LICENSE` (MIT), `README.md` (short, finished in Task 13), `Packages/MatineeCore/Package.swift`, `Packages/MatineeUI/Package.swift`, `App/MatineeApp.swift`, `App/Engine/VLCEngine.swift` (minimal), `AppUITests/SmokeTests.swift`, `.github/workflows/ios.yml`, `scripts/pick-simulator.sh`.

- [x] **Step 1: Check the workspace.** Record in `docs/STATUS.md`: `swift --version`, `gh auth status`, whether `git push` to `feat/v1` works, and whether `gh run list` works. If Swift is missing, install the 6.2 toolchain for Linux from swift.org. If pushing is not possible, do Tasks 2 to 8 first, then report exactly what access is missing.

- [x] **Step 2: Create both packages.** Tools version 6.0. `MatineeCore`: library plus test target `MatineeCoreTests`, no platforms restriction that breaks Linux. `MatineeUI`: platforms `.iOS(.v18), .macOS(.v15)`, depends on `../MatineeCore`. Add one trivial passing test.
  Run `swift test --package-path Packages/MatineeCore`. Expected: 1 test passes.

- [x] **Step 3: Write `project.yml`.** Targets:
  - `Matinee`: iOS application, sources `App`, depends on both local packages and on package `VLCKit` (`url: https://github.com/videolan/vlckit`, `exactVersion: 4.0.0-b1`), product embedded.
  - `MatineeUITests`: UI testing bundle, sources `AppUITests`.
  - `Fixtures/` is a folder resource of `Matinee` in Debug only. Release must not contain it.
  - Generated Info.plist keys: `NSPhotoLibraryUsageDescription` = "Matinee shows the videos in your Photos library so you can watch them here. They stay in Photos.", `UIBackgroundModes` = `audio`, `UIFileSharingEnabled` = true, `LSSupportsOpeningDocumentsInPlace` = true, `ITSAppUsesNonExemptEncryption` = false, `UILaunchScreen` with the `ink` colour, `UIUserInterfaceStyle` = Dark, orientations portrait and both landscapes.

- [x] **Step 4: Minimal playback.** With launch argument `-smoke`, the app copies `Fixtures/` into its Documents folder, plays `Night.Harbor.S01E01…mkv` full screen through `VLCMediaPlayer`, and shows the current second in a `Text` with accessibility identifier `smoke.time`.

- [x] **Step 5: Smoke test.**

```swift
func testVideoPlays() {
    let app = XCUIApplication()
    app.launchArguments = ["-smoke"]
    app.launch()
    let time = app.staticTexts["smoke.time"]
    XCTAssertTrue(time.waitForExistence(timeout: 20))
    let moved = expectation(for: NSPredicate { _, _ in (Int(time.label) ?? 0) >= 3 }, evaluatedWith: nil)
    wait(for: [moved], timeout: 30)
    attachScreenshot("smoke-playing")
}
```

  `attachScreenshot(_:)` is a shared helper that adds an `XCTAttachment` with `lifetime = .keepAlways`.

- [x] **Step 6: The workflow.** Runs on every push and on manual dispatch, `concurrency` cancels older runs of the same branch, permissions `contents: read`. Jobs:

  **core**, `ubuntu-latest`, container `swift:6.2`: `swift test --package-path Packages/MatineeCore`.

  **app**, `macos-26`, 45-minute limit, in this order:
  1. Select `/Applications/Xcode_26.6.app`, or the newest 26.x present.
  2. `brew install xcodegen`, then `xcodegen generate`.
  3. Restore a cache of `SourcePackages` keyed on the VLCKit version string only, not on a hash of the project.
  4. `xcodebuild -resolvePackageDependencies -clonedSourcePackagesDirPath SourcePackages`. Print `df -h` after it.
  5. `xcodebuild test` on the simulator chosen by `scripts/pick-simulator.sh` (newest installed iOS, a Pro iPhone if there is one; prints a UDID), `-resultBundlePath build/Test.xcresult`, `CODE_SIGNING_ALLOWED=NO`, output through `xcbeautify`, with `set -o pipefail`.
  6. Always, even after failure: `xcrun xcresulttool export attachments --path build/Test.xcresult --output-path build/shots`, rename files to their attachment names using the exported manifest, upload as artifact `screenshots`.

  **ipa**, `macos-26`, after **app** passes, same cache: `xcodebuild build -configuration Release -sdk iphoneos -destination generic/platform=iOS CODE_SIGNING_ALLOWED=NO`, copy the `.app` into `Payload/`, zip to `Matinee-unsigned.ipa`. Fail the job if `Payload/Matinee.app/Frameworks/VLCKit.framework/VLCKit` is missing, if `Fixtures` is inside, or if the `.ipa` is over 150 MB. Upload as artifact `ipa`.

- [x] **Step 7: Push and get all three jobs green.** Download the screenshot and look at it. Expected: the colour test pattern with a running counter burnt into it, not a black rectangle.

  If the simulator shows black while time advances, that is a video output fault, not a pass. Check that the drawable view has a non-zero size before `play()`, and turn on VLC logging to read the reason. If the simulator truly cannot draw VLC video, keep the time assertion, record it in `docs/STATUS.md` under "Only a real iPhone can confirm", and continue.

- [x] **Step 8: Commit** `feat: play an MKV through VLCKit on CI`.

---

### Task 2: Read titles from file names

**Files:** `Packages/MatineeCore/Sources/MatineeCore/FilenameParser.swift`, `Tests/MatineeCoreTests/FilenameParserTests.swift`.

**Produces:**

```swift
public struct ParsedName: Equatable, Sendable, Codable {
    public enum Kind: String, Sendable, Codable { case movie, episode }
    public var kind: Kind
    public var title: String
    public var year: Int?
    public var season: Int?
    public var episodes: ClosedRange<Int>?
    public var episodeTitle: String?
}
public enum FilenameParser {
    public static func parse(relativePath: String) -> ParsedName
    public static func normalise(_ title: String) -> String   // for comparing titles
}
```

- [x] **Step 1: One parameterised Swift Testing test holding every row of the table in §5**, comparing the whole `ParsedName`. The rows are the contract; copy them exactly.
- [x] **Step 2: `normalise` tests:** "The Night-Harbor" equals "night harbor"; "Café Nord" equals "cafe nord"; "Unit 9" does not equal "Unit 8".
- [x] **Step 3: Safety test:** empty string, `.mkv`, `....mkv`, a 300-character name, emoji, Arabic and Japanese names all return a non-empty title without crashing.
- [x] **Step 4: Run, see failures, implement, run to green.** Season markers are tried in this order: `SxxExx`, `NxNN`, then folder `Season N` with a leading number or `Episode N`. Then year, then quality words.
- [x] **Step 5: Commit** `feat: read titles, seasons and episodes from file names`.

---

### Task 3: Build the library and match subtitles

**Files:** `Model.swift`, `LibraryBuilder.swift`, `SubtitleMatcher.swift`, `VideoFileFilter.swift` and their tests.

**Produces:**

```swift
public struct SourceID: Hashable, Codable, Sendable { public var raw: String }
public struct VideoID:  Hashable, Codable, Sendable { public var raw: String }  // "<source>/<relative path>" or "photos/<local id>"
public struct TitleID:  Hashable, Codable, Sendable { public var raw: String }  // "show:night harbor", "movie:long field:2024", "clip:<video id>"

public struct MediaFile: Codable, Sendable, Equatable {
    public enum Origin: String, Codable, Sendable { case folder, photos }
    public enum Availability: String, Codable, Sendable { case here, inCloud, sourceMissing }
    public var id: VideoID; public var source: SourceID; public var origin: Origin
    public var relativePath: String; public var size: Int64; public var added: Date
    public var duration: Double?; public var availability: Availability
    public var subtitlePaths: [String]
}
public struct Episode: Identifiable, Sendable, Equatable { id: VideoID, file, season, numbers: ClosedRange<Int>, title: String?, overview: String?, still: URL? }
public struct Season: Identifiable, Sendable, Equatable { number: Int, episodes: [Episode] }
public struct Title: Identifiable, Sendable, Equatable {
    public enum Content: Sendable, Equatable { case movie(MediaFile), show([Season]), clip(MediaFile) }
    id: TitleID, name, year: Int?, content, overview: String?, genres: [String], poster: URL?, backdrop: URL?, added: Date
}
public struct Library: Sendable, Equatable { public var titles: [Title]; func title(_:) -> Title?; func locate(_: VideoID) -> (Title, Episode?)? }

public enum LibraryBuilder { public static func build(files: [MediaFile], info: [TitleID: TitleInfo]) -> Library }
public enum SubtitleMatcher { public static func match(video: String, candidates: [String]) -> [String] }
public enum VideoFileFilter { public static func isVideo(name: String, size: Int64) -> Bool; public static func isSubtitle(name: String) -> Bool }
```

`TitleInfo` is defined here as an empty-able value (`overview, genres, poster, backdrop, seasons: [Int: [Int: EpisodeInfo]]`); Task 5 fills it.

- [x] **Step 1: Write tests, then implement.** Assertions:
  - Files `Night.Harbor.S01E02`, `night harbor 1x01`, `The Night Harbor S02E01` give one show, seasons 1 and 2, season 1 in the order 1, 2.
  - **Two copies of S01E01, 400 MB and 1.2 GB: one episode, whose file is the 1.2 GB one.**
  - Season 0 sorts last.
  - Two movies with the same title and years 1990 and 2024 stay two titles.
  - A Photos file named `Night.Harbor.S01E01.mov` becomes a clip, not an episode.
  - A show's `added` date is that of its newest episode.
  - 5,000 files build in under one second.
  - Subtitles: `A.en.srt`, `A-English.srt` and `Subs/A.srt` match `A.mkv`; `Night Harbor S1E6.srt` matches `Night.Harbor.S01E06.720p.mkv`; `S01E07` does not match `S01E06`; a subtitle in an unrelated folder does not match.
  - Filter: `.MKV` accepted; hidden files, 10 KB files and `movie.sample.mkv` at 40 MB rejected; `Sample Size.2020.mkv` at 900 MB accepted.
- [x] **Step 2: Commit** `feat: group files into films and shows`.

---

### Task 4: Progress, storage and the home feed

**Files:** `WatchProgress.swift`, `JSONStore.swift`, `HomeFeed.swift` and tests.

**Produces:**

```swift
public struct WatchRecord: Codable, Sendable, Equatable { video: VideoID, position: Double, duration: Double, updated: Date, finished: Bool }
public struct WatchHistory: Codable, Sendable, Equatable {
    public private(set) var records: [VideoID: WatchRecord]
    public mutating func note(_ id: VideoID, position: Double, duration: Double, at: Date, reachedEnd: Bool = false)
    public mutating func markWatched(_: VideoID, at: Date); public mutating func markUnwatched(_: VideoID)
    public func fraction(_: VideoID) -> Double          // 0...1
    public func startPosition(_: VideoID) -> Double     // §6 resume rule
}
public enum PlayAction: Equatable, Sendable { case play(VideoID), resume(VideoID), again(VideoID) }
public enum UpNext {
    public static func action(for: Title, history: WatchHistory) -> PlayAction?
    public static func next(after: VideoID, in: Title) -> Episode?
    public static func continueWatching(_: Library, history: WatchHistory, limit: Int = 20) -> [ContinueItem]
}
public struct ContinueItem: Identifiable, Sendable, Equatable { title: Title, episode: Episode?, video: VideoID, fraction: Double, secondsLeft: Double? }
public struct HomeFeed: Sendable, Equatable { hero: Title?, rows: [HomeRow]; static func make(library:history:filter:) -> HomeFeed }
public enum HomeRow: Sendable, Equatable, Identifiable { case continueWatching([ContinueItem]), recentlyAdded([Title]), shows([Title]), movies([Title]), genre(String, [Title]), clips([Title]) }
public enum HomeFilter: Sendable { case all, shows, movies }
public actor JSONStore { public init(directory: URL); public func load<T: Codable & Sendable>(_: String, default: T) -> T; public func save<T: Codable & Sendable>(_: String, _ value: T) throws }
```

- [x] **Step 1: Write tests, then implement.** Assertions:
  - A 3,600 s video at 29 s is not started; at 30 s it is. A 200 s video at 10 s is started.
  - At 95% it is finished, and `startPosition` is 0. At 100 s of 3,600 it is 97. It is never negative.
  - Duration 0 or not a number is ignored and does not wipe an earlier record.
  - Finishing S1E3 gives `.play(S1E4)`. Finishing the last episode of season 1 gives S2E1. Specials are never chosen as next after a normal episode. All finished gives `.again(S1E1)`.
  - A show appears once in Continue Watching however many episodes were started, and leaves when everything is finished.
  - **A record saved, then read by a new `JSONStore` on the same folder, is identical.** A corrupt file returns the default and leaves a `.corrupt` file behind.
  - Empty rows are absent. A genre with 3 titles is absent, with 4 it is present.
- [x] **Step 2: Commit** `feat: remember progress and build the home feed`.

---

### Task 5: TMDB

**Files:** `TMDBClient.swift`, `TitleInfoStore.swift`, tests, JSON fixtures with invented titles in the test target.

**Produces:**

```swift
public protocol HTTPFetching: Sendable { func data(for: URLRequest) async throws -> (Data, HTTPURLResponse) }
public enum TMDBError: Error, Equatable { case badKey, offline, unexpected(Int) }
public struct TMDBClient: Sendable {
    public init(key: String, http: any HTTPFetching)
    public func check() async throws
    public func movie(title: String, year: Int?) async throws -> TitleInfo?
    public func show(title: String, year: Int?, seasons: Set<Int>) async throws -> TitleInfo?
}
public actor TitleInfoStore { init(store: JSONStore, now: @Sendable () -> Date); func info(for: [Title], using: TMDBClient?) -> AsyncStream<(TitleID, TitleInfo)> }
```

- [x] **Step 1: Write tests against a fake `HTTPFetching`, then implement.** Assertions: key starting `eyJ` goes in the header and never in the URL; another key goes in `api_key`; the match rules of §7, including refusing a near title and a year two apart; no request contains a file extension or a quality word; never more than 4 requests in flight for 30 titles; 429 with `Retry-After: 1` is tried once more; 401 gives `badKey` and no further requests; a hit 29 days old is reused, 31 days old is fetched again; a miss 4 days old is tried again; clips are never looked up.
- [x] **Step 2: Commit** `feat: fetch posters and descriptions from TMDB`.

---

### Task 6: Design system, Home, and the live preview

**Files:** in `Packages/MatineeUI/Sources/MatineeUI/`: `Brand.swift`, `Tokens.swift`, `Motion.swift`, `Artwork/ArtworkView.swift`, `Components/` (`PosterCard`, `WideCard`, `TitleRow`, `ProgressBar`, `MainButton`, `Chip`, `NoticeBar`), `Home/HomeView.swift`, `Home/HeroView.swift`, `Welcome/WelcomeView.swift`, `RootView.swift`, `Demo/DemoLibrary.swift`, `Demo/DemoRoot.swift`.

**Produces:**

```swift
@MainActor @Observable public final class LibraryModel {      // the only state screens read
    public var library: Library; public var history: WatchHistory; public var settings: AppSettings
    public var sources: [SourceSummary]; public var isScanning: Bool; public var notice: Notice?
}
public struct LibraryActions {                                 // the only way screens cause change
    addFolder, usePhotos, choosePhotos, rescan, removeSource(SourceID), reconnect(SourceID),
    play(VideoID, fromStart: Bool), markWatched(VideoID), markUnwatched(VideoID),
    checkTMDBKey(String) async -> KeyCheck, saveSettings(AppSettings), clearImages
}
public protocol ArtworkProviding: Sendable { func image(for: ArtworkRequest) async -> Image? }
public enum ArtworkRequest: Hashable, Sendable { case poster(TitleID), backdrop(TitleID), still(VideoID) }
public struct RootView: View { public init(model: LibraryModel, actions: LibraryActions, artwork: any ArtworkProviding, player: PlayerHost) }
public struct DemoRoot: View { public init() }                 // runs with no app around it
```

`AppSettings`, `SourceSummary`, `Notice` and `KeyCheck` are Codable or plain values in `MatineeCore/Settings.swift`, with fields for exactly what §8 Settings and §9 list.

- [x] **Step 1: Demo data.** 3 invented shows with 2 seasons each, 8 invented films, 3 clips, 4 items part watched. Demo artwork is drawn in SwiftUI: a different composition of shapes, light and colour per title, good enough to judge the design. No photos and no downloads.
- [x] **Step 2: Build tokens, components, Welcome and Home** to §8, motion included.
- [x] **Step 3: Native iPhone review of `DemoRoot` (substitution).** The requested live preview was unavailable. Reviewed small and large layouts, rows and interactions in the simulator. See [Preview limits found](STATUS.md#preview-limits-found).
- [x] **Step 4: Judge it as a designer would, and fix it.** Check: does the hero sell the title; is text readable over the brightest demo artwork; are rows aligned to the 16-point margin; does the next card peek in at the right edge; is amber used only where §8 allows; does anything flash or jump on load. Do at least two rounds.
- [x] **Step 5: Add UI tests** `testHome`, `testWelcome` with launch arguments `-demo` and `-demo-empty`, with screenshots, and also Home at accessibility text size 3. Push, download, look, fix.
- [x] **Step 6: Commit** `feat: home screen and design system`.

---

### Task 7: Details and Search

**Files:** `Details/DetailsView.swift`, `Details/EpisodeRow.swift`, `Details/SeasonMenu.swift`, `Search/SearchView.swift`; `MatineeCore/LibrarySearch.swift` with tests.

**Produces:** `public enum LibrarySearch { public static func find(_ query: String, in: Library) -> [Title] }`

- [x] **Step 1: Search tests, then implement.** "cafe" finds "Café Nord". A word from an episode title finds its show. Titles starting with the query come before titles containing it. An empty query returns everything A to Z, ignoring "The".
- [x] **Step 2: Build both screens** to §8. The main button label comes from `UpNext.action`. The zoom from poster to header must reverse cleanly when the page is swiped away halfway and then released.
- [x] **Step 3: UI tests with screenshots:** `testShowDetails`, `testMovieDetails`, `testSearchNoResult`; mark an episode watched and assert the tick and the changed main button.
- [x] **Step 4: Review in the native simulator, fix, commit** `feat: details and search`. Live preview unavailable as recorded in [Status](STATUS.md#preview-limits-found).

---

### Task 8: The player screen, on a fake engine

**Files:** `MatineeCore/PlaybackEngine.swift`, `MatineeCore/PlayerModel.swift` with tests; `MatineeUI/Player/` (`PlayerView`, `Scrubber`, `SeekGesture`, `TracksSheet`, `SpeedSheet`, `NextEpisodeCard`), `Demo/DemoEngine.swift`; `MatineeCore/NextEpisodeRule.swift` with tests.

**Produces:**

```swift
public struct PlaybackTrack: Identifiable, Sendable, Equatable { id: String, name: String, language: String? }
public enum PlaybackState: Sendable, Equatable { case idle, opening, buffering, playing, paused, ended, failed(PlaybackFailure) }
public enum PlaybackFailure: Sendable, Equatable { case missing, unreadable, notDownloaded }
public struct PlaybackSnapshot: Sendable, Equatable {
    state, position: Double, duration: Double, rate: Float,
    audio: [PlaybackTrack], selectedAudio: String?, subtitles: [PlaybackTrack], selectedSubtitle: String?, canPictureInPicture: Bool
}
@MainActor public protocol PlaybackEngine: AnyObject {
    var snapshot: PlaybackSnapshot { get }
    var onChange: (@MainActor (PlaybackSnapshot) -> Void)? { get set }
    func load(startAt: Double, autoplay: Bool)
    func play(); func pause(); func seek(to: Double); func setRate(_: Float)
    func selectAudio(_: String); func selectSubtitle(_: String?); func addSubtitle(_: URL)
    func setFill(_: Bool); func setVolume(_: Double); func setSubtitleScale(_: Float)
    func startPictureInPicture(); func close()
}
public struct PlayerHost {                       // what the app gives the player screen
    makeEngine: @MainActor (VideoID) async throws -> any PlaybackEngine
    makeSurface: @MainActor (any PlaybackEngine) -> AnyView
    brightness: Binding<Double>; pickSubtitle: () async -> URL?; setLandscape: (Bool) -> Void; haptic: (Haptic) -> Void
}
public enum NextEpisodeRule { public static func shouldOffer(position: Double, duration: Double, ended: Bool) -> Bool }
```

- [x] **Step 1: Rule tests.** 3,600 s: no at 3,579, yes at 3,581. 300 s: no at 299, yes when ended. Duration 0: no unless ended.
- [x] **Step 2: Build the player** to §8, driven only by `PlayerModel`, which owns the hide timer, the 5-second save, the stacked double-tap seek and the 8-second countdown. `PlayerModel` lives in Core so its tests run on Linux; its timers take an injected clock. Test that dragging the scrubber sends one seek on release, not one for every movement, and that the shown time follows the finger, not the engine, while dragging.
- [x] **Step 3: UI tests with `-demo`, in landscape, with screenshots:** controls visible, controls hidden after 3 seconds, tracks sheet, next episode card, failure message with Close working.
- [x] **Step 4: Review in the native simulator, fix, commit** `feat: player controls`. Live preview unavailable as recorded in [Status](STATUS.md#preview-limits-found).

---

### Task 9: The real engines

**Files:** `App/Engine/VLCEngine.swift`, `VLCSurface.swift`, `SystemEngine.swift`, `SystemSurface.swift`, `AudioSession.swift`; `AppUITests/PlaybackTests.swift`.

**Consumes:** `PlaybackEngine`, `PlayerHost`, §10, §11.

- [x] **Step 1: `VLCEngine`.** One `VLCMediaPlayer` per engine. `timeChangeUpdateInterval = 0.25` before `play()`. Start position is applied once, after the first `playing` state. Attached subtitles are added after playing starts. `ended` is reported only when the player stops, we did not ask it to, and the last position is within 2 seconds or 2% of the length. Anything else that stops, or `error`, or no `playing` state within 10 seconds, is `failed(.unreadable)`. `close()` stops the player and lets go of the drawable, off the main thread if stopping blocks.
- [x] **Step 2: `SystemEngine`** on AVPlayer, with audible and legible media selection groups as tracks.
- [x] **Step 3: `AudioSession`:** §10, including interruptions, unplugged headphones, and lock-screen controls through `MPRemoteCommandCenter` and `MPNowPlayingInfoCenter`. Remove the command targets on close.
- [x] **Step 4: UI tests on real fixtures**, launch argument `-fixtures` (copies `Fixtures/` into Documents and adds it as a source):
  - S01E01: plays; the tracks sheet lists two audio tracks and one subtitle track; choosing Japanese moves the tick; choosing the subtitle and seeking to 12 s gives a screenshot reading "Fixture subtitle two".
  - Seek to 25 s: the next episode card for S01E02 appears at the end, and S01E02 then plays.
  - `The.Long.Field`: the outside `.srt` is listed.
  - **`Broken.Reel.2020.mkv`: the message from §9 appears within 12 s, and Close returns to Details.**
  - **Play to about 12 s, wait 6 s, terminate the app, launch again: Continue Watching shows the episode and it resumes within 9 s of where it was.**
- [x] **Step 5: Look at the screenshots, fix, commit** `feat: play with VLCKit and AVPlayer`.

---

### Task 10: Finding the owner's videos

**Files:** `App/AppModel.swift`, `App/Sources/FolderSource.swift`, `PhotosSource.swift`, `BookmarkStore.swift`, `FolderPicker.swift`, `CloudDownload.swift`; `MatineeCore/ScanDiff.swift` with tests.

**Produces:**

```swift
public enum ScanDiff { public static func merge(old: [MediaFile], new: [MediaFile], unavailable: Set<SourceID>) -> [MediaFile] }
@MainActor protocol VideoSource { var id: SourceID { get }; func scan() async throws -> [MediaFile] }
```

- [x] **Step 1: `ScanDiff` tests.** A removed file disappears. **Files of an unavailable source stay, marked `sourceMissing`.** `added` dates and durations of known files survive a rescan.
- [x] **Step 2: `FolderSource`.** §3 rules. Walks the folder off the main thread with a `FileManager` enumerator, skips packages, reports in batches of 50 so Home fills as it scans, recognises iCloud placeholders through `ubiquitousItemDownloadingStatus`. A stale bookmark is renewed when it still resolves. Picking a folder already covered by another source shows "That folder is already here." instead of listing everything twice.
- [x] **Step 3: `PhotosSource`.** Read access, limited access handled, updates through `PHPhotoLibraryChangeObserver`, network access allowed for iCloud videos.
- [x] **Step 4: `AppModel`** wires sources, store, TMDB and engines into `LibraryModel`, `LibraryActions` and `PlayerHost`. The cached library shows at once on launch; rescanning happens behind it, and again on returning to the foreground after more than 60 seconds.
- [x] **Step 5: Reconnect test.** Launch argument `-fixtures-missing` makes the fixture folder fail to resolve after a first good scan. Assert the titles remain, the notice from §9 shows, and progress is unchanged after reconnecting.
- [x] **Step 6: Commit** `feat: watch from folders and Photos without copying`.

---

### Task 11: Pictures and lengths from the videos

**Files:** `App/Artwork/ArtworkPipeline.swift`, `VLCThumbnailer.swift`, `VLCProbe.swift`, `ImageCache.swift`.

- [x] **Step 1: Pipeline.** Order: memory, disk, TMDB image, video frame, nothing (`ArtworkView` then draws its gradient). At most two frame grabs at once, visible cards first, cancelled when a card scrolls away, 15-second limit each, paused while a video plays. Disk cache at most 500 MB, oldest used out first. Images are decoded at display size, off the main thread. A frame that is nearly all black is retried once at 50%.
- [x] **Step 2: `VLCProbe`** reads lengths in the background, one at a time, and stores them on the file.
- [x] **Step 3: UI test** `-fixtures` without a key: Home shows frames from the clips. Screenshot, look, fix.
- [x] **Step 4: Commit** `feat: artwork from TMDB and video frames`.

---

### Task 12: Settings, About and the icon

**Files:** `MatineeUI/Settings/SettingsView.swift`, `AboutView.swift`, `App/Keychain.swift`, `App/Assets.xcassets`, `scripts/make-icon.swift`.

- [x] **Step 1: Settings and About** to §8, §7 and §12. The key field hides its value once saved and offers Replace and Remove. The key never appears in a log or an error.
- [x] **Step 2: Icon.** `scripts/make-icon.swift` draws it with CoreGraphics, run on the macOS runner by a manual workflow job, and the 1024 px PNG is committed. Look at it at 60 px too.
- [x] **Step 3: UI tests with screenshots:** Settings, About, removing a source asks first and keeps the files on disk.
- [x] **Step 4: Commit** `feat: settings, credits and icon`.

---

### Task 13: Picture in Picture, access, and the final pass

- [x] **Step 1: Picture in Picture** for both engines, following the sample in `docs/reference/vlckit/`. The button hides when it is not available. The simulator may not support it; if so, list it under "Only a real iPhone can confirm".
- [x] **Step 2: Access pass.** Run `app.performAccessibilityAudit()` in the UI tests for Home, Details, Search, Settings and Player, and fix what it finds. Test Reduce Motion through a launch argument.
- [x] **Step 3: Every row of the §9 table** has either a test or a line in `docs/STATUS.md` saying why it needs a real iPhone.
- [x] **Step 4: Fresh review.** Reread `docs/spec.md` from the top against the running screenshots, section by section. List every gap, then close them. Then review the whole diff for races around the player closing, unbalanced security-scope calls, main-thread file work and swallowed errors.
- [x] **Step 5: README.** What it is, three simulator screenshots with demo data, how to build with Xcode, how to install the `.ipa` with a free Apple ID and that it expires after 7 days, the TMDB key, credits and licences.
- [x] **Step 6: Final run.** All three jobs green on the last commit. Download the `.ipa` and confirm its size and contents. Finish `docs/STATUS.md`, including a 10-minute check list for the owner's iPhone: 10-bit HEVC playback and heat, Picture in Picture, lock-screen controls, phone call during a film, a folder under "On My iPhone", an iCloud file, a large real library.
- [x] **Step 7: Open the pull request** to `main`: what it does, how it was checked with the run link, where to look closely (`VLCEngine`, `FolderSource`, `FilenameParser`), and what is still unconfirmed.
