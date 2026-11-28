#!/usr/bin/env python3
"""Generate deterministic test recordings for the Audacity comparison.

Standard library only. Run:  python3 Fixtures/Tools/make_fixtures.py
Writes 16-bit PCM WAV files to Fixtures/Reference/inputs/ and a manifest.json
describing each segment in frames (the ground truth for the tests).
"""
import json, math, struct, wave, os, sys

OUT = os.path.join(os.path.dirname(__file__), "..", "Reference", "inputs")
os.makedirs(OUT, exist_ok=True)

TONE_AMP = 16000      # loud, far above -20 dB (3277)
NOISE_AMP = 200       # room-tone-like floor, about -44 dB

class Lcg:
    """Tiny seeded generator so the files are identical on every run."""
    def __init__(self, seed): self.s = seed & 0xFFFFFFFF
    def next(self):
        self.s = (1664525 * self.s + 1013904223) & 0xFFFFFFFF
        return self.s

def tone(n, rate, phase0, amp=TONE_AMP, hz=440.0):
    return [int(round(amp * math.sin(2 * math.pi * hz * (phase0 + i) / rate))) for i in range(n)]

def noise(n, rng, amp=NOISE_AMP):
    return [((rng.next() >> 8) % (2 * amp + 1)) - amp for _ in range(n)]

def zeros(n): return [0] * n

def level(n, v):
    """Alternating +v / -v: constant magnitude, so the threshold test is exact."""
    return [v if i % 2 == 0 else -v for i in range(n)]

def write(name, rate, channels, chan_data, segments):
    path = os.path.join(OUT, name)
    n = len(chan_data[0])
    with wave.open(path, "wb") as w:
        w.setnchannels(channels); w.setsampwidth(2); w.setframerate(rate)
        buf = bytearray()
        for i in range(n):
            for c in range(channels):
                buf += struct.pack("<h", max(-32768, min(32767, chan_data[c][i])))
        w.writeframes(bytes(buf))
    return {"file": name, "sampleRate": rate, "channels": channels, "frames": n, "segments": segments}

def build(rate, parts, channels=1, seed=1):
    """parts: list of (kind, frames[, extra]). kinds: tone, loud, noise, zero, level, toneL, toneR."""
    rng = Lcg(seed)
    chans = [[] for _ in range(channels)]
    segs, pos, ph = [], 0, 0
    for p in parts:
        kind, n = p[0], p[1]
        extra = p[2] if len(p) > 2 else None
        if kind == "tone":
            for c in range(channels):
                chans[c] += tone(n, rate, ph, amp=TONE_AMP if c == 0 else TONE_AMP // 2)
        elif kind == "loud":    # every sample far above the threshold, no zero crossings
            for c in range(channels): chans[c] += level(n, TONE_AMP)
        elif kind == "noise":
            for c in range(channels): chans[c] += noise(n, rng)
        elif kind == "zero":
            for c in range(channels): chans[c] += zeros(n)
        elif kind == "level":
            for c in range(channels): chans[c] += level(n, extra)
        elif kind == "toneL":   # left loud, right at noise floor
            chans[0] += tone(n, rate, ph); chans[1] += noise(n, rng)
        elif kind == "toneR":   # right loud, left at noise floor
            chans[0] += noise(n, rng); chans[1] += tone(n, rate, ph)
        else:
            raise ValueError(kind)
        segs.append({"kind": kind if extra is None else f"{kind}:{extra}", "start": pos, "frames": n})
        pos += n; ph += n
    return chans, segs

def sec(rate, s): return int(round(s * rate))

manifest = []
def add(name, rate, channels, parts, seed=1):
    chans, segs = build(rate, parts, channels, seed)
    manifest.append(write(name, rate, channels, chans, segs))

R = 48000
# 01/02: the worked example from the proposal (silence = room-tone noise floor)
ex = [("tone", sec(R,1.0)), ("noise", sec(R,0.3)), ("tone", sec(R,1.0)),
      ("noise", sec(R,2.8)), ("tone", sec(R,1.0)), ("noise", sec(R,1.4)), ("tone", sec(R,1.0))]
add("01_basic_mono_48k.wav", R, 1, ex)
add("02_basic_stereo_48k.wav", R, 2, ex)

# 03: silences of exactly 43199, 43200, 43201 frames (0.9 s x 48000 = 43200) and neighbours
m = 43200
parts = [("loud", 4800)]
for L in (m - 480, m - 1, m, m + 1, m + 480):
    parts += [("noise", L), ("loud", 4800)]
add("03_min_boundary_48k.wav", R, 1, parts)

# 04: leading, middle and trailing silence (run it once per switch combination)
add("04_edges_48k.wav", R, 1, [("noise", sec(R,2.0)), ("loud", sec(R,1.0)),
    ("noise", sec(R,2.0)), ("loud", sec(R,1.0)), ("noise", sec(R,2.0))])

# 05: nothing but silence; one with room tone, one digital zero
add("05a_all_silent_noise_48k.wav", R, 1, [("noise", sec(R,3.0))])
add("05b_all_silent_zero_48k.wav", R, 1, [("zero", sec(R,3.0))])

# 06: threshold edge. 0.1 x 32768 = 3276.8, so 3276 is below the threshold, 3277 is not.
add("06_threshold_edge_48k.wav", R, 1, [("loud", 4800),
    ("level", sec(R,2.0), 3276), ("loud", 4800),
    ("level", sec(R,2.0), 3277), ("loud", 4800),
    ("level", sec(R,2.0), 3200), ("loud", 4800)])

# 07: stereo where only one channel is quiet at a time
add("07_stereo_asymmetric_48k.wav", R, 2, [("tone", 4800), ("noise", sec(R,2.0)),
    ("toneL", sec(R,2.0)), ("noise", sec(R,2.0)), ("toneR", sec(R,2.0)),
    ("noise", sec(R,2.0)), ("tone", 4800)])

# 08: another sample rate
R2 = 44100
add("08_basic_mono_44k1.wav", R2, 1, [("tone", sec(R2,1.0)), ("noise", sec(R2,1.0)),
    ("tone", sec(R2,1.0)), ("noise", sec(R2,3.0)), ("tone", sec(R2,1.0))])

# 09: very short file with one silence
add("09_short_48k.wav", R, 1, [("tone", 4800), ("noise", sec(R,1.2)), ("tone", 4800)])

# 10: how close to the file edge counts as "beginning" or "end".
# Audacity's tolerance is 1 ms = 48 frames at 48 kHz. 47 frames is inside it, 49 outside.
for tag, k in (("a", 47), ("b", 49)):
    add(f"10{tag}_start_{k}frames_48k.wav", R, 1, [("loud", k), ("noise", sec(R,2.0)), ("loud", 4800)])
for tag, k in (("c", 47), ("d", 49)):
    add(f"10{tag}_end_{k}frames_48k.wav", R, 1, [("loud", 4800), ("noise", sec(R,2.0)), ("loud", k)])

with open(os.path.join(OUT, "..", "manifest.json"), "w") as f:
    json.dump({"generator": "Fixtures/Tools/make_fixtures.py", "files": manifest}, f, indent=2)
print(f"wrote {len(manifest)} files to {os.path.normpath(OUT)}")
