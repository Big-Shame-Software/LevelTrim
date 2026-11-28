# Audacity Truncate Silence: behaviour reference

Reference version: Audacity 3.7.8 (the owner's installed version).
Method: read the 3.7.8 source for behaviour only. No code is copied; this
project is released under the Unlicense, so Audacity's GPL code must not be
reproduced. Everything below is described in our own words and still has to be
**verified against reference recordings** before we claim compatibility.

Status key: **Read** = taken from the source; **Open** = not yet known;
**Verified** = confirmed by a test against Audacity output (none yet).

## Settings (owner's defaults)

| Setting | Value |
|---|---|
| Threshold | -20 dB (Audacity's allowed range is -80 to -20) |
| Duration (minimum silence) | 0.9 s |
| Action | Truncate Detected Silence |
| Truncate to | 0.5 s |
| Truncate tracks independently | off |
| Remove from beginning, middle, end | all on |

## Detection (Read)

1. The threshold is converted to a linear amplitude: 10^(dB/20). At -20 dB
   that is 0.1.
2. Audio is examined in floating point, one frame at a time.
3. A frame is silent only when **every channel's** absolute value is
   **strictly less than** the threshold. A sample exactly at the threshold is
   not silent.
4. Consecutive silent frames form a run. A run counts only if its length is at
   least the minimum, converted to whole frames by truncating
   (minimum seconds x sample rate, rounded down).
5. A run still open at the end of the selection is closed there and counted if
   long enough.
6. This is a per-sample test, not an average or RMS.

## Several tracks (Read)

With "independently" off, each track is scanned and the lists of silent
regions are intersected, so only time that is silent in all tracks is
cut, and the same range is cut from every track. A stereo file kept as one
two-channel stream behaves the same way because both channels must be silent.
With "independently" on, each track is processed on its own.
Open: exactly how a two-channel track versus two mono tracks differ in the
3.7.8 loop.

## Which silences are cut (Read)

After detection, each region is classified:

- **Beginning** if it starts no later than 1 ms after the selection start.
- **End** if it finishes no earlier than 1 ms before the selection end.
- **Middle** otherwise.

A region is kept for cutting only if its matching switch is on. At least one
switch must be on. A region that is both beginning and end (an all-silent
file) is cut if either switch is on. Open: confirm this reading with an
all-silent fixture.

Regions are then skipped if shorter than the minimum minus 1 nanosecond.

## How much is removed (Read)

- Truncate action: the new length is the smaller of "truncate to" and the
  region's length. The amount cut is the region length minus that.
- Compress action (not used by the owner): new length is the minimum plus the
  excess times the compress percentage.
- If nothing would be cut, the region is left alone.

## Where the cut sits (Read)

The cut is **centred** in the silent region: it starts at
(region start + region end - cut length) / 2 and runs for the cut length. Both
ends are rounded to a sample. So a 2.8 s silence cut to 0.5 s loses its middle 2.3 s and keeps 0.25 s
at each end.

Regions are processed from the last to the first so earlier times do not shift.

## Crossfade at each cut (Read)

Audacity does not simply join the two edges. For each cut:

1. Take a window of 100 frames (fewer if the silence is shorter than that),
   starting 50 frames before the cut point.
2. Read that window from the audio before the cut and the same-length window
   from the audio just before where the cut ends.
3. Blend them linearly: the first frame is all "before", the last is almost
   all "after".
4. Remove the cut range, then write the blended window back at the start
   position.

Because the cut is centred in a silence of at least 0.9 s, the whole window
lies inside silence, so non-silent audio is untouched. The blend does change
silent samples near each splice. No dithering is applied.
Open: sample alignment of the window after removal, and what happens when the
region is at the very start or end of the file (window may reach outside the
file). Needs fixtures.

## Not applicable to us

Preview length, progress reporting, sync-locked tracks and labels are UI
details of Audacity and are not reproduced.

## Open questions to settle with fixtures

1. Sample-exact blend alignment and rounding (float to 16-bit, 24-bit, float).
2. Behaviour at file start and end with each switch on and off.
3. All-silent file.
4. Silence just under and just over 0.9 s; samples exactly at the threshold.
5. Stereo with one quiet and one loud channel.
6. Output sample format Audacity exports in (depends on the project and export
   settings, so fixtures must record them).
