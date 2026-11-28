# LevelTrim

A small native macOS app: **Just level**, or **Level and truncate silence**.

Drop audio files, choose an uncompressed/lossless output format, and click Process. New files are saved beside the originals unless you choose another folder. Originals are preserved. Silence settings default to -20 dB, 0.9 seconds minimum, truncated to 0.5 seconds, at the beginning, middle, and end.

## Build locally

Requires macOS 27 or later and Xcode 27 (Swift 6.4) or later. No third-party runtime dependencies.

```sh
zsh Scripts/build-app.sh
open .build/LevelTrim.app
```

Alternatively, open `Package.swift` in Xcode and run the LevelTrim executable target. Run checks with `swift test`.

This is a source-distributed project. Users build their own copy; no compiled public release or sale is planned. The build script creates and ad hoc signs a local application.

## Current support

Import uses Apple's native audio decoder. WAV, AIFF, CAF, MP3, AAC/M4A, ALAC, and FLAC support depends on the installed macOS codecs and the particular file. “Any audio type” is an eventual coverage goal, not a claim that every codec/container works today.

Export: 24-bit WAV, AIFF, FLAC, or Apple Lossless/M4A, retaining sample rate and channel count. Metadata/artwork preservation is not implemented.

**The leveler is an independent implementation. Since 2026-11-27 it follows the recovered region rules of the historical engine and measures closer to it on two real recordings, but exact Levelator and Audacity compatibility has not been verified.** The research notes distinguish traced historical behavior from implementation choices.

- [Current requirements](Documentation/ProductRequirements.md)
- [Levelator research](Documentation/LevelatorBinaryInspection.md)
- [Audacity behavior reference](Documentation/AudacityCompatibility.md)

The original project code is under the Unlicense. Downloaded reference applications/source are not covered by this project's license and must not be included as redistributable app assets. Audacity is studied for behavior; its source is not copied into the Swift implementation.
