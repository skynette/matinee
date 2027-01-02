# Matinee

Watch videos in place on an iPhone running iOS 18 or later. Choose a folder in Files or grant access to videos in Photos. Matinee organises films and episodes, remembers where you stopped and offers the next episode. Removing a source leaves the originals alone.

<p>
  <img src="docs/screenshots/home.png" width="225" alt="Home with Night Harbor and Continue Watching">
  <img src="docs/screenshots/show-details.png" width="225" alt="Night Harbor episode list with progress">
</p>
<img src="docs/screenshots/player-controls.png" width="460" alt="Landscape player controls with the scrubber and track selector">

These screenshots use the built-in demo library in the iPhone simulator.

## Install on iPhone

You can build from source or use an unsigned build from [iOS on GitHub Actions](https://github.com/skynette/matinee/actions/workflows/ios.yml).

1. Open a successful run, download the **ipa** artifact and unzip it once to get `Matinee-unsigned.ipa`. The file needs signing before iOS will open it.
2. On a Mac or Windows PC, install [AltServer and AltStore Classic](https://faq.altstore.io/altstore-classic/how-to-install-altstore-classic) using a free Apple ID. Connect and trust your iPhone. Follow the signing and Developer Mode prompts.
3. Transfer the IPA to Files on your phone. With AltServer running on the same network or connected by USB, open **My Apps** in AltStore, tap **+** and select the file.
4. Free provisioning expires after **7 days**. Refresh in AltStore with AltServer reachable before it expires. Keep the same signing account and app identifier to retain your library and progress.

## Build and test

On macOS, use Xcode 26 with an iOS Simulator runtime and XcodeGen. CI prefers Xcode 26.6. Allow several GB for the first VLCKit download and build.

```sh
brew install xcodegen
xcodegen generate
open Matinee.xcodeproj
```

Select the Matinee scheme and an iPhone simulator. Use **Run** to try the app or **Test** to run the UI suite. To install directly from Xcode, select your iPhone, enable automatic signing and choose your Personal Team. If the bundle ID is taken, give the app a unique ID locally. Regenerate after changing project.yml or adding files. The generated project is ignored by Git.

Debug launch arguments in **Edit Scheme → Run → Arguments** include `-demo` for the interactive demo, `-demo-empty` for Welcome, `-fixtures` for generated local videos, and `-smoke` for immediate MKV playback. The Release app excludes the test clips.

The library, parser, watch history and player logic also run on Linux with Swift 6.2.

```sh
swift test --package-path Packages/MatineeCore
```

See [verification and device checks](docs/STATUS.md) and the [product spec](docs/spec.md).

## Artwork and privacy

The library and watch history stay on the device. Folder videos play through VLCKit. Photos supplies AVPlayer items, including iCloud videos. Without a key Matinee uses video frames and local gradients.

To add posters and summaries, paste your own [TMDB API key or read access token](https://developer.themoviedb.org/docs/getting-started) in **Settings → TMDB** and choose **Check**. The key is stored in the Keychain. Matching uses cleaned titles and years. Videos, paths and Photos clips are never sent to TMDB. Use **Remove** to forget the key and **Clear image cache** to discard saved images.

## Credits and licences

Matinee is [MIT licensed](LICENSE). It dynamically links [VLCKit 4.0.0-b1 by VideoLAN](https://github.com/videolan/vlckit/tree/4.0.0-b1), unmodified, as a separate framework under the [GNU LGPL 2.1 or later](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html). The linked source and licence are also available from **Settings → About**.

This product uses the TMDB API but is not endorsed or certified by TMDB.
