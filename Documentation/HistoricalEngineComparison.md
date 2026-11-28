# Historical engine execution — 2026-11-27

## Result

The exact historical executable inspected in this project successfully processed the owner's original 57-minute recording (source AIFF). Exit status was **0**. Its output (the historical 1.0.336 output) is saved beside the source.

This file's first sections record the run and the comparison made before the 2026-11-27 leveling change. The results after that change are in [After the 2026-11-27 leveling change](#after-the-2026-11-27-leveling-change).

The historical and current Mac Levelator outputs are very close overall, although not identical. The version mismatch does **not** explain the main difference between LevelTrim and Levelator on this recording. This is a measurement-based conclusion for this recording, not a listening assessment or a claim that all versions behave identically.

## Executable and execution provenance

- Executable: `Levelator-1.3.0-Python2.5/level/linux/level`, unmodified 32-bit x86 Linux ELF. It reports **1.0.336** with `--version`; 1.3.0 is the enclosing archive version.
- Executable SHA-256: `8126653b93f7fa5d5a687bed946e52762b28365f0e1f3e5a67251a35f8eb457c`.
- Current installed Mac reference: `/Applications/Levelator.app`, **3.0.5, build 13**, according to its Info.plist.
- Execution: UTM's QEMU 10.0.2 system emulator, Tiny Core Linux 16 x86 guest, contemporary Tiny Core libsndfile/FLAC/Vorbis/Ogg and system runtimes. This runs the original binary, but does not recreate its original operating-system/library versions.
- Guest network disabled, no host folder sharing. A private ext2 working disk held a source copy, intermediate files, and output. The original wrapper's normal time-based launch-key protocol was used. No executable patching occurred. The guest was synced, all working mounts unmounted, and powered off before extraction.

Source SHA-256: `0a2f09df830ac8a6ebbfe9e45a80765ed1512e33c764c8e2e4b57e615f147d86`.

Historical output SHA-256: `256c447657f2112ac196f3aadc455941d76ec5db0a32e4f2eeef7bcd098351cf`.

Source and destination directory: a local folder outside the repository. The output was created exclusively as a new file; existing recordings were not overwritten. All processing and measurements occurred locally.

## Matched-input comparison

All three outputs contain **163,301,376 frames**, stereo 48 kHz, 24-bit PCM, duration **3,402.112 seconds** (56:42.112). Their timelines align at zero frames. LevelTrim's comparison file is its matched-AIFF output, not its earlier AAC-derived WAV.

| Measurement | Historical 1.0.336 | Mac 3.0.5 | LevelTrim z |
|---|---:|---:|---:|
| Sample peak, dBFS | -1.000 | -1.000 | -1.000 |
| Whole-file RMS, dBFS | -23.429 | -23.421 | -23.873 |
| Gated RMS estimate, dBFS | -18.060 | -18.062 | -18.512 |
| Shared active-second RMS p10, dBFS | -21.429 | -21.366 | -22.836 |
| Shared active-second RMS median, dBFS | -18.050 | -18.030 | -19.354 |
| Shared active-second RMS p90, dBFS | -15.744 | -15.750 | -15.522 |
| Shared active-second p10–p90 spread, dB | 5.685 | 5.616 | 7.314 |
| Full-scale/clipped samples | 0 | 0 | 0 |

Measurements use native AVAudioFile float decoding and Accelerate. Gated RMS excludes 50 ms bins whose louder-channel RMS is at or below -44 dBFS; it is an independent estimate, not the engine's internal normalization metric. The active-second table uses the same mask across all three outputs: stereo RMS above -40 dBFS in each, at least ten qualifying 50 ms bins per one-second window, and energy averaging over those bins. There are 1,022 retained windows. These shared-mask figures differ slightly from earlier pairwise-mask figures.

## Historical versus current Levelator

Full-file normalized waveform correlation is **0.998856**. In jointly active 50 ms windows (both stereo RMS values above -35 dBFS):

