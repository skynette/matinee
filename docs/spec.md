# Matinee: product and design spec

Date: 2026-12-31. "Matinee" is a working name. Keep it in one place (`project.yml` and `Brand.swift`) so it can change.

## 1. Why this exists

VLC on iPhone plays nearly everything, but it wants your videos moved into its own folder, and its library is a file list. The owner wants to open an app, see all their films and shows laid out like a streaming service, tap one, and watch it from where it already sits.

The app is for personal use and open source. It is installed with a free Apple ID for now, so nothing may depend on paid Apple capabilities: no iCloud sync, no push, no App Groups, no associated domains.

## 2. What version one does

1. Finds videos in folders the owner picks, and in the Photos library, without copying them.
2. Works out titles, seasons and episodes from file names.
3. Shows posters, backdrops and descriptions from TMDB when a key is set. Shows a frame from the video when there is no key or no match.
4. Plays with VLCKit: MKV, HEVC, 10-bit, embedded and external subtitles, several audio tracks.
5. Remembers where you stopped, and offers the next episode.

### Not in version one

Mac app, iPad-specific layouts, Chromecast, network shares, streaming links, downloads, accounts, profiles, "skip intro", correcting a wrong match by hand, watch history sync. Do not build these or leave stubs for them.

## 3. What iOS allows

- No app can scan the whole phone. Access comes from the folder picker or the Photos permission.
- A picked folder is remembered with a bookmark. Its contents, including subfolders, stay readable across launches without asking again.
- Videos stored inside another app are visible only if that app shows its folder in Files.
- On iOS, make bookmarks with `url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)`. The `.withSecurityScope` option is macOS only.
- Call `startAccessingSecurityScopedResource()` on the **picked folder**, not on files inside it, and hold it for as long as something inside is being scanned, thumbnailed or played. Balance every start with a stop.

## 4. Structure

```
AGENTS.md
project.yml                     XcodeGen definition
Packages/MatineeCore/           all logic, no Apple UI frameworks, builds on Linux
Packages/MatineeUI/             SwiftUI only, all screens, demo data
App/                            iOS app: VLCKit, Photos, files, Keychain
AppUITests/                     simulator tests that take screenshots
Fixtures/                       small generated clips, safe to publish
.github/workflows/ios.yml
docs/
```

Data flow:

```
FolderSource ─┐
              ├─► [MediaFile] ─► LibraryBuilder ─► Library ─► HomeFeed ─► screens
PhotosSource ─┘                       ▲               ▲
                                 TitleInfo       WatchRecord
                                 (TMDB)          (JSONStore)
```

`AppModel` in `App/` owns the sources, the store and the engines, and hands plain values to `MatineeUI`. Screens never touch the file system.

### Two playback engines

| Video comes from | Engine | Reason |
|---|---|---|
| A folder | `VLCEngine` | Plays every format |
| Photos | `SystemEngine` (AVPlayer) | Photos does not promise a readable file path, and some videos exist only in iCloud. AVPlayer handles both, and Photos only holds formats it can play. |

Both sit behind the `PlaybackEngine` protocol, so the player screen does not know which is running. `DemoEngine` in `MatineeUI` is a fake with a ticking clock, for the preview and for UI work.

### Storage

JSON files in Application Support, written atomically through one actor (`JSONStore`). This keeps the logic testable on Linux. Files: `sources.json`, `library-cache.json`, `progress.json`, `titles.json`, `settings.json`. A file that fails to decode is renamed with a `.corrupt` suffix and replaced with an empty value; the app never fails to launch because of it. Images go in Caches. The TMDB key goes in the Keychain.

## 5. Library rules

### Video files

Extensions, matched without case: `mkv mp4 m4v mov avi webm ts m2ts wmv flv mpg mpeg 3gp ogv`.
Ignore hidden files, files under 50 KB, and names containing the separate word `sample` when the file is under 100 MB.

### Reading names

