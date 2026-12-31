# Matinee

An iPhone video player for the videos you already have. Requires iOS 18 or later.
See [the plan](docs/plan.md) and [current progress](docs/STATUS.md).

Run `swift test --package-path Packages/MatineeCore` with Swift 6 on Linux or macOS.
For iOS, install Xcode 26 and XcodeGen, run `xcodegen generate`, then open
`Matinee.xcodeproj` and test the Matinee scheme on an iPhone simulator.
The Debug launch argument `-smoke` plays a generated MKV from Fixtures.

Matinee is [MIT licensed](LICENSE). It links the unmodified dynamic
[VLCKit 4.0.0-b1 framework by VideoLAN](https://github.com/videolan/vlckit/tree/4.0.0-b1)
under the [LGPL 2.1 or later](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html).
