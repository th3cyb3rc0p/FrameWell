# Framewell

Framewell is a native macOS app for capturing, annotating and comparing screenshots. Keep a searchable local library, spot changes between two images and export a selection as PNGs, JPEGs or one PDF.

![Framewell's comparison window with a draggable divider between two sample landscapes](docs/comparison.png)

## Try it

1. Build the app on a Mac with full Xcode installed. The build scripts include the WebP dependencies and target macOS 12.3 or later on Apple silicon and Intel.

   ```sh
   bash Build.sh
   open build/Build/Products/Release/Framewell.app
   ```

2. Select **Try comparison** in the empty library. Move the divider or choose **Difference** to highlight changed pixels. You can also import two screenshots and select **Compare**.
3. Use **Capture area** or **⌥⇧⌘X** for a new screenshot. When macOS asks for screen recording access, grant it to the copy of Framewell you plan to use.

The build uses a local ad hoc signature and has no Apple notarization. Read the [user guide](Guide.md) for shortcuts, permissions and recording controls.

## Library

- Search by name, date, dimensions or text recognized on your Mac.
- Rename images, mark favorites and filter edited captures.
- Compare two captures at a common scale. The comparison preview uses a maximum of 2,560 pixels on its longest side.
- Batch export saved images at their original resolution. PNG preserves transparency.

History keeps 50 images by default. Favorites count toward the same limit. Export important images before they expire. Editable history can retain original pixels under a redaction. Review flattened exports before sharing.

Cloud uploads and automatic updates are disabled in this build. Optional online translation and web searches can send selected text to external services.

## Testing

Run `bash Build.sh test` for the focused Xcode tests. See [build notes](DEVELOPMENT.md), [verification history](Verification.md) and [benchmark results](docs/benchmark/README.md) for test coverage and outstanding failures.

## Acknowledgments and license

Framewell 1.0.0 is an independent derivative of [macshot v4.4.0](https://github.com/sw33tLie/macshot/tree/v4.4.0) by sw33tLie and contributors. The original project and target names remain in the Xcode source tree.

Framewell is distributed under the [GNU GPL version 3](LICENSE). See [attribution and changes](Notices/Attribution.txt) and [third-party licenses](Notices/).
