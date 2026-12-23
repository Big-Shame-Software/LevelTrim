<p align="center"><img src=".github/big-shame-logo.png" alt="Big Shame Software" width="360"></p>

# LevelTrim: Even Out a Recording and Shorten Its Pauses

<p><img src=".github/icon-512.png" alt="" width="96" align="right"></p>

*Filed under: Music and Audio Production*

LevelTrim is a native macOS app that evens out the loudness of a spoken-word recording and, if you ask, shortens its long pauses, entirely on your Mac.

LevelTrim is inspired by The Levelator, a free tool that made conversations sound even until it was discontinued. Audacity's Truncate Silence handles the pauses. We wanted both in one window, which turned out to be much easier to want than to build. It's an early version, published as source only with no prebuilt download, so you'll need macOS 27 and Xcode 27 to build it.

<p align="center"><img src=".github/screenshot-main.png" alt="The LevelTrim window: a pixel record above Drop audio here, the Processing picker, the Export picker, Add files and Process buttons" width="640"></p>

## What it does

- Offers two modes in the **Processing** picker: **Just level**, which keeps the recording's length, and **Level and truncate silence**, which levels first and then shortens qualifying pauses. The second is the default.
- Opens audio by drag and drop, **Add files…**, or Open With. Files are decoded by macOS (through AVAudioFile), so what opens depends on the codecs installed on your Mac. WAV, AIFF, CAF, MP3, AAC/M4A, Apple Lossless and FLAC have been checked; see the notes below for how far.
- Exports 24-bit **WAV**, **AIFF**, **Apple Lossless** (M4A) or **FLAC**, chosen in the **Export** picker. Sample rate and channel count are kept. There is no MP3 or AAC export.
- Saves a new file next to the original, or in a folder you choose. The name is the original's name plus `_leveled` (**Just level**) or `_leveled_trimmed` (**Level and truncate silence**), with a number added if that name is already taken.
- Truncates silence in a way that behaves like Audacity's Truncate Silence. The settings are **Threshold (dB)** (default −20, allowed −80 to −20), **Minimum silence (seconds)** (default 0.9), **Truncate to (seconds)** (default 0.5), and switches for **Beginning**, **Middle** and **End** (all on by default). A stretch counts as silent only when every channel is below the threshold, so stereo stays in sync. **Restore defaults** resets them.
- Remembers your mode, export format and silence settings.
- Queues several files and processes them one after another. Files you add during a run join the end of the queue and use the settings the run started with. **Cancel** stops the run and leaves no partial file behind.
- Checks each exported file by reopening it and comparing its length, sample rate and channel count before keeping it.

## What it doesn't do yet

- Its leveling is our own and won't match the Levelator's sample for sample. On two real 57-minute conversation recordings it measured close: the waveform correlation is about 0.99, and the overall level is within 0.04 dB. Its noise gate and its reduction of loud passages are still approximations of the original's. One listener took one blind test, on 10 clips of 20 seconds from those two recordings, and heard no difference between LevelTrim and Levelator 3.0.5. Two recordings of the same kind of session and one pair of ears don't prove it will match on yours.
- The truncation threshold is an amplitude threshold, so it can't tell a quiet word ending from silence. In testing, a quiet speaker's 0.85 second pause was cut because the ends of their words fell below −20 dB, which made the measured silence 0.94 seconds. Audacity does the same at that threshold. Lower the **Threshold (dB)** in Settings if you want those pauses kept.
- Truncation was compared with Levelator followed by Audacity 3.7.8 on one synthetic speech sample and one 3-minute excerpt of a real recording. The same pauses were cut (12 of 12 and 40 of 40), and pause edges differed by a median of 0 ms and at most 24 ms. Output lengths differed by under 60 ms. It hasn't been compared beyond that.
- Metadata and artwork are not carried over to the new file. Output is always 24-bit, whatever the original's bit depth.
- It has no presets, no Shortcuts support and no command-line tool. Files go through one at a time. (Developers: a comparison harness lives in `Scripts/LevelCompare`; it isn't part of the app.)
- Formats were mostly checked with short synthetic files in the automated tests. Two real MP3 files (56 minutes, stereo 44.1 kHz, 62 kbps; 31 minutes, stereo 48 kHz, 320 kbps) were tested on 2026-11-28. Both decoded and processed in both modes. The output kept the sample rate and the exact decoded length (the encoder's padding is skipped). Each took about 4 to 7 seconds, with about 26 MB of peak memory. Opus, damaged files, files with several audio streams, and unusual codec, sample-rate and channel-count combinations haven't been tested. Mono and stereo are the channel counts the tests cover; other counts are untested.
- Drag and drop, opening from the Dock, and **Show** (reveal in Finder) have had only light checks by hand.
- It has been built and tested on Apple silicon only, on a limited range of macOS 27 releases.
- Your original files are never changed. The only new files are the outputs. If processing fails or is canceled, the temporary output is deleted.

## Use

1. Open LevelTrim and pick **Just level** or **Level and truncate silence** in the **Processing** picker.
2. Drop audio files on the window, or click **Add files…**.
3. Pick a format in the **Export** picker.
4. Optionally click the button beside it (it reads **Beside original** by default) to choose a folder for the new files.
5. For **Level and truncate silence**, open Settings (the gear icon, or Command-comma) to change the silence settings.
6. Click **Process**.
7. When a file finishes, its row shows the length before and after. Click **Show** to see the new file in Finder.

## Requirements

- macOS 27 or later
- Xcode 27 or later (Swift 6.4)
- Built and tested on Apple silicon

## Build

```bash
./Scripts/build-app.sh
```

```bash
open .build/LevelTrim.app
```

You can also open `Package.swift` in Xcode and run the LevelTrim target. To run the tests:

```bash
swift test
```

The app is signed ad hoc, so no Apple developer account is needed. No prebuilt binaries are published.

## Versioning

LevelTrim uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## How to help

Please open an issue on this repository. The most useful report is a recording where LevelTrim's leveling sounds clearly different from Levelator's: tell us the time stamp, the settings you used, and your macOS version. If a file fails, say its format and paste the message shown under its name. We don't take pull requests, so an issue is the way in.

Giving money is optional and unlocks nothing. If you'd like to anyway, the Bitcoin address is under **Support** on the [Big Shame Software profile](https://github.com/Big-Shame-Software).

## Credits and thanks

- The leveling is an independent Swift implementation, informed by study of The Levelator, a free tool by The Conversations Network that has been discontinued, and by measuring its output. No Levelator code is included.
- Silence truncation behaves like Audacity's Truncate Silence. We read how Audacity behaves and described it in our own words, then wrote our own code. No Audacity code is included.
- No third-party code or dependencies. LevelTrim uses Apple's AVFAudio, Accelerate and SwiftUI.
- LevelTrim was written mostly with Claude. We consulted ChatGPT for some of it, occasionally used Gemini or an on-device Qwen model, and never used Grok.

## Licence

N©! Big Shame Software 2026. Public domain, via [the Unlicense](LICENSE).

a Big Shame Software app
