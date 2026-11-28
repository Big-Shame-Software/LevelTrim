# Changelog

All notable changes to LevelTrim are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and LevelTrim uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.1] - 2026-11-28

Found while taking a screenshot for the announcement, which is at least an efficient use of an announcement.

### Fixed
- Opening several files at once with Finder's Open With now adds all of them to the queue. Before, only the first was added.
- Files dropped, added or opened while LevelTrim is processing now join the end of the queue and are processed in the same run, with the settings the run started with. Before, they were silently ignored. **Add files…** stays available during a run.

### Known issues
- The known issues listed for 0.1.0 still apply.

## [0.1.0] - 2026-11-28

The first version we're willing to show anyone, source only. The list of known issues is there so you don't have to find the rest yourself.

### Added
- Two processing modes: **Just level**, which keeps the recording's length, and **Level and truncate silence**, which levels first and then shortens long pauses.
- Leveling of spoken-word recordings, measured against Levelator on two real 57-minute recordings.
- Silence truncation that behaves like Audacity's Truncate Silence, with settings for threshold, minimum silence, truncate-to length, and beginning, middle and end. Defaults are −20 dB, 0.9 seconds and 0.5 seconds, all three locations on.
- Export as 24-bit WAV, AIFF, Apple Lossless (M4A) or FLAC, keeping the sample rate and channel count.
- Import of any audio file macOS can decode, by drag and drop, **Add files…** or Open With. MP3 files of 56 and 31 minutes have been processed in both modes.
- Output saved beside the original or in a chosen folder, as a new file named `_leveled` or `_leveled_trimmed`. Originals are never changed.
- A queue for several files, a progress bar and **Cancel**.
- An app icon with light, dark and tinted appearances, and an About window.

### Known issues
- Leveling is our own and has been compared with the Levelator on only two recordings and in one blind listening test with one listener.
- The silence threshold is an amplitude threshold, so a quiet speaker's word endings below −20 dB can make a pause of about 0.85 seconds count as long. Lower the threshold to keep those pauses.
- Metadata and artwork are not copied to the new file.
- No presets, Shortcuts support or command-line tool. Files are processed one at a time.
- Mono and stereo are the only channel counts covered by tests. Opus, damaged files and files with several audio streams are untested.
- Drag and drop, opening from the Dock and **Show** in Finder have had only light checks.
- Built and tested on Apple silicon only.
