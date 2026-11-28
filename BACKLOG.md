# Silence Trimmer backlog

## Current implementation — 2026-11-27

The owner's [current requirements](Documentation/ProductRequirements.md) supersede this older silence-only plan. The app now has **Just level** and **Level and truncate silence** modes, an Apple-native Swift processing library, SwiftUI interface, persisted settings, serial jobs/cancellation, safe output naming, and WAV/AIFF/ALAC/FLAC export. Synthetic integration tests exercise the engine. Levelator/Audacity reference-output compatibility remains unverified; the leveler is an independent implementation whose region selection was aligned with the recovered historical rules on 2026-11-27 (see Documentation/HistoricalEngineComparison.md). See README.md for local source-build instructions. Private Apple APIs are permitted but none is required by the current implementation. Source-only distribution replaces the original compiled-release assumptions.

Format statusque-backlog/1. Built 2026-11-24 from `.statusque/plan.json` (26 items) and the Documentation/ and Fixtures/ notes. Not ranked; ranking lives in the plan.

## [task] licence: Unlicense and clean-room rule {status: doing, area: project, effort: S, opened: 2026-11-16}
Add the Unlicense (public domain) and adopt a clean-room rule: Audacity source is read for behaviour only, never copied.
Done: LICENSE (Unlicense) and .gitignore added. Clean-room rule is written at the top of AudacityCompatibility.md. Still to do: a README line.
Source: Spec §20.2, Rule 1

## [task] audacity-research: Milestone 0: document Audacity Truncate Silence {status: doing, area: research, effort: S, needs: licence, opened: 2026-11-16}
Read Audacity's Truncate Silence source and write down threshold, duration, removal, channel and edge rules.
First draft written in Documentation/AudacityCompatibility.md from the 3.7.8 source, with open questions listed. Left: confirm with reference recordings, check blend alignment and file-edge behaviour, and read the two-channel versus separate-tracks path.
Source: Pitch §8; Spec §5.2, Milestone 0

## [task] reference-fixtures: Reference recordings from Audacity {status: doing, area: research, effort: M, opened: 2026-11-16}
Build a corpus of inputs and Audacity's outputs at the owner's settings: mono, stereo, several rates, edge and near-threshold cases.
Inputs done: 14 generated test files, a generator script and a 20-run protocol in Fixtures/Reference/README.md. Waiting on the owner to run them through Audacity 3.7.8 and save the 32-bit float WAV outputs into Fixtures/Reference/audacity_output/. Those outputs are what compatibility is measured against.
Source: Spec §14.2, Milestone 0

## [task] engine-spike: Spike: native Swift versus FFmpeg {status: open, area: research, effort: M, needs: reference-fixtures, opened: 2026-11-16}
Run FFmpeg's silenceremove and a quick native prototype against the reference fixtures and compare.
Draft in Documentation/EngineEvaluation.md. FFmpeg 9.0.1 is installed and has silenceremove, but its parameters do not describe a centred cut or Audacity's blend. Leaning native Swift; run the comparison only if the native detector misses the fixtures.
Source: Spec §7.2, §7.4

## [task] format-matrix: Test macOS 27 decode and encode support {status: done, area: research, effort: S, opened: 2026-11-16, closed: 2026-11-16}
Probe which formats AVFAudio can read and write on macOS 27 and record the result.
Done 2026-11-16 on macOS 27.0.1: decode works for WAV, AIFF, CAF, AAC, ALAC, FLAC, MP3, Opus; encode works for all of those except MP3 and Opus. Written up in Documentation/AudioFormats.md. Metadata and multi-stream files untested.
Source: Spec §8, Milestone 0

## [task] core-detector: Milestone 1: detector and edit planner {status: open, area: core, effort: L, needs: audacity-research, opened: 2026-11-16}
Swift library that finds qualifying silence in streamed PCM frames and produces an ordered, non-overlapping removal plan.
Algorithm is now known: all-channel strict threshold, minimum in frames, centred cut, selection edges as boundaries. Scalar reference first, integer frame ranges, state across buffers so buffer size never changes results. Test with in-memory synthetic audio; includes the property tests.
Source: Spec §5.3–5.8, §6, Milestone 1, §14.1, §14.3

