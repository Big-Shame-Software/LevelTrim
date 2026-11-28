#!/usr/bin/env python3
"""Generate a speech-like test recording for "Level and truncate silence".

Usage: python3 -I make_truncate_sample.py <output folder>

Writes truncate_sample.wav (48 kHz, stereo, 24-bit, about 2 minutes) and
truncate_sample.json, which lists every segment with its start and end time
in seconds. Standard library only; the output is deterministic.

The file has a loud and a quiet (12 dB down) speaker, pauses on both sides of
the 0.9 s truncation threshold, a long silence, a short cough inside a long
pause, a quiet room-noise floor, and silence at the beginning and end.
"""
import json
import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 48000
NOISE = 10 ** (-66 / 20)          # room-noise floor, about -66 dBFS RMS
LOUD = 0.3 / math.sqrt(2)
QUIET = LOUD * 10 ** (-12 / 20)


def speech(seconds, rms, f0, rng):
    """Harmonic voice with syllables and short in-phrase gaps (< 0.15 s)."""
    total = int(seconds * RATE)
    env = [0.0] * total
    pos = 0
    while pos < total:
        n = int(rng.uniform(0.12, 0.25) * RATE)
        peak = rng.uniform(0.5, 1.0)
        for i in range(min(n, total - pos)):
            env[pos + i] = peak * math.sin(math.pi * i / n) ** 0.5
        pos += n + int(rng.uniform(0.04, 0.12) * RATE)
    phase, out = 0.0, []
    for n in range(total):
        phase += 2 * math.pi * f0 * (1 + 0.03 * math.sin(2 * math.pi * 0.7 * n / RATE)) / RATE
        out.append(env[n] * sum(math.sin(h * phase) / h for h in range(1, 9)))
    voiced = [x for x, e in zip(out, env) if e > 0]
    scale = rms / math.sqrt(sum(x * x for x in voiced) / len(voiced))
    return [x * scale for x in out]


def cough(rng):
    """0.15 s noise burst with a fast decay, about -10 dBFS peak."""
    n = int(0.15 * RATE)
    return [0.3 * math.exp(-i / (0.04 * RATE)) * rng.uniform(-1, 1) for i in range(n)]


def main():
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261128)
    plan = [("silence", 2.0, None)]
    for who, rms, f0 in (("loud speaker", LOUD, 180), ("quiet speaker", QUIET, 115)):
        for pause in (0.3, 0.6, 0.85, 0.95, 1.5, 3.0):
            plan.append((who, rng.uniform(3.0, 5.0), (rms, f0)))
            plan.append(("pause", pause, None))
    plan += [("loud speaker", 4.0, (LOUD, 180)), ("silence", 8.0, None),
             ("quiet speaker", 4.0, (QUIET, 115)), ("pause", 1.2, None), ("cough", 0.15, None),
             ("pause", 1.2, None), ("loud speaker", 4.0, (LOUD, 180)), ("silence", 4.0, None)]
    mono, segments, t = [], [], 0.0
    for kind, seconds, voice in plan:
        if voice:
            samples = speech(seconds, voice[0], voice[1], rng)
        elif kind == "cough":
            samples = cough(rng)
        else:
            samples = [0.0] * int(round(seconds * RATE))
        segments.append({"kind": kind, "start": round(t, 4), "end": round(t + len(samples) / RATE, 4)})
        t += len(samples) / RATE
        mono += samples
    frames = bytearray()
    for s in mono:
        for _ in range(2):
            v = s + rng.gauss(0, NOISE)
            v = max(-8388608, min(8388607, int(round(v * 8388607))))
            frames += struct.pack("<i", v)[:3]
    with wave.open(str(out_dir / "truncate_sample.wav"), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(3)
        w.setframerate(RATE)
        w.writeframes(bytes(frames))
    (out_dir / "truncate_sample.json").write_text(json.dumps(
        {"sampleRate": RATE, "seconds": round(t, 4), "segments": segments}, indent=1))
    print(f"wrote {out_dir / 'truncate_sample.wav'} ({t:.2f} s, {len(segments)} segments)")


if __name__ == "__main__":
    main()
