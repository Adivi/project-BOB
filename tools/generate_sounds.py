#!/usr/bin/env python3
"""Genera gli effetti audio originali degli spari PROJECT BOB (WAV).

Sintesi procedurale: crack di rumore filtrato + tonfo grave + coda.
Ogni arma ha carattere proprio (durata, brillantezza, corpo).
Output: assets/audio/<arma>.wav, da caricare in Roblox Asset Manager;
gli ID ottenuti vanno in Config.Weapons.<arma>.Sound.Id.
"""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
SR = 44100

# nome: (durata s, decay, lowpass 0..1, freq tonfo Hz, gain tonfo, gain crack)
WEAPONS = {
    "assault-rifle":       (0.55, 14, 0.55, 95, 0.9, 1.0),
    "light-assault-rifle": (0.48, 16, 0.65, 110, 0.75, 1.0),
    "compact-smg":         (0.32, 22, 0.42, 140, 0.45, 0.8),   # silenziata
    "light-machine-gun":   (0.65, 11, 0.48, 75, 1.1, 1.0),
    "hecate-ii":           (1.60, 5.5, 0.38, 52, 1.5, 1.1),    # cannone
    "pistol":              (0.42, 18, 0.70, 130, 0.7, 1.0),
    "compact-pistol":      (0.36, 20, 0.78, 150, 0.6, 1.0),
    "light-pistol":        (0.33, 22, 0.85, 170, 0.5, 0.95),
}


def synth(duration, decay, lowpass, thump_hz, thump_gain, crack_gain, seed):
    rng = random.Random(seed)
    n = int(SR * duration)
    samples = []
    filtered = 0.0
    phase = 0.0
    for i in range(n):
        t = i / SR
        env = math.exp(-decay * t)
        # crack: rumore bianco con lowpass a un polo
        noise = rng.uniform(-1, 1)
        filtered += lowpass * (noise - filtered)
        crack = filtered * env * crack_gain
        # tonfo: sinusoide che scende di frequenza
        freq = thump_hz * (1 - 0.45 * min(1, t * 6))
        phase += 2 * math.pi * freq / SR
        thump = math.sin(phase) * math.exp(-decay * 0.55 * t) * thump_gain
        # coda ambientale: rumore scuro lento
        tail = filtered * math.exp(-3.2 * t) * 0.18
        value = crack * 0.85 + thump * 0.55 + tail
        samples.append(max(-1.0, min(1.0, value)))
    # normalizza a -1 dB
    peak = max(abs(s) for s in samples) or 1
    scale = 0.89 / peak
    return [s * scale for s in samples]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for index, (name, params) in enumerate(WEAPONS.items()):
        samples = synth(*params, seed=1000 + index)
        path = OUT / f"{name}.wav"
        with wave.open(str(path), "wb") as wav:
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(SR)
            wav.writeframes(b"".join(
                struct.pack("<h", int(s * 32767)) for s in samples))
        print(path.name, f"{len(samples)/SR:.2f}s")


if __name__ == "__main__":
    main()
