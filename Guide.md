# Framewell 1.0

A native screenshot and recording app for macOS, based on [macshot 4.4.0](https://github.com/sw33tLie/macshot/tree/v4.4.0). Framewell has separate settings, shortcuts, permissions and history. The installed copy of macshot stays in place.

## Start here

Open **Framewell.app**. The window opens to your local screenshot library. If you move the app to Applications, quit it first and open the copy you plan to keep before granting screen access. This build is signed locally and has no Apple notarization. It contains both Apple silicon and Intel code and targets macOS 12.3 or later.

- Click **Try comparison** in the empty library. Drag across the scene, click **Swap**, then choose **Difference** to see the changed pixels in coral. **Save PNG** exports the selected view without controls.
- Click **Import** or drop images into the window to add copies to history. You can also press **⌘V** to paste an image. **File → Open Image** opens a single file directly in the editor.
- For a screenshot, choose **Capture area**. When prompted, enable Framewell under **System Settings → Privacy & Security → Screen & System Audio Recording**. On older systems this is called **Screen Recording**. If macOS requests a restart, quit and reopen Framewell. Choose capture again.
- Drag to select a region. Annotate, censor or style it, then use **⌘C** to copy or **⌘S** to save. **Esc** cancels. Window snapping, scroll capture, OCR, QR reading, pinning and video editing are available from the capture tools and menu bar.
- **Record area** starts the recording workflow. Select a region and review recording options. Use the stop control in the menu bar to finish. **Open video** opens an existing recording in Studio. **Recordings** opens the originals folder in Finder.
- Closing the library leaves Framewell in the menu bar. Click the viewfinder icon with a round lens and choose **Framewell Library**, or press **⌘L** while Framewell is active. Use **⌘Q** in the library to quit.

## Organize and compare

Use the search field for image names, dates, dimensions such as `1440x900`, or words inside a screenshot. Text recognition runs on the Mac when you search. Matches may appear gradually. The text index is kept in memory until you close the library. OCR may miss small or stylized text.

Double-click an image to edit it. Click **Done** to save back to history. **More** includes rename, copy recognized text, pin and remove. Select multiple images with **⌘-click**, or press **⌘A**. Click **Favorite** to mark the selection.

Select exactly two images for **Compare**. The views align at the top left. Transparent padding fills unequal sizes. For large images both views use a common scale capped at 2,560 pixels on the longest side. The percentage and comparison PNG then describe that preview. The normal batch export uses saved image resolution.

**Export** writes PNGs or JPEGs into a new folder, or one PDF with one image per page, in displayed order. Images are numbered to avoid name collisions. Use PNG to retain transparency.

## Shortcuts

| Action | Default |
| --- | --- |
| Capture area | ⌥⇧⌘X |
| Full screen | ⌥⇧⌘F |
| Quick capture | ⌥⇧⌘S |
| Read text and QR codes | ⌥⇧⌘T |
| Record area or stop recording | ⌥⇧⌘R |
| Compact history | ⌥⇧⌘H |
| Library, while active | ⌘L |
| Import, while in the library | ⌘I |

Global shortcuts are configurable in Settings. Some features request additional permissions, such as microphone access for narration or Accessibility for automatic scrolling. Only enable the ones you need.

## Storage and privacy

History retains the latest **50** images by default, including imports and favorites. Adjust the limit in Settings. Export important captures before they age out. History may retain editable original pixels underneath annotations, including redactions. Exporting and comparing from the library use the flattened image. Share only reviewed exports. Deleting a history entry removes the local history copy and its editable data.

Cloud uploads and automatic update checks are disabled. OCR search stays on the Mac. Using online translation or web search can send selected text to an external service. Apple Translation is the default on macOS 15 and later and may need language packs. URL actions use `framewell://` and are off by default.

The new library is in English. The inherited editor and settings use macshot’s localization resources. Framewell is an independent GPLv3 derivative. See **FramewellNotices.txt** inside the app’s Resources folder and the accompanying source archive for licenses and changes.
