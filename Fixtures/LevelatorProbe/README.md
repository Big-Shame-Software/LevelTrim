# Levelator quiet-speaker probes

Inputs made by `Fixtures/Tools/make_levelator_probes.py` (deterministic, standard library only). They show how Levelator treats a speaker who is much quieter than the rest of the file, which decides how LevelTrim's quiet-bin rule should behave (DECISIONS.md, D-0003).

| File | Content |
|---|---|
| `P1_sine_quiet_then_loud.wav` | Same signal as the unit test `quietAndLoudSpeechLikeSectionsBecomeMoreConsistent`: 8 s of 180 Hz at 0.02, 2 s of silence, 8 s at 0.3 (23.5 dB apart). |
| `P2_speechlike_gap24dB.wav` | Speech-like bursts with pauses: 45 s quiet, 45 s loud, 45 s quiet; 23.5 dB apart. |
| `P3_speechlike_gap15dB.wav` | Same layout, 15 dB apart. |

`levelator_output/` holds Levelator 3.0.5's outputs (its own `-leveled` names), produced by the owner on 2026-11-27. Results are in DECISIONS.md, D-0003.
