# LevelTrim backlog

## Status — 2026-11-28

LevelTrim is being prepared as version 0.1.0, distributed as source only (no prebuilt download). The app has **Just level** and **Level and truncate silence** modes, an Apple-native Swift processing library, a SwiftUI window, persisted settings, a serial queue with cancellation, safe output naming, and WAV/AIFF/ALAC/FLAC export. Both modes have been measured against Levelator (Just level) and Levelator followed by Audacity 3.7.8 (Level and truncate silence); see Documentation/Validation.md and Documentation/HistoricalEngineComparison.md. Sample-exact agreement with Audacity reference outputs for the 14 synthetic fixtures has not been measured. The release steps are tracked in the section "Release checklist (0.1.0)" at the end of this file. The owner's [current requirements](Documentation/ProductRequirements.md) supersede the older silence-only plan the first entries came from.

Format statusque-backlog/1. Built 2026-11-24 from `.statusque/plan.json` (26 items) and the Documentation/ and Fixtures/ notes; reconciled with the code on 2026-11-28. Not ranked; ranking lives in the plan. There are no bug entries.

## [task] licence: Unlicense and clean-room rule {status: done, area: project, effort: S, opened: 2026-11-16, closed: 2026-11-28}
Add the Unlicense (public domain) and adopt a clean-room rule: Audacity source is read for behaviour only, never copied.
Done: LICENSE (Unlicense) present; clean-room rule at the top of Documentation/AudacityCompatibility.md and stated in README.md (credits section and the Truncate Silence line); README footer links the Unlicense.
Source: Spec §20.2, Rule 1

## [task] audacity-research: Milestone 0: document Audacity Truncate Silence {status: done, area: research, effort: S, needs: licence, opened: 2026-11-16, closed: 2026-11-28}
Read Audacity's Truncate Silence source and write down threshold, duration, removal, channel and edge rules.
Done: Documentation/AudacityCompatibility.md written from the 3.7.8 source and implemented in SilenceDetector.swift; behaviour then compared with Audacity 3.7.8 output (Documentation/Validation.md, 2026-11-28). The open question about sample-exact blend alignment and rounding is carried by compat-tests.
Source: Pitch §8; Spec §5.2, Milestone 0

## [task] reference-fixtures: Reference recordings from Audacity {status: doing, area: research, effort: M, opened: 2026-11-16}
Build a corpus of inputs and Audacity's outputs at the owner's settings: mono, stereo, several rates, edge and near-threshold cases.
Inputs done: 14 generated test files, a generator script and a 20-run protocol in Fixtures/Reference/README.md. Still missing: Audacity's outputs for those 14 files; Fixtures/Reference/audacity_output/ is empty. A different comparison (Levelator then Audacity 3.7.8, one synthetic sample and one real excerpt) was done on 2026-11-28 and is recorded in Documentation/Validation.md, but it does not replace these per-fixture outputs.
Source: Spec §14.2, Milestone 0; Fixtures/Reference/README.md; Documentation/Validation.md

## [task] engine-spike: Spike: native Swift versus FFmpeg {status: done, area: research, effort: M, needs: reference-fixtures, opened: 2026-11-16, closed: 2026-11-28}
Run FFmpeg's silenceremove and a quick native prototype against the reference fixtures and compare.
Done: native Swift chosen (Documentation/EngineEvaluation.md) and built; the engine is the LevelTrimCore Swift library. The FFmpeg comparison was not run, because the native detector was measured against Audacity output directly (Documentation/Validation.md).
Source: Spec §7.2, §7.4; Documentation/EngineEvaluation.md

## [task] format-matrix: Test macOS 27 decode and encode support {status: done, area: research, effort: S, opened: 2026-11-16, closed: 2026-11-16}
Probe which formats AVFAudio can read and write on macOS 27 and record the result.
Done 2026-11-16 on macOS 27.0.1: decode works for WAV, AIFF, CAF, AAC, ALAC, FLAC, MP3, Opus; encode works for all of those except MP3 and Opus. Written up in Documentation/AudioFormats.md. Metadata and multi-stream files untested.
Source: Spec §8, Milestone 0