| Input (path relative to the picked folder) | Result |
|---|---|
| `Night.Harbor.S01E22.720p.BluRay.x265.10Bit-GRP.mkv` | show "Night Harbor", S1 E22, no episode title |
| `Night.Harbor.S01E02.The.Lamp.Pt.2.720p.WEB.x265-GRP.mkv` | show "Night Harbor", S1 E2, "The Lamp Pt 2" |
| `Unit.9.Deep.Files.S03E05.Simple.720p.WEB-DL.x264-GRP.mkv` | show "Unit 9 Deep Files", S3 E5, "Simple" |
| `Harbor_ Legacy of Tides-S2E6-480P.mp4` | show "Harbor: Legacy of Tides", S2 E6 |
| `Night Harbor 1x03.avi` | show "Night Harbor", S1 E3 |
| `Night.Harbor.S01E01E02.mkv` and `Night.Harbor.S01E01-E02.mkv` | show "Night Harbor", S1 E1 to E2, one item |
| `Night Harbor/Season 2/04 - Slack Water.mkv` | show "Night Harbor", S2 E4, "Slack Water" |
| `Night Harbor/Season 2/Episode 5.mkv` | show "Night Harbor", S2 E5 |
| `The.Long.Field.2024.1080p.WEB-DL.x264.mp4` | movie "The Long Field", 2024 |
| `The Long Field (2024) [1080p].mkv` | movie "The Long Field", 2024 |
| `1931.2019.1080p.mkv` | movie "1931", 2019 |
| `2031.mkv` | movie "2031", no year |
| `Harbor_ Age of Tides-720P.mkv` | movie "Harbor: Age of Tides", no year |
| `holiday clip.mov` in a folder | movie "holiday clip", no year |

Rules behind the table:

- An underscore followed by a space was a colon. Other underscores and dots are spaces.
- Cut the title at the first season marker, year or quality word, whichever comes first, but a year or number at the very start belongs to the title.
- When two years appear, the last one before the quality words is the release year.
- Quality words include: `480p 576p 720p 1080p 2160p 4k uhd hdr hdr10 dv bluray brrip bdrip web web-dl webrip hdtv dvdrip x264 x265 h264 h265 hevc avc av1 10bit aac ac3 eac3 ddp dts truehd atmos proper repack remux extended`.
- Keep the capitals the file has. Only names that are all lower case or all upper case and at least two words long, inside a file with dots or underscores, are title-cased.
- An unreadable name becomes a movie with the cleaned file name. A file is never dropped.

### Grouping

- Shows group by title, ignoring case, punctuation and a leading "The". Two shows with the same name and different years stay apart.
- Several copies of the same episode or movie become one item. The largest file plays.
- Season 0 is labelled "Specials" and sorts last.
- Photos videos are never treated as movies or looked up on TMDB. They appear in one row, "Your videos", newest first, titled by date.

### Subtitles beside the video

Extensions: `srt ass ssa vtt sub`. Attach a subtitle when, in the same folder or in a child folder named `Subs` or `Subtitles`:

1. its name equals the video's name, with or without a language ending (`.en`, `.eng`, `-English`, `-en`); or
2. for episodes, it parses to the same show, season and episode; or
3. for movies, it parses to the same title, and years do not conflict.

## 6. Watching rules

- Started: position is at least the smaller of 30 seconds and 5% of the length.
- Finished: position is at 95% or more of the length, or playback reached the end.
- Save the position every 5 seconds while playing, and at once on pause, seek, leaving the player, or the app going to the background.
- Resume 3 seconds before the saved position. A finished video starts from the beginning.
- Continue Watching holds one card per show or movie, latest first, at most 20. For a show it holds the started episode, or else the first unfinished episode after the last finished one. A show with nothing left disappears from it.
- The main button on a show reads "Play S1 E1", "Resume S1 E4" or "Play S1 E5" by the same rule. When everything is watched it reads "Watch again" and plays S1 E1.
- Progress is keyed by source and relative path, and survives the folder being temporarily unavailable.

## 7. TMDB

- Optional. The app is complete without it.
- The owner pastes a key in Settings. A value starting with `eyJ` is a read access token, sent as `Authorization: Bearer`. Anything else is sent as `api_key`.
- Endpoints under `https://api.themoviedb.org/3`: `/search/movie` (`query`, `year`), `/search/tv` (`query`, `first_air_date_year`), `/movie/{id}`, `/tv/{id}`, `/tv/{id}/season/{n}`, `/configuration` to test the key.
- Images: `https://image.tmdb.org/t/p/` with `w500` for posters, `w1280` for backdrops, `w300` for episode stills.
- Only the cleaned title and year are sent. Never the file name or path.
- Accept a match only when the normalised titles are equal and, if the file has a year, the years are within one of each other. When several results qualify, take the most popular. Otherwise there is no match. A video frame is better than the wrong poster.
- At most four requests at once. On 429, wait for `Retry-After` and try once more. On 401, stop asking and show "TMDB didn't accept this key" in Settings.
- Cache results for 30 days and misses for 3 days.
- About screen text, required by TMDB: "This product uses the TMDB API but is not endorsed or certified by TMDB."

## 8. Look

Dark only. Quiet, cinematic, artwork first. The layout habits come from streaming apps (big hero, horizontal rows, tall posters); the identity is our own.