- Median Mac-minus-historical RMS difference: **-0.05535 dB**.
- Median absolute difference: **0.05535 dB**; 90th percentile: **0.05535 dB**.
- **94.91%** of active windows differ by no more than **0.1 dB**.
- After accounting for the median gain offset, **91.76%** agree within **0.001 dB** in this window-level metric.
- There are localized larger differences: for example, at **12:30.850**, the Mac output's 50 ms RMS is **9.28 dB higher**. This is a short-window example, not a whole-passage average or a listening-quality judgment.

The outputs are therefore neither bit-identical nor merely globally scaled copies. The close overall correspondence supports using the historical engine as a useful baseline, while retaining the current Mac output as a separate reference.

## Historical versus LevelTrim (before the 2026-11-27 leveling change)

Full-file normalized waveform correlation is **0.966780**. For jointly active 50 ms windows above -35 dBFS, LevelTrim-minus-historical has median **-0.884 dB**, median absolute difference **1.614 dB**, and 90th-percentile absolute difference **3.816 dB**.

At 08:00–08:10, LevelTrim's median active-bin level is **4.72 dB quieter** than the historical output. At 26:40–26:50 it is **4.35 dB quieter**. These differences remain similar to those observed against current Mac Levelator. On the shared three-way active-second metric, LevelTrim's spread is **1.63 dB wider** than the historical engine's.

At the time of this comparison, the next implementation work was to address local region estimation, segmentation, and gain behavior. That work is recorded below.

## After the 2026-11-27 leveling change

### What changed

Four rules in `Leveling.curve` changed (recorded in D-0001 and D-0002 in `DECISIONS.md`):

1. Before segmentation, only 50 ms bins strictly above the mean linear bin level minus 12 dB are kept (the historical `quiet_delta` rule). The previous code took the minimum of that and two absolute floors, which made the rule ineffective.
2. A region's level is the energy average of its retained bins, not the mean of their dB values.
3. Regions come from an optimal dynamic-programming piecewise-constant fit (squared-error cost, minimum 20 entries, at most 30 breakpoints, stop at 3.5 dB RMS residual), replacing greedy top-down splitting.
4. Final normalization's -44 dB silence floor is measured relative to the peak of the leveled signal, not as absolute dBFS.

LevelTrim remains an independent implementation. On this recording its output is closer to the historical output, but it is not claimed to be compatible with Levelator.

### Method

The previous engine's output was first reproduced exactly by the comparison harness (waveform correlation 1.000), so the before and after figures are like-for-like. The harness is in `Scripts/LevelCompare/` (see its README). Both LevelTrim outputs were compared with the same historical 1.0.336 output for the same source.

- Levels are 50 ms bins of max-channel RMS.
- A bin is jointly active when both outputs are above -35 dBFS.
- Window statistics use 10-second windows with at least 60 bins where the source is above -44 dBFS. There are 142 such windows.

### Results

| Measurement | LevelTrim before | LevelTrim after | Reference |
|---|---:|---:|---:|
| Waveform correlation with historical output | 0.967 | 0.993 | — |
| Median 50 ms difference (LevelTrim - historical), dB | -0.884 | -0.388 | — |
| Median absolute difference, dB | 1.614 | 0.536 | — |
| 90th-percentile absolute difference, dB | 3.816 | 1.595 | — |
| Jointly active 50 ms bins within 1 dB | 0.342 | 0.803 | — |
| Gated level, dBFS | -18.512 | -18.362 | historical -18.060 |
| Std of 10-s window level, dB | 1.436 | 0.760 | historical 0.688; source 2.109 |
| Residual std of 10-s window difference, dB | 1.384 | 0.477 | — |
| 08:00-08:10 span difference, dB | -4.722 | -0.633 | — |
| 26:40-26:50 span difference, dB | -4.352 | -0.167 | — |

### Quiet-speaker probes (D-0003)

The probes in `Fixtures/LevelatorProbe/` were run through Levelator 3.0.5 by the owner. The table gives the quiet-to-loud gap after processing, measured as section RMS over bins where the input is active.