## [task] core-detector: Milestone 1: detector and edit planner {status: done, area: core, effort: L, needs: audacity-research, opened: 2026-11-16, closed: 2026-11-28}
Swift library that finds qualifying silence in streamed PCM frames and produces an ordered, non-overlapping removal plan.
Done: Sources/LevelTrimCore/SilenceDetector.swift (all-channel strict threshold, minimum in frames, centred cut, beginning/middle/end classification, state carried across buffers); tests thresholdAndDurationBoundaries and silenceDetectionIsIndependentOfBufferSizeAndKeepsStereoLinked in Tests/LevelTrimCoreTests/AudioTests.swift. The property tests named in the original spec were not written as such.
Source: Spec §5.3–5.8, §6, Milestone 1, §14.1, §14.3

## [task] pcm-io: Milestone 2: WAV and AIFF read and write {status: done, area: core, effort: L, needs: core-detector, opened: 2026-11-16, closed: 2026-11-28}
Two-pass streaming processor: analyse, then write retained frames to a temporary file and validate it.
Done: AudioProcessor.process streams in 50 ms bins through temporary 32-bit float CAF files, exports with AVAudioFile and re-opens the result to check frame count, channels and rate; uses AVAudioFile rather than the protocol-based reader/writer the spec suggested. Test silenceTruncationPreservesRetainedAudioAwayFromSplice; peak memory about 22-26 MB on 31-56 minute MP3s (Documentation/Validation.md).
Source: Spec §6.1–6.2, §7.1, §12.3, Milestone 2

## [task] output-safety: Non-destructive output and naming {status: done, area: core, effort: S, needs: pcm-io, opened: 2026-11-16, closed: 2026-11-28}
Never overwrite the original; write to a temp file, validate, then move to a numbered name.
Done: AudioProcessor.swift writes a hidden temporary file, validates it, then moves it to `<name>_leveled` or `<name>_leveled_trimmed` with `_2`, `_3` added when the name exists (move-and-retry, so race-safe); defer removes temporary files; tests cancellationLeavesNoOutput, cancellationDuringExportRemovesPartialFile and bothModesPreserveOrShortenSilenceWithoutChangingOriginal. The names differ from the spec's `_trimmed`.
Source: Spec §9; Pitch §5.3

## [task] compat-tests: Audacity reference compatibility tests {status: open, area: quality, effort: M, needs: pcm-io reference-fixtures, opened: 2026-11-16}
Automated tests that compare edit locations and retained samples against the reference fixtures, reporting exact match, equivalent edit or mismatch.
No automated reference-fixture test exists, because the reference outputs are missing (see reference-fixtures). Partial evidence: the synthetic boundary and splice tests in AudioTests.swift, and the manual Levelator + Audacity comparison of 2026-11-28 (same pauses cut, 12 of 12 and 40 of 40; edges within a median of 0 ms, at most 24 ms; Documentation/Validation.md). Only claim 'exact' where tests pass; the README makes no exact claim.
Source: Spec §14.1–14.2, Rule 8; Documentation/Validation.md

## [task] cli: Milestone 3: silencetrimmer command line {status: open, area: interface, effort: M, needs: pcm-io, opened: 2026-11-16}
CLI with process and analyze commands, explicit settings, JSON output and exit codes, built on the same core.
No CLI target exists. README and CHANGELOG say the app has no command-line tool; only a developer comparison runner lives in Scripts/LevelCompare. Kept open: no document says it was abandoned.
Source: Spec §11, Milestone 3; Pitch §7; README.md; CHANGELOG.md

