# Audio format support on this Mac

## Application verification — 2026-11-27

The Swift engine's integration tests now encode and reopen 24-bit WAV, AIFF, Apple Lossless/M4A, and FLAC with AVAudioFile, checking frame count, channel count, sample rate, actual codec ID, and sample peaks. Each exported file is also processed again as input. A separate test decodes a native AAC/M4A input to WAV. These are short synthetic recordings; MP3, Opus, damaged files, metadata, and multi-stream containers have not been verified by the app's current tests.

## Earlier environment probe

Tested 2026-11-16 on macOS 27.0.1 (Swift 6.4.2). Method: made a 2-second stereo
44.1 kHz test tone, converted it with `afconvert` (encode test) and opened the
results with `AVAudioFile` (decode test). MP3 and Opus files for the decode
test came from FFmpeg. Short synthetic tone only: this shows the format opens,
not that every real-world file will.

On 2026-11-28 the app's engine processed two real MP3 files in both modes. One was 56 minutes, stereo, 44.1 kHz, 62 kbps; the other 31 minutes, stereo, 48 kHz, 320 kbps. Both outputs kept the sample rate and exactly the decoded frame count. The encoder's priming and padding (576 + 1,262 frames on the first file) are skipped by the decoder, as they should be. See Validation.md.

| Format | Decode (AVAudioFile) | Encode (afconvert) | Notes |
|---|---|---|---|
| WAV 16-bit | Yes | Yes | |
| WAV 24-bit | Yes | Yes | |
| WAV 32-bit float | Yes | Yes | |
| AIFF 16-bit | Yes | Yes | |
| CAF (ALAC) | Yes | Yes | |
| M4A, AAC | Yes | Yes | Lossy |
| M4A, ALAC | Yes | Yes | Lossless |
| FLAC | Yes | Yes | |
| MP3 | Yes | **No** | Decode only |
| Opus | Yes | **No** | Decode only |

Consequences:

- Lossless WAV/AIFF output is available for every input, so the default
  "write WAV" policy works everywhere tested.
- MP3 output is not possible with Apple's tools, so "keep the original format"
  cannot apply to MP3 or Opus inputs.
- FLAC and ALAC could be offered as lossless outputs.
- Not tested: metadata and artwork carry-over, files with several streams,
  very long files, damaged files.
