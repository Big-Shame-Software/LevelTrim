# Level comparison harness

Measures how closely a LevelTrim leveling run matches a reference output
(for example, the output of an earlier engine version) on the same source recording.

## Files

- `compare.sh` - the entry point. Builds `LevelRunner`, compiles `compare.swift`,
  runs LevelRunner on the source, then compares source, reference and new output.
- `compare.swift` - the comparison tool (`compare <SRC> <REF> <CANDIDATE>`). Prints the metrics below.
- `LevelRunner/` - a small Swift package that depends on the repo package by relative path.
  It runs `AudioProcessor` in Just level mode with AIFF output and prints
  `output: <path> seconds: <t> pauses: <n>`. Pass `trim` as a third argument for Level and truncate silence with default settings.
- `measure_probe.py` - standard-library Python. Prints voiced RMS per section and the
  loud-quiet gap for one input/output pair, using the sections from `Fixtures/LevelatorProbe`.

## Commands

```sh
Scripts/LevelCompare/compare.sh <source audio> <reference output> [work dir]
python3 -I Scripts/LevelCompare/measure_probe.py <input.wav> <processed file>
```

`compare.sh` writes `<work dir>/out` (the LevelRunner output), `<work dir>/compare`
(the binary) and `<work dir>/results.txt`. If no work dir is given, it uses a new
`mktemp -d` directory. The script prints the work dir path at the end. Only
`<work dir>/out` is cleared between runs.

## Metrics (compare.swift)

- `corr` - correlation of the reference and candidate samples over the whole file.
- `median d` - median of (candidate - reference) in dB per 50 ms bin, over bins where both are above -35 dB.
- `median |d|` - median of the absolute per-bin difference in dB, over the same bins.
- `p90 |d|` - 90th percentile of the absolute per-bin difference in dB.
- `fraction within 1 dB` - share of those bins with |d| <= 1.0 dB.
- `gated level` - RMS level in dB of the reference and candidate, over bins above -44 dB.
- `window std / slope / residual` - over full 10 s windows with at least 60 active bins:
  the spread of each file's window levels, the least-squares slope of reference and
  candidate window levels against the source, and the spread of their difference.
- `spans` - median per-bin difference in two fixed time ranges, 480-490 s and 1600-1610 s.
  These are specific to the owner's reference recording and must be changed for other recordings.

## Requirements

- The source, reference and output must have the same frame count, sample rate and channel count.
  `compare` refuses mismatched files.
- Recordings are never written to. The tools only open them for reading.

The runner package refers to the repository as package `LevelTrim`, which SwiftPM takes from the checkout folder name. If your checkout folder has a different name, change `package: "LevelTrim"` in `LevelRunner/Package.swift` to match.
