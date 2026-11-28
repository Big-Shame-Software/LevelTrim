# Engine evaluation (draft, Milestone 0)

Question: write our own detector in Swift, or use FFmpeg's `silenceremove`?

Facts so far:

- FFmpeg 9.0.1 is installed here (Homebrew) and has `silenceremove` and
  `silencedetect`.
- Audacity's behaviour includes a centred cut, an all-channel strict
  threshold, switchable beginning/middle/end handling and a 100-frame blend at
  every splice (see AudacityCompatibility.md). `silenceremove` has its own
  parameters and does not describe a centred cut or this blend, so exact
  matching looks unlikely. Not yet measured.
- Native Swift removes a bundled dependency and licence question.

Current recommendation: native Swift. The comparison against FFmpeg is only
worth running if the native detector fails to match the reference recordings.

Still needed: reference recordings from the owner's Audacity 3.7.8.