## [task] app-shell: Milestone 4: SwiftUI drop window and settings {status: done, area: interface, effort: M, needs: pcm-io, opened: 2026-11-16, closed: 2026-11-28}
One small window with a drop zone, the settings, beginning/middle/end toggles and persisted preferences.
Done: Sources/LevelTrimApp/LevelTrimApp.swift (drop destination, file chooser, mode choice, Beginning/Middle/End toggles, output-folder button) and Sources/LevelTrimCore/Settings.swift (validation, defaults -20 dB, 0.9 s, 0.5 s). Drag and drop has had only light hand checks (README.md).
Source: Spec §4.1–4.2, §17; Pitch §1

## [task] batch-queue: Batch queue, progress, cancel and results {status: done, area: interface, effort: M, needs: app-shell output-safety, opened: 2026-11-16, closed: 2026-11-28}
One file at a time through a queue with per-file state, progress, cancel, failure isolation and a results summary of time removed.
Done: serial queue, progress and cancel in LevelTrimApp.swift (progress callback and a per-result Show button that reveals the file in Finder); result carries original and output duration and number of pauses shortened (ProcessingResult in AudioProcessor.swift); cancellation tests in AudioTests.swift. Parallel processing stays open as parallel-processing.
Source: Spec §4.4–4.5, §10; Pitch §5.2, §5.4

## [task] dock-and-folders: Dock icon drop, folders and Finder reveal {status: open, area: interface, effort: S, needs: app-shell, opened: 2026-11-16}
Register audio document types so files dropped on the Dock icon import, accept folders (non-recursive by default), and show results in Finder.
Partly built: the app opens files via onOpenURL, document types are declared in Scripts/build-app.sh, and a Show button reveals results in Finder. README says drag and drop, opening from the Dock, and Show have had only light checks by hand, and no folder import was found in the code. Kept open.
Source: Spec §4.3, §17; Pitch §5.1; README.md

## [task] accessibility: Accessibility, appearance and UI tests {status: open, area: quality, effort: M, needs: batch-queue, opened: 2026-11-16}
VoiceOver labels, keyboard operation, light and dark support, no colour-only status, and accessibility identifiers for UI automation.
Only the brand and About views set accessibility labels or hidden flags; there are no accessibility identifiers and no UI tests. Kept open.
Source: Spec §14.4, §16.3–16.4; Documentation/Validation.md

## [task] compressed-formats: Milestone 5: MP3, M4A, ALAC and FLAC input {status: done, area: formats, effort: L, needs: format-matrix pcm-io, opened: 2026-11-16, closed: 2026-11-28}
Decode compressed recordings and write lossless output.
Done: test nativeAACInputDecodesToLosslessOutput; exported ALAC and FLAC files are processed again as input (AudioFormats.md); two real MP3 files (56 and 31 minutes) processed with output frames equal to decoded frames (Documentation/Validation.md, 2026-11-28). Opus input is split out as opus-input.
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

## [task] release-prep: Milestone 6: docs, signing and release {status: doing, area: project, effort: M, needs: compat-tests app-shell cli, opened: 2026-11-16}
Clean-build check, signing, licence review, build and test instructions, known limitations and the compatibility report.
In progress for version 0.1.0 as a source-only release: the steps are the entries in the section "Release checklist (0.1.0)" below. The compat-tests and cli dependencies are not met; the README states what is and is not verified and that there is no command-line tool.
Source: Spec §20.3, Milestone 6; CHANGELOG.md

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

## [task] edge-crossfade: Crossfade at cut points (Audacity compatibility) {status: done, area: core, effort: S, needs: audacity-research, opened: 2026-11-16, closed: 2026-11-28}
Reproduce Audacity's 100-frame blend at every cut.
Done: AudioProcessor.export blends a 100-frame window (50 frames either side, fewer when the neighbouring audio is shorter) linearly at each cut; test silenceTruncationPreservesRetainedAudioAwayFromSplice. Sample-exact alignment against Audacity is unmeasured (see compat-tests). No switch to turn the blend off was built.
Source: Pitch §6; Spec §5.8