## [task] pcm-io: Milestone 2: WAV and AIFF read and write {status: open, area: core, effort: L, needs: core-detector, opened: 2026-11-16}
Two-pass streaming processor: analyse, then write retained frames to a temporary file and validate it.
Samples away from cuts must be bit-identical; samples within about 50 frames either side of a cut carry Audacity's blend. Reader and writer sit behind protocols. Large-file memory use stays bounded, and the crossfade needs a small window read at each cut.
Source: Spec §6.1–6.2, §7.1, §12.3, Milestone 2

## [task] output-safety: Non-destructive output and naming {status: open, area: core, effort: S, needs: pcm-io, opened: 2026-11-16}
Never overwrite the original; write to a temp file, validate, then move to _trimmed, _trimmed_2 and so on.
Small but it is the safety promise of the app. Collision handling must be race-safe, and cancel or failure must remove the temp file. Build it with pcm-io.
Source: Spec §9; Pitch §5.3

## [task] compat-tests: Audacity reference compatibility tests {status: open, area: quality, effort: M, needs: pcm-io reference-fixtures, opened: 2026-11-16}
Automated tests that compare edit locations and retained samples against the reference fixtures, reporting exact match, equivalent edit or mismatch.
This is what lets the README claim compatibility. Only claim 'exact' where tests pass. Pair with the synthetic-audio test list (boundary at exactly 0.9 s, all-silent file, very short file).
Source: Spec §14.1–14.2, Rule 8

## [task] cli: Milestone 3: silencetrimmer command line {status: open, area: interface, effort: M, needs: pcm-io, opened: 2026-11-16}
CLI with process and analyze commands, explicit settings, JSON output and exit codes, built on the same core.
Gives a Terminal way to check every sample range removed and lets a coding agent verify work without driving the GUI. Small once the core exists. Never carries its own detector.
Source: Spec §11, Milestone 3; Pitch §7

## [task] app-shell: Milestone 4: SwiftUI drop window and settings {status: open, area: interface, effort: M, needs: pcm-io, opened: 2026-11-16}
One small window with a drop zone, the three settings, beginning/middle/end toggles and persisted preferences.
Easy relative to the audio work. Defaults are the owner's Audacity values (-20 dB, 0.9 s, 0.5 s). Same validation as the CLI. Also covers click-to-choose and unsupported-file messages.
Source: Spec §4.1–4.2, §17; Pitch §1

## [task] batch-queue: Batch queue, progress, cancel and results {status: open, area: interface, effort: M, needs: app-shell output-safety, opened: 2026-11-16}
One file at a time through a queue with per-file state, progress, cancel, failure isolation and a results summary of time removed.
Start serial; parallel is a later benchmark question. A failed file must not stop the batch. Results show original, result, removed and number of pauses shortened.
Source: Spec §4.4–4.5, §10; Pitch §5.2, §5.4

## [task] dock-and-folders: Dock icon drop, folders and Finder reveal {status: open, area: interface, effort: S, needs: app-shell, opened: 2026-11-16}
Register audio document types so files dropped on the Dock icon import, accept folders (non-recursive by default), and show results in Finder.
The pitch calls the Dock drop the primary interaction, so it is worth doing right after the window works. Recursive folder processing stays opt-in.
Source: Spec §4.3, §17; Pitch §5.1

## [task] accessibility: Accessibility, appearance and UI tests {status: open, area: quality, effort: M, needs: batch-queue, opened: 2026-11-16}
VoiceOver labels, keyboard operation, light and dark support, no colour-only status, and accessibility identifiers for UI automation.
Cheaper if identifiers and labels go in as each view is written. Add UI tests for import, process, cancel and unsupported files.
Source: Spec §14.4, §16.3–16.4

## [task] compressed-formats: Milestone 5: MP3, M4A, ALAC and FLAC input {status: open, area: formats, effort: L, needs: format-matrix pcm-io, opened: 2026-11-16}
Decode compressed recordings and write lossless PCM (WAV) output by default.
Lossy sources default to WAV to avoid a second lossy pass. Output format must be shown when it differs from the input. FLAC and any compressed output depend on what format-matrix finds.
Source: Spec §8, Milestone 5; Pitch §4

## [task] lossless-output: Uncompressed and lossless export {status: done, area: formats, effort: M, opened: 2026-11-27, closed: 2026-11-27}
Owner requires uncompressed/lossless output only. WAV/AIFF 24-bit PCM, Apple Lossless/M4A, and FLAC are implemented with AVAudioFile and tested by native encode/decode round trips. Sample rate and channel count are preserved. MP3/AAC export is out of scope.
Source: Owner's 2026-11-27 request; Documentation/ProductRequirements.md

