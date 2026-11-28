# LevelTrim — current requirements

Updated 2026-11-27 from the owner's requests. This supersedes the older silence-only backlog where they conflict.

## Product

A small native macOS Swift application for spoken-word audio. Import files, process them offline, and export new uncompressed or lossless files. Originals must remain unchanged.

Two modes share exactly the same leveling implementation:

1. **Just level:** preserve the recording's duration. Signal attenuation during pauses is allowed; removing time is not.
2. **Level and truncate silence:** level first, then detect and shorten qualifying pauses in the leveled audio.

The initial default mode is Level and truncate silence, preserving the original requested workflow. The selected mode, export format, and silence settings persist.

## Silence defaults

Threshold -20 dBFS; minimum duration 0.9 seconds; retained duration 0.5 seconds; beginning, middle, and end all enabled. All channels must be below the threshold to detect silence. Cuts keep channels synchronized. Use centered removal and short blends at splices. Exact Audacity equivalence remains subject to reference tests.

Settings allow changing these values and restoring defaults. The first implementation allows -80 through -20 dBFS, positive minimum duration, retained duration between zero and the minimum, and requires at least one location. Just level ignores silence-setting validation because it does not truncate time.

## Apple-first implementation and distribution

Use SwiftUI/AppKit for the app, AVFAudio/Core Audio for decoding and encoding, and Accelerate/vDSP for sample math. Prefer Apple's supplied implementations where they serve the required behavior. Public and private Apple APIs are permitted by the owner. A private API should solve an identified problem and be isolated behind availability checks/fallbacks; using one is not a goal in itself.

This project is distributed as source for users to compile themselves. No compiled public release, App Store submission, or commercial sale is planned. Local development builds and ad hoc signing are supported. Store review, notarized public distribution, telemetry, accounts, and license activation are outside scope.

The first implementation needs no private APIs or third-party runtime. A supplied Apple compressor or global normalizer alone does not establish Levelator equivalence: local offline gain analysis remains custom Swift code, with Accelerate for numerical work.

## Formats and output safety

Accept file selection and drops without restricting extensions; attempt native decoding. The aspiration is broad audio import, but the actual initial guarantee is **formats macOS can decode through AVAudioFile**. Unsupported codecs, damaged recordings, protected files, and containers unsupported by that reader get an error. A fallback decoder remains future work rather than silently claiming support for every audio type.

Export WAV and AIFF as 24-bit PCM; Apple Lossless in M4A and FLAC as 24-bit lossless. Preserve sample rate and channel count. Internal processing uses float PCM. Conversion to 24-bit quantizes the processed signal; lossless compression does not recover detail already lost in a lossy input. No MP3/AAC export.

Write a temporary output, reopen it to validate frame count/rate/channels, then move it to a new name. Use `_leveled` or `_leveled_trimmed`, with numbered collision suffixes. Delete temporary data on failure/cancellation. Default output location is beside the original, with an alternate folder selectable.

## Current engine limits

The implemented leveler is an independent implementation, not a verified Levelator clone. Since 2026-11-27 it follows the recovered 1.0.336 region rules (quiet-bin exclusion, energy-average region levels, dynamic-programming region fit, peak-relative normalizer floor) and on one real recording measures closer to the historical output; see [HistoricalEngineComparison.md](HistoricalEngineComparison.md). It uses a native high-pass, a coarse anticipatory gate, separate peak/RMS attenuation, optimal squared-error region fitting, limited local gain adjustment, bidirectional smoothing, and peak-constrained normalization.

Differences from the researched binary include bin-based gating and release instead of the original sample-level gate/estimator; a bisection-based normalizer; and conservative boundary gains. A steady sound far below the file's mean level is not raised, as measured for Levelator 3.0.5 (D-0003). On the two recordings measured, the output's gated level is within 0.04 dB of the reference engine (D-0004). Metadata/artwork carry-over, original bit-depth preservation, and exact legacy file-edge behavior are not implemented. A level target predicted from bins is not a guarantee of exact rendered RMS.

Audio buffers and intermediate files are streamed. Analysis uses arrays proportional to duration at 20 bins/second; it does not retain the entire decoded recording in memory. Jobs are serial and cancellation is checked during analysis, curve construction, rendering, and export.

Reference-output and listening comparisons are required before claiming Levelator or Audacity compatibility. Synthetic tests check duration preservation/removal, stereo synchronization, amplitude safety, speaker consistency, supported native exports, naming collisions, and cancellation.

## Apple references

- [AVAudioFile](https://developer.apple.com/documentation/avfaudio/avaudiofile)
- [Accelerate](https://developer.apple.com/documentation/accelerate)
- [vDSP](https://developer.apple.com/documentation/accelerate/vdsp-library)
