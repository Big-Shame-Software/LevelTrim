# Native prototype validation — 2026-11-27

## Build

Built with Apple Swift 6.4.2 and Xcode 27.2 on Apple Silicon. `swift test --scratch-path /tmp/LevelTrim-build` passes all 10 tests, including four parameterized export-format cases. `zsh Scripts/build-app.sh` creates a locally ad hoc signed app. The script places compiler caches inside `.build`, disables SwiftPM's nested manifest sandbox for compatibility with the development sandbox, and omits release debug-symbol generation. It has no remote package dependencies or build plugins.

## Automated checks

- Silence detection is invariant to input buffer boundaries; stereo is cut only where both channels are silent. Exact threshold, minimum duration, and location switches are checked.
- Just level preserves duration, including all-silent input, and ignores irrelevant invalid silence settings. Combined mode shortens an entirely silent 3-second file to 0.5 seconds.
- End-to-end pause removal preserves retained audio before and after the splice. Output frame counts match the removal plan. Originals remain byte-identical, and repeated runs use different output names.
- WAV, AIFF, ALAC/M4A, and FLAC are encoded, reopened, checked for actual codec/rate/channel/frame count and safe peaks, and processed again as inputs. AAC/M4A is decoded to WAV in a separate test.
- A synthetic recording alternating quiet and loud tone sections starts with approximately 23.5 dB level difference; the test requires the processed difference below 6 dB. This verifies a useful leveling effect, not subjective voice quality or exact Levelator agreement.
- Cancellation before processing and during export leaves only the input in the destination folder, with no partial output.

## Native UI checks

Opened the packaged app and inspected the main window and Settings. Both modes are available. Settings show -20 dB, 0.9 seconds, 0.5 seconds, with beginning/middle/end enabled.

Used a disposable copy of the all-silent reference input in `/tmp/LevelTrim-UI` through the native file chooser. Combined mode reported `3.0 s → 0.5 s`, one shortened pause. Cleared and reimported the same original; Just level reported `3.0 s → 3.0 s`. Returned the app to an empty queue with combined mode selected. No user recordings were used.

## Not yet verified

Exact agreement with Levelator or Audacity reference outputs; listening quality on real voices; long-recording performance; MP3/Opus import in this app; metadata/artwork; multi-stream containers; every supported macOS version; and all codec/sample-rate/channel-count combinations. The UI file chooser was exercised; drag/drop, Dock opening, and Finder reveal still need direct interaction checks.
