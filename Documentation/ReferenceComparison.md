# First real-recording comparison — 2026-11-27

> **Pre-change record.** This document describes the engine as it was before the 2026-11-27 leveling change. Its figures are historical. For the results after the change, see [After the 2026-11-27 leveling change](HistoricalEngineComparison.md#after-the-2026-11-27-leveling-change).

The historical executable has now also processed the exact original AIFF successfully. See [Historical engine execution and three-way comparison](HistoricalEngineComparison.md). Its output closely matches Mac Levelator 3.0.5 overall; LevelTrim's local-leveling gap remains against both versions.

## Updated comparison: matched AIFF input (z suffix)

This is the preferred comparison, supplied later on 2026-11-27. The owner generated LevelTrim's matched-AIFF output from the matched AIFF source, using the AIFF input used for Levelator. It removes the differing AAC priming interpretation from the first comparison below.

The z input's measured duration, peak, whole-file RMS, and gated RMS match the earlier original AIFF measurements. Both processed outputs now contain exactly **163,301,376 frames**, stereo 48 kHz, 24-bit PCM: **3,402.112 seconds**. Alignment is **zero frames**. First-120-second waveform correlation is 0.969 at zero offset and approximately 0.004 at 2,112 frames. Full aligned correlation is 0.966.

| Measurement | Levelator reference | LevelTrim z output |
|---|---:|---:|
| Sample peak | -1.000 dBFS | -1.000 dBFS |
| Whole-file RMS | -23.421 dBFS | -23.873 dBFS |
| Gated RMS estimate | -18.062 dBFS | -18.512 dBFS |
| Active one-second RMS 10th percentile | -21.38 dBFS | -22.85 dBFS |
| Active one-second RMS median | -18.04 dBFS | -19.35 dBFS |
| Active one-second RMS 90th percentile | -15.75 dBFS | -15.52 dBFS |
| Active one-second 10th–90th spread | 5.63 dB | 7.33 dB |
| Full-scale/clipped samples | 0 | 0 |

Methods are the same independent measurement methods described below, now with no timing offset. On jointly active 50 ms bins the median LevelTrim-minus-Levelator difference is -0.91 dB; median absolute difference 1.65 dB; 90th-percentile absolute difference 3.87 dB. In the 08:00–08:10 span, the median active-bin difference is -4.67 dB. At 26:40–26:50 it is -4.30 dB. Both files use the same timestamps for these spans.

This confirms that Just level preserves the full AIFF timeline and the observed local-leveling difference persists with matched input. LevelTrim's active-window spread is approximately 1.70 dB wider, and its gated speech estimate is approximately 0.45 dB lower. The earlier M4A-derived comparison is retained as historical context, not the primary calibration target. No source recordings were changed.

## Earlier comparison: AAC-derived LevelTrim output

### Files and scope

Read-only analysis of the owner's matching recording in a local folder outside the repository:

- Levelator reference: the Levelator 3.0.5 output (AIFF).
- LevelTrim result: LevelTrim's earlier AAC-derived WAV output.
- The original AIFF and AAC/M4A of the same recording were inspected for timing context.

The recordings were not modified, copied into the repository, or uploaded. Metrics were computed locally using AVAudioFile and Accelerate; source/container metadata was inspected with afinfo and ffprobe. No listening-quality judgment or transcription was performed.

## Timing and alignment

Both results are stereo, 48 kHz, 24-bit PCM. Levelator has 163,301,376 frames (3,402.112 seconds); LevelTrim has 163,299,264 frames (3,402.068 seconds).

The original AAC/M4A packet table reports 163,299,264 valid frames plus 2,112 priming frames. The original AIFF and Levelator AIFF include 163,301,376 frames. After skipping 2,112 frames (44 ms) at the beginning of the Levelator reference, its entire remaining duration matches the LevelTrim output.

Waveform correlation confirms this alignment: across the first 120 seconds correlation is approximately 0.004 at zero offset and 0.948 at a 2,112-frame offset. Full-recording aligned correlation is 0.963. The duration difference is therefore consistent with AAC priming handling in the input conversion chain, not evidence that Just level removed a pause.

## Whole-file measurements

| Measurement | Original AIFF | Levelator AIFF | LevelTrim WAV |
|---|---:|---:|---:|
| Sample peak, dBFS | -2.784 | -1.000 | -1.000 |
| Whole-file RMS, dBFS | -25.560 | -23.421 | -23.858 |
| Gated RMS estimate, dBFS | -20.046 | -18.062 | -18.493 |
| Full-scale/clipped samples | 0 | 0 | 0 |

Gated RMS here excludes 50 ms bins whose louder-channel RMS does not exceed -44 dBFS, and computes aggregate stereo energy over retained bins. It is an independent measurement, not a reproduction of Levelator's proprietary final loudness calculation. Whole-file values include silence; individual file gating masks differ slightly with gain. Peak equality does not establish matching local dynamics.

## Local consistency, aligned timeline

Using matching one-second windows, retaining windows with at least 0.5 seconds of jointly active 50 ms bins (both outputs above -40 dBFS), and measuring energy over those shared active bins:

| Active-window RMS statistic | Levelator | LevelTrim |
|---|---:|---:|
| 10th percentile | -21.37 dBFS | -23.17 dBFS |
| Median | -18.11 dBFS | -19.32 dBFS |
| 90th percentile | -15.69 dBFS | -15.34 dBFS |
| 10th–90th percentile spread | 5.68 dB | 7.83 dB |

LevelTrim retains approximately 2.15 dB more spread on this metric. This supports improving its local leveling, although flatter speech is not automatically better sounding.

Across jointly active 50 ms bins (both outputs above -35 dBFS), LevelTrim minus Levelator has median -1.04 dB, median absolute difference 1.70 dB, and 90th-percentile absolute difference 4.11 dB.

Example ten-second spans on the aligned LevelTrim timeline, using median differences over jointly active bins:

| Span | LevelTrim relative to Levelator |
|---|---:|
| 01:00–01:10 | -4.30 dB |
| 05:30–05:40 | +3.91 dB |
| 08:00–08:10 | -4.56 dB |
| 26:40–26:50 | -4.08 dB |

For listening against the original Levelator file, add 44 ms to those timestamps. These are examples of different gain decisions, not proof of defects in every individual passage.

## Implication

The initial implementation reaches the intended sample-peak ceiling and roughly the overall speech-level target. It does not yet duplicate Levelator's local leveling. An overall gain increase cannot resolve passages that are already louder while other passages are quieter. Calibration should focus on region selection, speech/noise exclusion, gain smoothing, and the interactions between local and final normalization stages.

Use this recording as a real reference case alongside synthetic tests and additional recordings. Do not claim sample-exact compatibility or optimize only for one file's average RMS.