| Token | Value | Use |
|---|---|---|
| `ink` | `#0B0B0E` | page background |
| `surface` | `#17171C` | cards, sheets |
| `raised` | `#24242B` | pressed cards, chips |
| `text` | `#F5F3EE` | main text |
| `textSoft` | `#A9A7A1` | second line; 4.5:1 or better on `ink` and `surface` |
| `amber` | `#FFB224` | progress, focus, the logo; never large areas |
| `onAmber` | `#1A1204` | text on amber |
| `danger` | `#FF6B5E` | errors |

- Type: system font. Hero title 34 heavy, row titles 20 bold, card titles 15 semibold, body 15 regular, small 13. All sizes follow Dynamic Type.
- Spacing: 4, 8, 12, 16, 24, 32. Page margin 16. Card gap 10. Row gap 28.
- Corners: posters 8, wide cards 10, sheets 24, buttons 10.
- The main Play button is `text` colour with `ink` label, full width on the detail page.
- Icon: a warm amber beam widening from the left across a dark square, cut by a play triangle. Drawn in code as vector shapes and exported at 1024 px. No letters.

### Artwork when there is no poster

Use a frame from 30% into the video, cropped to fill, with a dark gradient and the title set over it in heavy type. While that loads, or if it fails, show a gradient from two colours picked by hashing the title, with the title over it. No grey boxes and no broken-image icons.

### Screens

**Welcome** (first launch, no sources). One sentence: "Watch the videos you already have, right where they are." Two buttons: "Choose a folder" and "Use my Photos videos". A small line under them: "Nothing is copied or uploaded."

**Home.** Transparent top bar with the logo on the left and chips "Shows" and "Movies", turning solid as you scroll. A hero about 62% of the screen height: artwork, title, up to three facts (year, seasons or length, genre), Play and Details buttons. The hero is the latest Continue Watching item, or else the newest title. Rows, each hidden when empty: Continue Watching (wide 16:9 cards with an amber progress bar and "S1 E4 · 18 min left"), Recently added, Shows, Movies, genre rows with at least four titles, Your videos. Pull down to rescan.

**Details.** Artwork header that stretches when pulled, title, facts, main button, description (three lines, tap for more). Shows get a season menu and an episode list: still, number and title, length, progress bar, a tick when finished, two lines of description. Long-press an episode or movie: "Mark as watched", "Mark as unwatched", "Play from the beginning".

**Search.** A field and a poster grid. Matches titles and episode titles, ignoring case and accents. Empty query shows everything A to Z. No result: "Nothing called '…' in your library."

**Settings.** Sources (add, rescan, remove; each with its video count and state), Playback (auto-play next, default subtitle language, default audio language, subtitle size), TMDB key with a Check button, Clear image cache, About. Removing a source asks first and says "Your videos stay where they are."

**Player.** Landscape by default; a portrait video stays portrait. Black. Tap shows or hides the controls; they fade after 3 seconds while playing, never while paused or while a sheet is open.
- Top: close, title with episode, Picture in Picture.
- Middle: back 10, play or pause, forward 10.
- Bottom: scrubber with elapsed and remaining time and a time bubble while dragging, then Speed, Audio & subtitles, Next episode.
- Double-tap the left or right third: 10 seconds back or forward, stacking on repeated taps ("−30").
- Drag up or down on the left half: brightness, restored on leaving. On the right half: player volume.
- Pinch: fit or fill.
- Speeds: 0.5, 0.75, 1, 1.25, 1.5, 2.
- Audio & subtitles sheet: two columns, a tick on the current one, "Off" first under subtitles, "Add a subtitle file…" last.
- Next episode card: appears with 20 seconds left when the video is longer than 10 minutes, otherwise at the end. Counts down 8 seconds, then plays. "Watch credits" cancels it. Off when auto-play is off, but the card still shows without a countdown at the end.
- Buffering shows a thin ring after 400 ms, not sooner, so quick starts do not flash.

### Motion

Motion is part of the finished product.

- Poster to Details: the artwork grows into the header (matched geometry or the iOS 18 zoom transition). Spring, response 0.42, damping 0.86. It reverses along the same path.
- Press: cards scale to 0.96 in 120 ms and return on a spring.
- Home appears once: hero fades up over 350 ms, rows follow 60 ms apart, 12 points of travel. Never again on returning to the tab.
- Hero artwork drifts at 0.85 of scroll speed.
- Player controls: 200 ms fade with 8 points of travel, top and bottom from their own edges.
- Double-tap seek: a soft ripple from the touch point and a counting number.
- Progress bars grow from their old value to the new one after you leave the player.
- Artwork cross-fades in over 250 ms. No shimmer.
- Haptics: light on double-tap seek and on snapping to fit or fill.
- With Reduce Motion on, all movement becomes a 200 ms fade.

