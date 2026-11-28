"""Measure loudness levels of a processed file against its source.

Usage:
    python3 -I measure_probe.py <input.wav> <processed file>

<input.wav> is the source recording; <processed file> is the leveled output
(WAV, or any format afconvert can read, which is converted to a temporary WAV).
The two files must have the same length and sample rate.

Prints the voiced RMS level (dB) of the processed file in each section, plus the
loud-minus-quiet gap. Only 2400-frame blocks where the input's RMS exceeds 1e-4
count as voiced. Sections are 0-8 s and 10-18 s for inputs under 20 s, otherwise
0-45 s, 46-91 s and 92-137 s, matching Fixtures/LevelatorProbe.

Standard library only.
"""
import sys, wave, struct, math, subprocess, os, tempfile
def load(p):
    if not p.endswith(".wav"):
        t = tempfile.mktemp(suffix=".wav"); subprocess.run(["afconvert","-f","WAVE","-d","LEI24",p,t],check=True); p=t
    w=wave.open(p); n=w.getnframes(); ch=w.getnchannels(); d=w.readframes(n)
    s=[struct.unpack("<i",d[i:i+3]+(b"\xff" if d[i+2]&0x80 else b"\0"))[0]/8388607 for i in range(0,len(d),3)]
    return s[::ch]
inp=load(sys.argv[1]); out=load(sys.argv[2]); B=2400
sections=[(0,8),(10,18)] if len(inp)<20*48000 else [(0,45),(46,91),(92,137)]
res=[]
for a,b in sections:
    e=c=0
    for k in range(a*48000,b*48000,B):
        xi=inp[k:k+B]
        if math.sqrt(sum(x*x for x in xi)/B)>1e-4:
            e+=sum(x*x for x in out[k:k+B]); c+=B
    res.append(10*math.log10(e/c)); 
print(" ".join(f"{a}-{b}s:{r:.1f}dB" for (a,b),r in zip(sections,res)), f"| loud-quiet gap {res[1]-res[0]:.1f} dB")