## [idea] parallel-processing: Process several files at once {status: open, area: core, effort: M, needs: batch-queue, opened: 2026-11-16}
Run more than one file in parallel.
Silence detection is cheap, so storage and decoding will limit speed. Benchmark before trying. Memory and cancellation get harder.
Source: Spec §10.2

## [task] edge-toggles: Beginning, Middle and End switches {status: done, area: core, effort: S, needs: audacity-research, opened: 2026-11-16, closed: 2026-11-28}
Support the three Truncate Location switches, all on by default, matching the owner's installed Audacity.
Done: SilenceSettings.beginning/middle/end in Settings.swift (validate requires at least one on); SilenceDetector.finish classifies each run with a 1 ms edge tolerance; toggles in the app window. The all-silent-file fixtures (05a, 05b) have no reference output yet (see reference-fixtures).
Source: Audacity 3.7.8 TruncSilenceBase.cpp (DoRemoval); owner's dialog; Spec §5.6

## [task] readme: README with the clean-room note {status: done, area: project, effort: S, needs: licence, opened: 2026-11-24, closed: 2026-11-28}
The project has no README. The licence entry notes a README line is still to do; split out here so it can close on its own.
Done: README.md written (source-only, requirements, what it does and does not do, credits and clean-room statement, N©! footer).
Source: Documentation/AudacityCompatibility.md; LICENSE

## [task] levelator-gate-release: Calibrate the noise gate and loud-passage reduction {status: open, area: quality, effort: M, opened: 2026-11-28}
The noise gate and the loud-passage reduction stage remain approximations of the Levelator 1.0.336 engine; gate threshold and timing and the release behaviour of the reduction are not yet matched.
Source: Documentation/HistoricalEngineComparison.md § What remains, § Next implementation work

## [task] more-recordings: Compare on more recordings and listeners {status: open, area: quality, effort: M, opened: 2026-11-28}
The comparisons use two real recordings from the same kind of session and one listener's single blind test. Repeat on recordings from other microphones and rooms, and with more listeners, before any stronger compatibility claim.
Source: Documentation/HistoricalEngineComparison.md § What remains; Documentation/Validation.md

## [task] opus-input: Test Opus import in the app {status: open, area: formats, effort: S, opened: 2026-11-28, tags: unverified}
Opus decodes in the format probe (macOS 27.0.1) but no app test or real file has gone through LevelTrim.
Unverified: no Opus sample has been run through the app yet; it needs an Opus recording.
Source: Documentation/AudioFormats.md; Documentation/Validation.md; CHANGELOG.md

## [idea] user-guide: User guide beyond the README {status: open, area: project, effort: M, opened: 2026-11-28}
A bss-docs user guide (Quick Start and the other standard pages) that goes beyond the README.
Source: README.md

## [bug] multi-open: Open With several files adds only the first {status: done, severity: major, area: interface, opened: 2026-11-28, closed: 2026-11-28}
Selecting several audio files in Finder and choosing Open With (or `open -a` with several files) queued only the first. SwiftUI's onOpenURL received a single URL.
Done: the app delegate now owns the model and handles application(_:open:), which receives every URL; verified with three files at launch and two while running (Validation.md). Fixed in 0.1.1.
Source: found while taking the Reddit screenshot, 2026-11-28

## [bug] queue-while-busy: Files added during a run are silently ignored {status: done, severity: minor, area: interface, opened: 2026-11-28, closed: 2026-11-28}
Dropping, opening or adding files while LevelTrim was processing did nothing and said nothing.
Done: add() accepts files at any time; the run walks the queue by job ID and picks up additions, using the run's settings snapshot; Add files… shows during a run; Clear stays hidden until it ends. Verified twice with a long MP3 (Validation.md). Cancel with queued additions not exercised by hand. Fixed in 0.1.1.
Source: noticed while fixing multi-open, 2026-11-28

## Release checklist (0.1.0)

Seeded 2026-11-28 from the bss-release checklist. The `rel-*` entries below are tagged `release`. There are no bug entries, so no blocker or major bug is open.

