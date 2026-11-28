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

Opening several files at once (2026-11-28, version 0.1.1): `open -a` with three files at launch, then two more while running, added all five to the queue in one window, and all five were processed. In 0.1.0 only the first file of each Open With reached the queue.

Adding files during a run (0.1.1): with a 56-minute MP3 processing, two files opened 1.5 s into the run were processed in the same run, after it, with no second Process (repeated once with one file). Cancel during a run with queued additions was not exercised by hand, because the SwiftUI buttons aren't reachable through System Events here; the cancel path itself is unchanged from 0.1.0.

## Level and truncate silence vs Levelator + Audacity — 2026-11-28

Two inputs, both 48 kHz stereo 24-bit. The first is a 94 s synthetic speech sample from `Fixtures/Tools/make_truncate_sample.py`, which has a known segment list. The second is a 3-minute excerpt of a real recording, picked for its many pauses. The owner ran each input through Levelator 3.0.5, then Audacity 3.7.8 Truncate Silence (−20 dB, 0.9 s, truncate to 0.5 s, tracks not independent), and separately through LevelTrim's "Level and truncate silence" with default settings. Silences were measured as runs where every channel stays below −20 dBFS.

| | Synthetic sample | Real excerpt |
|---|---:|---:|
| Input length | 94.097 s | 180.000 s |
| Levelator + Audacity | 71.442 s | 98.478 s |
| LevelTrim | 71.470 s | 98.419 s |
| Pauses cut (Levelator + Audacity / LevelTrim) | 12 / 12 | 40 / 40 |
| Same pauses cut | all 12 | all 40 |
| Pause edge difference, median / max | 0 / 15 ms | 0 / 24 ms |
| Gated level, dBFS | −18.00 / −18.07 | −18.02 / −18.08 |

- Each tool's output length equals its own leveled length minus (pause − 0.5 s) for every pause of 0.9 s or more, to the millisecond. LevelTrim's truncation rule therefore matches Audacity's. The 28 ms and 58 ms length differences come from the slightly different leveling, which moves where speech crosses −20 dB by a few milliseconds.
- On the synthetic sample, both tools kept the 0.3, 0.6 and 0.85 s pauses of the loud speaker and cut every pause of 0.95 s or more, the silences at both ends, and both halves of a long pause split by a cough. Both also cut the quiet speaker's 0.85 s pause: its word endings fall below −20 dB, so the measured silence is 0.94 s. That is the effect of the −20 dB threshold, not a difference between the tools.
- The owner exported Audacity's results as 16-bit WAV instead of 32-bit float. That doesn't affect the timing or level comparison.

## Real MP3 input — 2026-11-28

Two MP3 files outside the repository, processed with the comparison runner (Just level, then Level and truncate silence, default settings):

| | 56-minute file | 31-minute file |
|---|---:|---:|
| Format | stereo, 44.1 kHz, 62 kbps | stereo, 48 kHz, 320 kbps |
| Output frames = decoded frames | 148,232,914 = 148,232,914 | 88,547,328 = 88,547,328 |
| Processing time, each mode | about 6.5 s | about 4.1 s |
| Peak memory | about 26 MB | about 22 MB |
| 10-s window loudness spread, before → after | 2.54 → 0.72 dB | 0.58 → 0.35 dB |
| Gated level, before → after | −23.1 → −18.3 dBFS | −29.1 → −18.0 dBFS |
| Output peak | −1.00 dBFS | −1.00 dBFS |
| Pauses truncated | 444 (56:01 → 48:19) | 100 (30:45 → 29:39) |
| Pauses of 0.9 s or more left | 0 | 0 |

There is no Levelator reference for these files, since Levelator doesn't read MP3. This shows that decoding, gapless length handling, leveling and truncation work on real MP3 input. It doesn't show agreement with another tool.

## Not yet verified

Sample-exact agreement with Levelator or Audacity outputs (see the comparisons above and in HistoricalEngineComparison.md); listening by more than one listener (one blind A/B test is in HistoricalEngineComparison.md); Opus import in this app; metadata/artwork; multi-stream containers; every supported macOS version; and all codec/sample-rate/channel-count combinations. The UI file chooser was exercised; drag/drop, Dock opening, and Finder reveal still need direct interaction checks.