| Probe | Input | Levelator 3.0.5 | LevelTrim |
|---|---:|---:|---:|
| P1 steady tone | 23.5 dB | 23.5 dB | 23.5 dB |
| P2 speech-like | 23.5 dB | 1.3 dB | 2.5 dB |
| P3 speech-like | 15.0 dB | 0.4 dB | 0.7 dB |

On P1 both outputs measure -38.5 / -15.0 dB. Levelator leaves a steady sound far below the file's mean level unraised; LevelTrim now does the same, while real speech with pauses is still leveled. LevelTrim leaves about 1 dB more gap than Levelator on the speech-like probes.

### Second recording (2026-11-28)

A second 57-minute stereo recording (48 kHz, 24-bit, the same length as the first), compared with its Levelator 3.0.5 output. The historical engine was not run on this one. Same harness and method. It has 87 qualifying 10-second windows.

| Measurement | LevelTrim before | LevelTrim after | Levelator 3.0.5 |
|---|---:|---:|---:|
| Waveform correlation with Levelator output | 0.964 | 0.993 | — |
| Median 50 ms difference (LevelTrim - Levelator), dB | -0.469 | -0.394 | — |
| Median absolute difference, dB | 1.125 | 0.502 | — |
| 90th-percentile absolute difference, dB | 4.774 | 1.679 | — |
| Jointly active 50 ms bins within 1 dB | 0.456 | 0.799 | — |
| Gated level, dBFS | -18.536 | -18.502 | -18.226 |
| Std of 10-s window level, dB | 1.170 | 0.570 | 0.520 (source 1.216) |
| Residual std of 10-s window difference, dB | 1.151 | 0.459 | — |

The changes were made using the first recording only. On this independent recording the local agreement improves by about the same amount, and the overall level was again about 0.3-0.4 dB low before the D-0004 fix below.

### Level offset fix (2026-11-28, D-0004)

The remaining overall offset came from the final normalizer. It predicted loudness from higher per-bin gains than the boundary gains it actually applied. With prediction and output using the same gains:

| Measurement | Recording 1 (vs historical 1.0.336) | Recording 2 (vs Levelator 3.0.5) |
|---|---:|---:|
| Gated level difference, dB | -0.30 → -0.04 | -0.28 → -0.04 |
| Median 50 ms difference, dB | -0.388 → -0.115 | -0.394 → -0.138 |
| Median absolute difference, dB | 0.536 → 0.332 | 0.502 → 0.364 |
| 90th-percentile absolute difference, dB | 1.595 → 1.567 | 1.679 → 1.704 |
| Residual std of 10-s window difference, dB | 0.477 → 0.475 | 0.459 → 0.457 |
| Output sample peak, dBFS | -1.000 | -1.000 |

### What remains

- The overall level offset was removed on 2026-11-28 (D-0004); gated level is now within 0.04 dB of the reference on both recordings.
- Gate threshold and timing, and the release behavior of the reduction stage, are still approximations.
- The evidence is two real recordings, both from the same kind of session.
- One listener (the owner) has done one blind A/B test, described below. The other figures are measurements, not quality judgments.

### Blind listening test (2026-11-28)

The owner compared Levelator 3.0.5 with the current LevelTrim on 10 clips of 20 seconds, six from recording 1 and four from recording 2. The clips were chosen by measurement: the two spans that were 4-5 dB off before the fix, the passages where the engines still differed most, the largest source loudness jumps, and ordinary passages. A and B were shuffled per clip, the clips were cut straight from the outputs with no gain change, and the page did not show why each clip was chosen. Result: the owner heard no difference on any clip. This is one listener, on headphones, with two recordings of the same kind of session.

### Next implementation work

Calibrate the gate threshold and timing, and the reduction-stage release, and repeat the comparison on additional recordings. Broader listening comparisons (more listeners, other microphones and rooms) are still needed before any compatibility claim. Changing only the overall output gain would not address the gate and release differences.
