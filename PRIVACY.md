# LevelTrim privacy

LevelTrim contains no networking code, analytics or accounts. It sends nothing to Big Shame Software or anyone else. All processing happens on your Mac, using Apple's frameworks.

## What it reads

- The audio files you drop on the window, add with **Add files…**, or open with LevelTrim.

Your original files are never changed.

## What it writes

- A new audio file for each original, beside it or in a folder you choose, named `<original>_leveled` or `<original>_leveled_trimmed`. Metadata and artwork from the original are not copied into it.
- Temporary files: a working folder in your Mac's temporary folder, and a hidden `.LevelTrim-…` file beside the destination while the new file is being written. Both are removed when the file finishes, fails or is canceled. A crash or forced quit can leave them behind; they are safe to delete when LevelTrim isn't running.

## What it remembers

Stored in the app's preferences on your Mac: your processing mode, export format and silence settings. **Restore defaults** in Settings resets the silence settings. The output folder you choose is not remembered after you quit.