### Access

Every control has a VoiceOver label and a 44-point target. The scrubber is adjustable in 10-second steps. With VoiceOver running the player controls do not hide. Layout holds up to the third accessibility text size.

## 9. When things go wrong

| Situation | What the person sees |
|---|---|
| A folder can't be reached any more | Its titles stay, dimmed. Settings and a line on Home: "Can't open 'Movies'. Reconnect", which opens the picker. Progress is kept. |
| A file is in iCloud and not downloaded | A cloud badge. Tapping Play starts the download, shows progress, then plays. Cancel works. |
| A file was deleted after the scan | "This video isn't there any more." with Rescan and Close |
| A broken or unreadable file | Within 10 seconds: "Matinee can't play this file." with Close, and Next episode if there is one |
| Photos access refused | "Photos access is off." with a button to iOS Settings |
| Photos access limited | Shows the allowed videos and "Choose more videos" |
| No network | Library works as normal. No message. |
| No videos in the picked folder | "No videos in 'Downloads'." with Choose another folder |
| Call, alarm or headphones unplugged | Pauses. After a call it does not resume by itself. |
| App killed while playing | Position is at most 5 seconds old at next launch |

## 10. Playback details

- Audio session: `.playback`, mode `.moviePlayback`, activated when playback starts and released on leaving.
- Going to the background pauses, unless Picture in Picture is on.
- Lock screen and headphone controls: play, pause, 10 seconds either way, title and artwork.
- The screen stays awake while playing, not while paused.
- On start, choose audio in the default audio language if there is such a track. Choose subtitles in the default subtitle language; with none set, leave subtitles off. Remember a change of either for the rest of that show.

## 11. VLCKit facts

- Package: `https://github.com/videolan/vlckit`, exact version `4.0.0-b1`, product `VLCKit`. CocoaPods distribution has ended. Minimum iOS 15. It contains slices for iPhone and for the Apple silicon and Intel simulators.
- The download is 874 MB and unpacks to about 2.8 GB, mostly debug symbols for all platforms. Cache it in CI. The iPhone framework itself is about 43 MB.
- It is a beta. Keep every VLCKit call inside `VLCEngine`, `VLCThumbnailer` and `VLCProbe`, so changing version touches three files.
- Callbacks can arrive off the main thread. Hop to the main actor before touching state.
- The version 3 names do not exist here. Differences that matter:

| Need | Version 4 |
|---|---|
| State | `func mediaPlayerStateChanged(_ newState: VLCMediaPlayerState)`: `nothingSpecial, opening, playing, paused, stopped, stopping, error`. There is no `ended`. Reaching the end is `stopping` then `stopped` without us calling `stop()`, with the last time close to the length. |
| Buffering | `mediaPlayerBufferingChanged(_ progress: Float)` |
| Length | `mediaPlayerLengthChanged(_:)`, or `media.length` |
| Time | `player.time` is a `VLCTime` in milliseconds and can be set. `timeChangeUpdateInterval` defaults to 1.0 s and is read at `play()`; set 0.25 first. |
| Seek | set `time`, or `jump(withOffset:completion:)` in milliseconds |
| Tracks | `audioTracks`, `textTracks` as `[VLCMediaPlayer.Track]`, each with `trackId`, `trackName`, `language`, `isSelected`, `isSelectedExclusively`; `deselectAllTextTracks()` |
| Outside subtitles | `addPlaybackSlave(_:type:enforce:)` |
| Fit or fill | `videoFitMode`: `.smaller` fits, `.larger` fills |
| Subtitle size | `currentSubTitleFontScale` |
| Reading a file without playing | `VLCMediaParser.shared()` or `VLCMediaParser(library:timeout:)`, `queue(_:options:)` |
| Picture in Picture | the drawable object adopts `VLCDrawable`, `VLCPictureInPictureDrawable` and hands over a `VLCPictureInPictureMediaControlling`. Copy the approach in `docs/reference/vlckit/PictureInPictureSample.m`. |

Swift spellings above are how the Objective-C names should import. If the compiler disagrees, the compiler wins.

## 12. Licences

The app's code is MIT. VLCKit is LGPL 2.1 or later, linked as a separate dynamic framework and never modified. The About screen says the app uses VLCKit by VideoLAN, shows the LGPL text, and links to `https://github.com/videolan/vlckit` at the version used. The README says the same.
