#!/usr/bin/env python3
"""Generate probe recordings that show how Levelator treats a much quieter speaker.

Writes 48 kHz mono 24-bit WAV files into Fixtures/LevelatorProbe/inputs/.
Standard library only; output is deterministic.

  P1_sine_quiet_then_loud.wav   The exact signal of the unit test
                                quietAndLoudSpeechLikeSectionsBecomeMoreConsistent:
                                8 s of 180 Hz sine at 0.02, 2 s silence, 8 s at 0.3.
  P2_speechlike_gap24dB.wav     Speech-like bursts with pauses: 45 s quiet speaker,
                                45 s loud speaker, 45 s quiet speaker. The quiet
                                speaker is 23.5 dB below the loud one.
  P3_speechlike_gap15dB.wav     Same layout with a 15 dB gap.
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 48000
OUT = Path(__file__).resolve().parent.parent / "LevelatorProbe" / "inputs"


def write_wav(path, samples):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(3)
        w.setframerate(RATE)
        frames = bytearray()
        for s in samples:
            v = max(-8388608, min(8388607, int(round(s * 8388607))))
            frames += struct.pack("<i", v)[:3]
        w.writeframes(bytes(frames))


def sine_probe():
    out = []
    for n in range(18 * RATE):
        t = n / RATE
        gain = 0.02 if t < 8 else 0.0 if t < 10 else 0.3
        out.append(gain * math.sin(2 * math.pi * 180 * t))
    return out


def speaker(seconds, rms_target, f0, rng):
    """Harmonic 'voice' with syllable bursts and phrase pauses, scaled so its
    voiced (non-pause) RMS equals rms_target."""
    total = int(seconds * RATE)
    env = [0.0] * total
    pos = 0
    phrase_left = rng.uniform(2.0, 4.0)
    while pos < total:
        syl = rng.uniform(0.12, 0.25)
        gap = rng.uniform(0.04, 0.10)
        peak = rng.uniform(0.5, 1.0)
        n_syl = int(syl * RATE)
        for i in range(n_syl):
            if pos + i >= total:
                break
            env[pos + i] = peak * math.sin(math.pi * i / n_syl) ** 0.5
        pos += n_syl + int(gap * RATE)
        phrase_left -= syl + gap
        if phrase_left <= 0:
            pos += int(rng.uniform(0.4, 0.9) * RATE)
            phrase_left = rng.uniform(2.0, 4.0)
    phase = 0.0
    raw = []
    for n in range(total):
        f = f0 * (1 + 0.03 * math.sin(2 * math.pi * 0.7 * n / RATE))
        phase += 2 * math.pi * f / RATE
        v = sum(math.sin(h * phase) / h for h in range(1, 9))
        raw.append(env[n] * v)
    voiced = [x for x, e in zip(raw, env) if e > 0]
    rms = math.sqrt(sum(x * x for x in voiced) / len(voiced))
    return [x * rms_target / rms for x in raw]


def speech_probe(gap_db, seed):
    rng = random.Random(seed)
    loud = 0.3 / math.sqrt(2)                  # same RMS as the 0.3 sine
    quiet = loud * 10 ** (-gap_db / 20)
    silence = [0.0] * RATE
    return (speaker(45, quiet, 110, rng) + silence + speaker(45, loud, 180, rng)
            + silence + speaker(45, quiet, 110, rng))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    write_wav(OUT / "P1_sine_quiet_then_loud.wav", sine_probe())
    write_wav(OUT / "P2_speechlike_gap24dB.wav", speech_probe(23.5, 1))
    write_wav(OUT / "P3_speechlike_gap15dB.wav", speech_probe(15.0, 2))
    for p in sorted(OUT.glob("*.wav")):
        print(p.name, p.stat().st_size)


if __name__ == "__main__":
    main()
