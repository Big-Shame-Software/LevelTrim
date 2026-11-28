# Decisions

## D-0001 — Local leveling follows the recovered 1.0.336 region rules

Date: 2026-11-27
Status: Implemented
Approval: User-approved (go-ahead to fix and re-measure); exact rules agent-selected
Made by: lead (Opus), audit by independent-reviewer (Sonnet), measurement harness by implementation-engineer (Haiku)

**Decision.** In `Leveling.curve`:
1. Before segmentation, keep only 50 ms bins strictly above the mean linear bin level minus 12 dB (the historical `quiet_delta` rule). The old code took the minimum of that and two absolute floors, which made the rule ineffective.
2. A region's level is the energy average of its retained bins, not the mean of their dB values.
3. Regions come from an optimal dynamic-programming piecewise-constant fit (squared-error cost, minimum 20 entries, at most 30 breakpoints, stop at 3.5 dB RMS residual), replacing greedy top-down splitting.

**Why.** On the owner's 57-minute recording, LevelTrim's gain decisions had about 1.4 dB of scatter between 10-second windows that was unrelated to input level. Pauses and room tone (20–30 dB below speech) were driving region boundaries and region levels.

**Alternatives.** Keep the old rules and tune constants (can't remove scatter); a local, passage-relative quiet threshold (pending D-0003).

**Consequences.** A steady sound more than about 12 dB below the file's mean level is excluded from the fit and not raised. See D-0003. Processing time on the 57-minute file went from 2.8 s to 3.4 s.

**Verified.** Against the historical engine's output for the same input (harness in a scratch folder, not in the repo): waveform correlation 0.967 → 0.993; median |50 ms difference| 1.61 → 0.54 dB; p90 3.82 → 1.60 dB; 10-s window residual 1.38 → 0.48 dB; the 08:00 and 26:40 spans −4.7/−4.4 dB → −0.6/−0.2 dB. Unit test checks the fit against brute force. One existing test fails (D-0003).

## D-0002 — Final normalization's silence floor is relative to the shaped peak

Date: 2026-11-27
Status: Implemented
Approval: User-approved 2026-11-28 (agent-selected originally)
Made by: lead (Opus)

**Decision.** The −44 dB floor that decides which bins count toward the −18 dB target is measured relative to the peak of the leveled signal, not as absolute dBFS. The extra `reference × 0.01` floor is dropped.

**Why.** The historical engine scales its intermediate audio to full scale before the normalizer applies −44 dB.

**Alternatives.** Absolute floor (previous behavior).

**Consequences.** Slightly more quiet content counts toward loudness; output comes out a little louder.

**Verified.** Median level offset against the historical engine −0.49 → −0.39 dB; gated level −18.46 → −18.36 dBFS (historical −18.06). Local metrics unchanged.

## D-0003 — A much quieter speaker is treated as Levelator treats it

Date: 2026-11-27
Status: Implemented
Approval: User-approved (owner chose to test real Levelator and copy its behavior)
Made by: user and lead (Opus)

**Decision.** Keep D-0001's global quiet-bin rule unchanged. The unit test that expected a steady −34 dBFS tone beside a −10.5 dBFS one to be leveled now expects it to stay 23.5 dB apart, as Levelator leaves it. A new test requires a speech-like speaker 20 dB quieter to be leveled to within 4 dB.

**Why.** The owner ran the probes in `Fixtures/LevelatorProbe/` through Levelator 3.0.5. Results (quiet-to-loud gap after processing):

| Probe | Input | Levelator 3.0.5 | LevelTrim |
|---|---:|---:|---:|
| P1 steady tone | 23.5 dB | 23.5 dB | 23.5 dB |
| P2 speech-like | 23.5 dB | 1.3 dB | 2.5 dB |
| P3 speech-like | 15.0 dB | 0.4 dB | 0.7 dB |

On P1, both outputs measure −38.5 / −15.0 dB.

**Alternatives.** A passage-relative quiet threshold. Rejected because it would differ from Levelator.

**Consequences.** A steady sound far below the file's mean level is not raised. Real speech with pauses is still leveled. LevelTrim leaves about 1 dB more gap than Levelator on the speech-like probes.

**Verified.** Probe measurements above (section RMS over bins where the input is active). `swift test`: 13 tests pass.

## D-0004 — The normalizer predicts loudness from the gains it actually applies

Date: 2026-11-28
Status: Implemented
Approval: User-approved (go-ahead to remove the remaining level offset); the fix itself agent-selected
Made by: lead (Opus), reviewed by independent-reviewer (Sonnet)

**Decision.** The final normalization's bisection, peak constraint and returned curve all use the same boundary gains, `min(base[j-1], base[j])`. Previously, loudness and peaks were predicted from per-bin gains `base[i]`, which are equal or higher.

**Why.** The output landed about 0.3 dB below the −18 dB target on both real recordings. The normalizer believed it had reached −18 dB because its prediction used higher gains than it applied. Where the gate and loud-passage gains change from one bin to the next, taking the lower neighbor systematically lowers the applied gain.

**Alternatives.** Apply the average of neighboring gains, which could break the −1 dB peak ceiling. Add a fixed +0.3 dB correction, which would hide the cause and vary by recording.

**Consequences.** Output loudness matches the target as measured on the written audio. The peak ceiling is still guaranteed: each bin's peak is checked against both of its boundary gains, and smoothing only lowers values.

**Verified.** Gated level difference against the reference engine: recording 1 (historical 1.0.336) −0.30 → −0.04 dB; recording 2 (Levelator 3.0.5) −0.28 → −0.04 dB. Median 50 ms difference −0.39 → −0.12 / −0.14 dB. Output sample peak −1.0000 dBFS on both. New test `normalizedSpeechLandsOnTargetLevel` fails on the old code and passes on the new; 14 tests pass.

## D-0005 — What goes into git, and the app's bundle ID

Date: 2026-11-28
Status: Implemented
Approval: User-approved 2026-11-28 (agent-selected originally, during the first commit)
Made by: lead (Opus)

**Decision.**
1. Reference material that is not ours to redistribute stays untracked and listed in `.gitignore`: the Levelator archives and binaries, the Internet Archive mirror, the LevelatorMP4 wrapper and the Audacity source. Docs may still cite paths inside them.
2. The generated Levelator probe WAVs (about 80 MB, inputs and Levelator 3.0.5 outputs) stay local for now. The inputs can be regenerated with `Fixtures/Tools/make_levelator_probes.py`. The small Audacity reference inputs (about 9 MB) are committed.
3. The bundle ID in `Scripts/build-app.sh` changes from `com.bigshame.LevelTrim` to `io.github.big-shame-software.LevelTrim`, and the plist gains the N©! `NSHumanReadableCopyright` line, per the Big Shame identity rules.

**Why.** Redistribution rights; keeping history small (a file added later can still be added, but removing a committed file means rewriting history); identity rules.

**Consequences.** The Levelator outputs exist only on this Mac until the owner decides to commit them. Settings saved under the old bundle ID are not carried over. That is acceptable before any release.

**Verified.** `bss-check.sh` clean apart from "no project file" and "no origin remote" warnings; built app's plist lints and reports the new bundle ID; 14 tests pass.

## D-0006 — Minimum system is macOS 27

Date: 2026-11-28
Status: Implemented
Approval: User-approved
Made by: user

**Decision.** The deployment target goes from macOS 14 to macOS 27. That covers `Package.swift`, the comparison runner package, `LSMinimumSystemVersion` in `Scripts/build-app.sh`, and the README requirement.

**Why.** It lets the code use current APIs without availability checks, for example `AVAudioFile.close()` (macOS 15+), and the cleanup planned after an outside framework audit.

**Alternatives.** Stay on macOS 14 and guard newer calls with `#available`.

**Consequences.** The app no longer runs on macOS 14–26. Building it needs the macOS 27 SDK (Xcode 27).

**Verified.** Clean debug build with tests, no warnings, on Xcode 27.2 / Swift 6.4.2. 14 tests pass. The comparison runner builds.

## D-0007 — Release 0.1.0 packaging and brand

Date: 2026-11-28
Status: Implemented
Approval: Shelf user-approved; version number and packaging agent-selected, not user-approved
Made by: user (shelf), lead (Opus) (the rest)

**Decision.**
1. The first public version is 0.1.0, build 1: public but explicitly unstable (bss-version rule for `0.y.z`).
2. LevelTrim is filed under Music and Audio Production, in the Media brand family. Its hero object is a record with a rainbow-striped label, so it stays distinct from Phantasie's cassette in the same family.
3. The app icon is an Icon Composer file (`Packaging/LevelTrim.icon`, with the layer drawn by `Scripts/make-icon.swift`). `Scripts/build-app.sh` compiles it with `xcrun actool`, so the project stays SwiftPM-only, with no Xcode project.
4. `Scripts/build-app.sh` takes an optional output folder for neutral-path release builds, and strips local symbols.

**Why.** Brand and versioning rules for a first release; keep the build simple.

**Alternatives.** Version 1.0.0, rejected because only two recordings and one listener stand behind it. An XcodeGen project like Phantasie's, rejected as unneeded for a single SwiftPM app target.

**Consequences.** Building the app needs Xcode 27's `actool` (part of the Xcode install).

**Verified.** Neutral-path build in `/Users/Shared/bss-release`: `bss-check.sh --app` is clean (bundle ID, N©! line, ad hoc with no team, no identity strings). Icon present in the bundle; About window and empty state captured on screen; 14 tests pass.
