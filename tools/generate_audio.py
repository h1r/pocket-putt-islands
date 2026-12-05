"""
Synthesizes crisp, playful toy-like .wav SFX for Pocket Putt Islands.
Uses only Python stdlib (math, wave, struct, random) so it runs in Blender's Python or system Python.
"""

import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "audio"
OUT_DIR.mkdir(parents=True, exist_ok=True)
SR = 44100


def write_wav(filename, samples):
    path = OUT_DIR / filename
    with wave.open(str(path), "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        clamped = [max(-1.0, min(1.0, s)) for s in samples]
        data = struct.pack("<" + "h" * len(clamped), *[int(s * 32767) for s in clamped])
        wf.writeframes(data)


def synth_putt():
    # Warm wooden golf-club tok
    dur = 0.16
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 36.0)
        freq = 280.0 * math.exp(-t * 14.0) + 120.0
        tone = math.sin(2 * math.pi * freq * t) * 0.7 + math.sin(2 * math.pi * freq * 2.3 * t) * 0.25
        click = math.sin(2 * math.pi * 1200 * t) * math.exp(-t * 140.0) * 0.35
        out.append((tone + click) * env * 0.85)
    write_wav("putt.wav", out)


def synth_boing():
    # Silly cartoon bouncy mushroom spring!
    dur = 0.42
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 5.5)
        wobble = 1.0 + 0.16 * math.sin(2 * math.pi * 15.0 * t)
        freq = (180.0 + 380.0 * (1.0 - math.exp(-t * 12.0))) * wobble
        phase += 2 * math.pi * freq / SR
        s = (math.sin(phase) * 0.72 + math.sin(phase * 2.0) * 0.22) * env
        out.append(s * 0.8)
    write_wav("boing.wav", out)


def synth_star():
    # Bright xylophone / sparkle rising double chime (C6 -> G6 -> C7)
    dur = 0.45
    n = int(SR * dur)
    notes = [(0.0, 1046.5), (0.075, 1318.5), (0.15, 1568.0)]
    out = [0.0] * n
    for start, freq in notes:
        s0 = int(start * SR)
        for i in range(s0, n):
            t = (i - s0) / SR
            env = math.exp(-t * 11.0)
            s = math.sin(2 * math.pi * freq * t) * 0.75 + math.sin(2 * math.pi * freq * 2.0 * t) * 0.22
            out[i] += s * env * 0.55
    write_wav("star.wav", out)


def synth_pin_hit():
    # Crisp wooden bowling pin clack!
    dur = 0.14
    n = int(SR * dur)
    rng = random.Random(7)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 42.0)
        tone = (
            math.sin(2 * math.pi * 620.0 * t) * 0.5
            + math.sin(2 * math.pi * 1180.0 * t) * 0.35
            + rng.uniform(-1, 1) * math.exp(-t * 95.0) * 0.28
        )
        out.append(tone * env * 0.8)
    write_wav("pin_hit.wav", out)


def synth_splash():
    # Playful cartoonish water bloop + bubbles!
    dur = 0.45
    n = int(SR * dur)
    rng = random.Random(13)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Rising water drop bloop
        env_b = math.exp(-((t - 0.08) ** 2) / 0.004)
        freq = 220.0 + 520.0 * min(1.0, t / 0.18)
        phase += 2 * math.pi * freq / SR
        bloop = math.sin(phase) * env_b * 0.75
        # Soft splash fizz
        fizz = rng.uniform(-1, 1) * math.exp(-t * 10.0) * 0.22
        # Second tiny bubble pop
        env2 = math.exp(-((t - 0.24) ** 2) / 0.0025)
        b2 = math.sin(2 * math.pi * (420 + 600 * max(0, t - 0.20)) * t) * env2 * 0.4
        out.append((bloop + fizz + b2) * 0.8)
    write_wav("splash.wav", out)


def synth_boost():
    # Zippy ascending rainbow whoosh!
    dur = 0.45
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        env = math.sin(math.pi * min(1.0, t / dur)) * math.exp(-t * 2.0)
        freq = 320.0 + 1150.0 * (t / dur) ** 1.4
        phase += 2 * math.pi * freq / SR
        s = (math.sin(phase) * 0.6 + math.sin(phase * 1.5) * 0.3) * env
        out.append(s * 0.75)
    write_wav("boost.wav", out)


def synth_win_fanfare():
    # Joyful marimba/bell C-major celebratory arpeggio!
    dur = 1.15
    n = int(SR * dur)
    notes = [
        (0.00, 523.25),   # C5
        (0.09, 659.25),   # E5
        (0.18, 783.99),   # G5
        (0.27, 1046.50),  # C6
        (0.42, 783.99),   # G5
        (0.52, 1046.50),  # C6
        (0.52, 1318.51),  # E6 harmony
        (0.52, 1567.98),  # G6 sparkle
    ]
    out = [0.0] * n
    for start, freq in notes:
        s0 = int(start * SR)
        for i in range(s0, n):
            t = (i - s0) / SR
            env = math.exp(-t * 5.2)
            s = math.sin(2 * math.pi * freq * t) * 0.7 + math.sin(2 * math.pi * freq * 2.0 * t) * 0.2
            out[i] += s * env * 0.32
    write_wav("win_fanfare.wav", out)


def synth_magic_rescue():
    # Twinkling fairy glissando for the 7-shot mercy magnet!
    dur = 0.9
    n = int(SR * dur)
    scale = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.51]
    out = [0.0] * n
    for idx, freq in enumerate(scale):
        s0 = int(idx * 0.085 * SR)
        for i in range(s0, n):
            t = (i - s0) / SR
            env = math.exp(-t * 7.5)
            out[i] += math.sin(2 * math.pi * freq * t) * env * 0.32
    write_wav("magic_rescue.wav", out)


def synth_click():
    dur = 0.06
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 70.0)
        out.append(math.sin(2 * math.pi * 880.0 * t) * env * 0.6)
    write_wav("click.wav", out)


def main():
    synth_putt()
    synth_boing()
    synth_star()
    synth_pin_hit()
    synth_splash()
    synth_boost()
    synth_win_fanfare()
    synth_magic_rescue()
    synth_click()
    print(f"Generated 9 sound effects in {OUT_DIR}")


if __name__ == "__main__":
    main()