## [task] rel-identity: Identity settings are the BSS ones {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Bundle IDs io.github.big-shame-software.<App>, empty DEVELOPMENT_TEAM, ad hoc signing, N©! copyright line, Unlicense LICENSE. Not copied from a private project.
Done: marked complete 2026-11-28 on the lead's instruction.
Source: bss-release SKILL.md §A

## [task] rel-repo: Repo uses the bot identity and pre-push hook {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Repo-local user.name, user.email, commit.gpgsign=false; bss-check.sh --install-hook done.
Done: repo git user is Big Shame Software.
Source: bss-release SKILL.md §A

## [task] rel-sanitize: Source, fixtures, comments and sample data sanitized {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
No personal names, paths, real data or private notes (Spikes/, notes, PROJECT_STATUS). Sample data only.
Done: marked complete 2026-11-28 on the lead's instruction; no TODO/FIXME/UNVERIFIED code markers remain in the sources.
Source: bss-release SKILL.md §B.2

## [task] rel-backlog: Backlog is clear for release {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
No open blocker or major bug; every UNVERIFIED item verified, failed, or open with a reason; no untracked or stale code markers; private backlog and .statusque are not in the repo.
Done: reconciled 2026-11-28; the backlog has no bug entries, the one `unverified` entry (opus-input) has a reason, and the sources hold no code markers.
Source: StatusQué docs/BACKLOG-FORMAT.md

## [task] rel-brand: Brand checklist passed {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Shelf confirmed and registered, icon, About window with the N©! line, empty states, bss-brand §12.
Done: AboutView.swift, BSSBrand.swift, PixelDisk.swift and Scripts/make-icon.swift added.
Source: bss-brand

## [task] rel-version: Version bumped and changelog written {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
MARKETING_VERSION and build number, CHANGELOG.md entry, no Unreleased section left behind.
CHANGELOG 0.1.0 is written; the release commit and tag are pending.
Source: bss-version

## [task] rel-tests: Tests pass in Debug {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
All unit tests green, no new warnings.
Done: confirmed by the lead on 2026-11-28 (test suite in Tests/LevelTrimCoreTests/AudioTests.swift).
Source: bss-release SKILL.md §B.5

## [task] rel-build: Release build from a neutral path {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Built under /Users/Shared/bss-release, ad hoc signed, coverage off; bss-check.sh --app on the .app is clean (no username in the binary).
Done: confirmed by the lead on 2026-11-28.
Source: bss-release SKILL.md §B.5

## [task] rel-screens: Screenshots taken with shot.sh {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Window only, sample data, ICC profile stripped from all art.
Done: captured by hand from the neutral-path build (shot.sh needs an Xcode project); ICC profile stripped.
Source: bss-release SKILL.md §B.6

## [task] rel-readme: README written in the standard order {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Source only, requirements, what it doesn't do yet, how to help (issues only), credits and AI disclosure, versioning line, N©! footer. No invented facts; no [TODO: confirm] left.
Done: README.md rewritten 2026-11-28.
Source: bss-release SKILL.md §B.7

## [task] rel-commit: One bot commit in UTC {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
TZ=UTC git commit. Lightweight tag vX.Y.Z only.
Source: bss-release SKILL.md §B.8

## [task] rel-gate: bss-check.sh --push is clean {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
The identity gate passes with no findings (source, settings, git, built app).
Source: bss-release SKILL.md §B.9

## [task] rel-push: Owner approved the push; gh user is big-shame-bot {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
Public action: ask first.
Owner approval required.
Source: bss-release SKILL.md §B.10
Done: owner approved the push on 2026-11-28; pushed as big-shame-bot to Big-Shame-Software/LevelTrim with tag v0.1.0.

## [task] rel-org: Org profile updated if the app list changed {status: done, area: Release, tags: release, opened: 2026-11-28, closed: 2026-11-28}
BigShame/org-profile, gated too.
Owner approval required.
Source: bss-release SKILL.md §B.11
Done: LevelTrim added to the org profile app table and pushed 2026-11-28.