## [idea] metadata: Preserve tags and artwork {status: open, area: formats, effort: M, needs: compressed-formats, opened: 2026-11-16}
Carry title, artist, album, date, comments and artwork across to the output where the format allows.
Needs a per-format compatibility matrix first. Must not delay the PCM milestone. Mostly matters once compressed formats are in.
Source: Spec §8.4

## [idea] multi-stream: Containers with several audio streams {status: open, area: core, effort: M, needs: audacity-research, opened: 2026-11-16}
Handle files holding more than one independent audio track, and Audacity's 'independently' option.
Version 1 should reject these with a clear message. Rare for voice recordings. Revisit only if a real file needs it.
Source: Pitch §6; Spec §5.7

## [task] release-prep: Milestone 6: docs, signing and release {status: open, area: project, effort: M, needs: compat-tests app-shell cli, opened: 2026-11-16}
Clean-build check, signing, licence review, build and test instructions, known limitations and the compatibility report.
Use the bss-release and bss-version skills if this goes under the Big Shame org. The compatibility report states which claims are verified.
Source: Spec §20.3, Milestone 6

## [idea] preview: Before and after preview of a pause {status: open, area: interface, effort: M, needs: batch-queue, opened: 2026-11-16}
Play a short stretch around one detected pause, original against shortened.
Both proposals call it optional. Useful for choosing the threshold, but it risks growing into a waveform editor. Keep it to one pause at a time.
Source: Pitch §5.5; Spec §23.4

## [idea] quick-action-shortcuts: Finder Quick Action and Shortcuts action {status: open, area: integration, effort: M, needs: pcm-io, opened: 2026-11-16}
Right-click Truncate Silence in Finder and an App Intent for Shortcuts, both using saved settings and the same engine.
Cheap once the core is a library. Good fit for the drag-and-forget goal.
Source: Spec §23.1–23.2

## [idea] watch-folder: Watch folder {status: open, area: integration, effort: L, needs: batch-queue, opened: 2026-11-16}
Process new recordings automatically when they appear in a chosen folder.
The hard part is knowing a file has stopped being written. Needs folder permission handling too. Not needed for v1.
Source: Spec §23.3

## [idea] presets: Named presets {status: open, area: interface, effort: S, needs: app-shell, opened: 2026-11-16}
Save several sets of silence settings such as Voice, Podcast, Lecture.
Only worth it if the owner ends up using different settings. They currently use one set.
Source: Spec §23.5

## [task] edge-crossfade: Crossfade at cut points (Audacity compatibility) {status: open, area: core, effort: S, needs: audacity-research, opened: 2026-11-16}
Reproduce Audacity's 100-frame blend at every cut, with an option to turn it off.
Not optional after all: Audacity applies it by default, so compatible mode must too. Move this into the core with the detector and test it against the fixtures. A 'no blend' switch can come later if wanted.
Source: Pitch §6; Spec §5.8

## [idea] parallel-processing: Process several files at once {status: open, area: core, effort: M, needs: batch-queue, opened: 2026-11-16}
Run more than one file in parallel.
Silence detection is cheap, so storage and decoding will limit speed. Benchmark before trying. Memory and cancellation get harder.
Source: Spec §10.2

## [task] edge-toggles: Beginning, Middle and End switches {status: open, area: core, effort: S, needs: audacity-research, opened: 2026-11-16}
Support the three Truncate Location switches, all on by default, matching the owner's installed Audacity.
Settled and now documented from the 3.7.8 source: a silence counts as 'beginning' or 'end' if it touches the selection edge within a small tolerance, else 'middle'; each is cut only if its switch is on, and at least one must be on. Fixtures should still cover an all-silent file, where one region is both start and end, and silence just inside the tolerance.
Source: Audacity 3.7.8 TruncSilenceBase.cpp (DoRemoval); owner's dialog; Spec §5.6
## [task] readme: README with the clean-room note {status: open, area: project, effort: S, needs: licence, opened: 2026-11-24}
The project has no README. The licence entry notes a README line is still to do; split out here so it can close on its own.
Source: Documentation/AudacityCompatibility.md; LICENSE
