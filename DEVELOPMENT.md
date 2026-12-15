# Framewell 1.0.0 source

This independent desktop fork is based on [macshot v4.4.0](https://github.com/sw33tLie/macshot/tree/v4.4.0). It is licensed under GPLv3. See LICENSE and Notices for attributions and third-party licenses. The upstream README and changelog describe the unmodified release. For Framewell behavior see Guide.md.

## Build from source

Use macOS with full Xcode installed. The packaged build used Xcode 27.2 with Swift 6.4.2 in Swift 5 mode. The scripts default to /Applications/Xcode.app. Set DEVELOPER_DIR to select a different installation.

From this extracted directory run `bash Build.sh`. No network download is needed. The script compiles the included Swift-WebP and libwebp sources for Apple silicon and Intel, then builds the sandboxed app and applies a local ad hoc signature. The result is **build/Build/Products/Release/Framewell.app**. Rebuilding can change the macOS permission identity.

Use `bash Build.sh test` for the focused test group. To work in Xcode, first run `bash BuildWebP.sh` to prepare the link directory. Then open **Source/macshot.xcodeproj** and choose the macshot scheme. The macshot target name is retained for build compatibility. Its product is Framewell. Xcode may ask you to choose local signing for development.

## Changes made 2026-12-15

- Added Source/macshot/UI/Library for the AppKit library, sample artwork, comparison window, drag and drop, multi-selection, favorites and bulk actions.
- Added Services/LibraryIndex.swift and Services/FramewellMedia.swift for on-demand OCR, metadata, difference rendering and atomic export. Added Source/macshotTests/FramewellTests.swift.
- Integrated the library into AppDelegate, the screen permission flow, history and menu commands. Assigned a separate bundle ID, container, URL scheme, icons and shortcut modifiers. Changed the default history limit to 50.
- Selected the OFFLINE compilation condition. Removed Sparkle update integration and upstream signing configuration. Online translation and web search remain optional. The offline build excludes the upload implementations.
- The project links a static WebP library compiled from the included dependency sources. It does not depend on system Homebrew packages. The original Xcode build scheme and the app source directory retain the upstream names.
- The app contains its own license and attribution notice in Contents/Resources/FramewellNotices.txt. This source archive includes the app, tests, build scripts, documentation and the dependency sources needed for this build.

## Useful entry points

The library lives in **Source/macshot/UI/Library/LibraryWindow.swift**. **Source/macshot/AppDelegate.swift** dispatches capture actions. The original overlay and editor are in **UI/Overlay** and **UI/Editor**. The recorder and video renderer are in **Capture**. The history revision format is described in **Source/docs/history-recovery.md**.
