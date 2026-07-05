#!/usr/bin/env python
"""
GEEKED — OFFLINE audio placeholder generator (Python stdlib only).

Synthesizes mellow, on-theme placeholder audio so the mod has a music/SFX pass
now. Canonical 22050 Hz, 16-bit, MONO WAVs (standard 44-byte header) — the mod's
runtime WAV loader just slices the header and builds an AudioStreamSample (no
Godot import needed). Real tracks/SFX drop into the same filenames later.

Output: mods-unpacked/Gavilan-GEEKED/assets/audio/*.wav
"""
import os, math, struct, wave, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "mods-unpacked", "Gavilan-GEEKED", "assets", "audio")
SR = 22050


def write_wav(name, samples):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name)
    # clamp + 16-bit
    frames = bytearray()
    for s in samples:
        v = int(max(-1.0, min(1.0, s)) * 32000)
        frames += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    print("  wrote", os.path.relpath(path, ROOT), "(%.2fs)" % (len(samples) / SR))


def sine(f, t):
    return math.sin(2 * math.pi * f * t)


def square(f, t, duty=0.5):
    return 1.0 if (f * t) % 1.0 < duty else -1.0


def env(i, n, a=0.01, r=0.2):
    """simple attack/release envelope 0..1 over n samples"""
    at = int(a * SR); rt = int(r * SR)
    if i < at: return i / max(1, at)
    if i > n - rt: return max(0.0, (n - i) / max(1, rt))
    return 1.0


NOTE = {"A1": 55.0, "C2": 65.4, "E2": 82.4, "G2": 98.0,
        "A2": 110.0, "C3": 130.8, "E3": 164.8, "G3": 196.0, "C4": 261.6}


def loop_track():
    """~4s mellow geeked bassline + lazy square arpeggio, seamless loop."""
    bpm = 84.0
    beat = 60.0 / bpm
    total_beats = 8
    dur = beat * total_beats
    n = int(dur * SR)
    arp = ["A2", "C3", "E3", "G3", "E3", "C3", "A2", "G2"]
    out = []
    for i in range(n):
        t = i / SR
        # wobbly sub bass
        wob = 0.5 + 0.5 * math.sin(2 * math.pi * 0.5 * t)
        bass = 0.5 * sine(NOTE["A1"], t) * (0.7 + 0.3 * wob)
        # off-beat lazy square arpeggio
        bi = int(t / beat) % total_beats
        nf = NOTE[arp[bi]]
        # per-note local time for a soft pluck envelope
        lt = (t % beat) / beat
        pluck = math.exp(-3.0 * lt)
        lead = 0.14 * square(nf, t, 0.4) * pluck
        # gentle hat every half beat
        hat = 0.0
        if (t % (beat / 2)) < 0.01:
            hat = 0.08 * (random.random() * 2 - 1)
        out.append(0.9 * (bass + lead + hat))
    return out


def sfx_burst():
    """MAX DOPAMINE — rising square sweep + noise puff, ~0.5s."""
    n = int(0.5 * SR); out = []
    for i in range(n):
        t = i / SR
        f = 200 + 1400 * (i / n)
        s = 0.5 * square(f, t, 0.5) + 0.3 * (random.random() * 2 - 1) * (1 - i / n)
        out.append(s * env(i, n, 0.005, 0.25))
    return out


def sfx_toggle():
    """F10 — two-tone confirm blip, ~0.16s."""
    n = int(0.16 * SR); out = []
    for i in range(n):
        t = i / SR
        f = 330 if i < n / 2 else 560
        out.append(0.4 * square(f, t, 0.5) * env(i, n, 0.005, 0.06))
    return out


def sfx_level():
    """Level up — ascending arpeggio C E G C, ~0.42s."""
    seq = [NOTE["C3"], NOTE["E3"], NOTE["G3"], NOTE["C4"]]
    seg = int(0.1 * SR); out = []
    for k, f in enumerate(seq):
        for i in range(seg):
            t = i / SR
            out.append(0.35 * square(f, t, 0.5) * env(i, seg, 0.005, 0.05))
    return out


def sfx_hit():
    """Short click/thok, ~0.08s."""
    n = int(0.08 * SR); out = []
    for i in range(n):
        t = i / SR
        out.append((0.5 * sine(140, t) + 0.3 * (random.random() * 2 - 1)) * env(i, n, 0.002, 0.05))
    return out


def main():
    random.seed(420)
    print("audio:")
    write_wav("geeked_loop.wav", loop_track())
    write_wav("sfx_burst.wav", sfx_burst())
    write_wav("sfx_toggle.wav", sfx_toggle())
    write_wav("sfx_level.wav", sfx_level())
    write_wav("sfx_hit.wav", sfx_hit())
    print("done.")


if __name__ == "__main__":
    main()
