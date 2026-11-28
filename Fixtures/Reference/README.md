# Reference recordings

`inputs/` holds 14 test files made by `Fixtures/Tools/make_fixtures.py`
(deterministic: running it again gives identical files). `manifest.json` lists
every segment in frames. Your job is to run each file through Audacity 3.7.8
and save the result, so our Swift code can be compared with it.

Nothing here is copyrighted material: all audio is generated tones, noise and
silence.

## One-time Audacity setup

1. Audacity > Settings > Quality: set **Dither** to **None** (both rows).
2. Open Truncate Silence once and set: Threshold -20, Duration 0.9, Action
   Truncate Detected Silence, Truncate to 0.5, **Truncate tracks independently
   unchecked**.

## For each run

1. File > Open the input file (File > Open, not Import into an old project;
   start a fresh window each time, so the project rate follows the file).
2. **Select all (Cmd-A).** The selection edges matter for the beginning/end
   rules, so always select the whole file.
3. Effect > Truncate Silence with the switches shown in the table, then Apply.
4. File > Export Audio > **WAV**, encoding **32-bit float PCM**. This avoids any
   rounding, so the comparison is exact.
5. Save into `audacity_output/` using the name in the table. Do not change
   the file name pattern: the tests read it.
6. Close the project without saving.

## Runs (20)

Switches: B = Remove silence from beginning, M = middle, E = end.

| Input | Switches on | Save as |
|---|---|---|
| 01_basic_mono_48k | B M E | 01_basic_mono_48k__BME.wav |
| 02_basic_stereo_48k | B M E | 02_basic_stereo_48k__BME.wav |
| 03_min_boundary_48k | B M E | 03_min_boundary_48k__BME.wav |
| 04_edges_48k | B M E | 04_edges_48k__BME.wav |
| 04_edges_48k | B only | 04_edges_48k__B.wav |
| 04_edges_48k | M only | 04_edges_48k__M.wav |
| 04_edges_48k | E only | 04_edges_48k__E.wav |
| 04_edges_48k | B and M | 04_edges_48k__BM.wav |
| 04_edges_48k | M and E | 04_edges_48k__ME.wav |
| 04_edges_48k | B and E | 04_edges_48k__BE.wav |
| 05a_all_silent_noise_48k | B M E | 05a_all_silent_noise_48k__BME.wav |
| 05b_all_silent_zero_48k | B M E | 05b_all_silent_zero_48k__BME.wav |
| 06_threshold_edge_48k | B M E | 06_threshold_edge_48k__BME.wav |
| 07_stereo_asymmetric_48k | B M E | 07_stereo_asymmetric_48k__BME.wav |
| 08_basic_mono_44k1 | B M E | 08_basic_mono_44k1__BME.wav |
| 09_short_48k | B M E | 09_short_48k__BME.wav |
| 10a_start_47frames_48k | B only | 10a_start_47frames_48k__B.wav |
| 10b_start_49frames_48k | B only | 10b_start_49frames_48k__B.wav |
| 10c_end_47frames_48k | E only | 10c_end_47frames_48k__E.wav |
| 10d_end_49frames_48k | E only | 10d_end_49frames_48k__E.wav |

If Audacity refuses a run or shows a message (for example "at least one
location option must be selected"), write down which file and what it said in
`audacity_output/NOTES.txt`. That is useful information too.

## What each file tests

| File | Tests |
|---|---|
| 01, 02 | The worked example from the proposal, mono and stereo. Silences of 0.3, 2.8 and 1.4 s. |
| 03 | Silences of 43,199, 43,200 and 43,201 frames (the 0.9 s limit is 43,200 at 48 kHz), plus 480 frames either side. |
| 04 | Silence at start, middle and end, with every switch combination. |
| 05a, 05b | A file that is entirely silence (room tone, then digital zero). |
| 06 | Quiet sections at sample magnitude 3276, 3277 and 3200. The -20 dB threshold is 3276.8, so 3277 should not count as silent. |
| 07 | Stereo where only one channel is loud at a time. |
| 08 | A 44.1 kHz file. |
| 09 | A very short file with one 1.2 s silence. |
| 10a to 10d | Whether a silence that starts (or ends) 47 or 49 frames from the file edge counts as "beginning" or "end". The tolerance appears to be 1 ms, which is 48 frames. |
