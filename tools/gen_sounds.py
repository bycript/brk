#!/usr/bin/env python3
"""Generador de sonidos WAV de Broke Strike (procedurales, sin assets pesados).
Ejecutar desde la raiz del repo:  python3 tools/gen_sounds.py
Escribe en assets/audio/*.wav (22050 Hz, 16-bit mono).
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")

random.seed(7)


def env_ad(i, n, attack=0.005, decay=None):
    """Envolvente attack/decay exponencial."""
    t = i / SR
    a = min(1.0, t / max(attack, 1e-5))
    d = math.exp(-(t - attack) / max(decay if decay is not None else (n / SR), 1e-5))
    return min(a, 1.0) * d


def write_wav(name, samples):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in samples)
        w.writeframes(frames)
    print("  %s (%.2fs)" % (name, len(samples) / SR))


def lowpass(samples, alpha):
    out = []
    prev = 0.0
    for s in samples:
        prev += alpha * (s - prev)
        out.append(prev)
    return out


def noise_burst(dur, attack, decay, alpha=0.35, amp=0.8, tone=0.0, tone_freq=0.0):
    n = int(dur * SR)
    out = []
    for i in range(n):
        s = (random.random() * 2 - 1)
        if tone > 0 and tone_freq > 0:
            s = s * (1 - tone) + tone * math.sin(2 * math.pi * tone_freq * i / SR)
        out.append(s * env_ad(i, n, attack, decay) * amp)
    return lowpass(out, alpha)


def sine(dur, freq, amp=0.5, decay=None, attack=0.003):
    n = int(dur * SR)
    out = []
    for i in range(n):
        out.append(math.sin(2 * math.pi * freq * i / SR) * env_ad(i, n, attack, decay or dur) * amp)
    return out


def mix(*layers):
    n = max(len(l) for l in layers)
    out = [0.0] * n
    for l in layers:
        for i, s in enumerate(l):
            out[i] += s
    m = max(1.0, max(abs(s) for s in out))
    return [s / m for s in out]


def concat(*clips):
    out = []
    for c in clips:
        out.extend(c)
    return out


def main():
    print("Generando sonidos en assets/audio/")
    # Disparos
    write_wav("shot_rifle", noise_burst(0.16, 0.002, 0.05, alpha=0.30, amp=0.95, tone=0.25, tone_freq=180))
    write_wav("shot_pistol", noise_burst(0.12, 0.002, 0.04, alpha=0.28, amp=0.85, tone=0.2, tone_freq=220))
    # Cuchillo: swoosh
    sw = noise_burst(0.18, 0.05, 0.12, alpha=0.12, amp=0.5)
    write_wav("knife", sw)
    # Recarga: dos clicks
    write_wav("reload", concat(sine(0.04, 900, 0.4), sine(0.05, 700, 0.4, decay=0.03)))
    # Explosion
    write_wav("explosion", noise_burst(1.1, 0.004, 0.45, alpha=0.14, amp=1.0, tone=0.15, tone_freq=60))
    # Beeps C4
    write_wav("beep", sine(0.09, 1150, 0.5, decay=0.06))
    write_wav("beep_fast", sine(0.07, 1500, 0.55, decay=0.05))
    # Flashbang: ping agudo
    write_wav("flash", mix(sine(0.9, 2400, 0.5, decay=0.6), noise_burst(0.2, 0.001, 0.08, amp=0.6)))
    # Impacto / dano
    write_wav("hit", sine(0.05, 480, 0.5, decay=0.04))
    write_wav("hurt", mix(sine(0.14, 220, 0.5, decay=0.1), noise_burst(0.1, 0.002, 0.06, amp=0.4)))
    # Pasos
    write_wav("footstep", noise_burst(0.08, 0.004, 0.05, alpha=0.15, amp=0.35))
    # UI
    write_wav("ui_click", sine(0.05, 760, 0.35, decay=0.04))
    # Rebote de granada
    write_wav("bounce", noise_burst(0.07, 0.002, 0.045, alpha=0.2, amp=0.5, tone=0.3, tone_freq=150))
    # Bomba plantada (doble beep descendente)
    write_wav("planted", concat(sine(0.09, 1250, 0.5, decay=0.07), sine(0.09, 950, 0.5, decay=0.07)))
    # Desactivada (ascendente)
    write_wav("defused", concat(sine(0.08, 800, 0.4, decay=0.06), sine(0.08, 1100, 0.4, decay=0.06), sine(0.12, 1400, 0.4, decay=0.09)))
    # Accion denegada
    write_wav("denied", sine(0.12, 240, 0.4, decay=0.09))
    # Lanzar granada
    write_wav("throw", noise_burst(0.14, 0.02, 0.1, alpha=0.14, amp=0.4))
    # Humo (hiss)
    write_wav("smoke", noise_burst(0.7, 0.05, 0.5, alpha=0.06, amp=0.4))
    print("Listo.")


if __name__ == "__main__":
    main()
