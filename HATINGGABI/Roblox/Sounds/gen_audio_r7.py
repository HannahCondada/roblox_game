"""JATOT R7 - procedural (original) sounds for the surroundings and the "wrong" details. No external samples.

Run with Blender's bundled Python (has numpy):
  blender -b --factory-startup -P HATINGGABI/Roblox/Sounds/gen_audio_r7.py
Writes 16-bit mono WAV files next to this script. gen_audio.py is left alone so its files stay byte-identical.

  transformer_hum_loop : the pole transformer's 120 Hz hum with a little crackle (loop)
  fuel_pour_loop       : petrol glugging into a tank and splashing (loop); replaces the slowed static in Rider:spill
  tuko_call            : a tokay gecko: a short rattle, then "to-ko" calls that slow down and fade
  dog_howl_distant     : one dog howling far away, then a second answering
  water_drip           : three slow drips into a puddle
"""
import math
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(707)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def band(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(X, len(x))


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def env_ad(n, a, d):
    t = np.arange(n) / SR
    return np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-4))


def loopify(x, fade=0.5):
    n = int(fade * SR)
    head, tail = x[:n].copy(), x[-n:].copy()
    w = np.linspace(0, 1, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1 - w)
    return x


def reverb(x, decay=1.2, wet=0.35):
    """Cheap outdoor tail: convolve with exponentially decaying, low-passed noise."""
    n = int(decay * SR)
    ir = band(rng.standard_normal(n), 100, 3500) * np.exp(-np.arange(n) / SR * (6.9 / decay))
    ir /= np.max(np.abs(ir)) or 1
    m = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[: len(x) + n]
    y /= np.max(np.abs(y)) or 1
    out = np.zeros(len(y))
    out[: len(x)] += x / (np.max(np.abs(x)) or 1) * (1 - wet)
    out += y * wet
    return out


def place(buf, clip, at):
    i = int(at * SR)
    j = min(len(buf), i + len(clip))
    buf[i:j] += clip[: j - i]


def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) or 1) * peak
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name, round(len(x) / SR, 2))


def formant_voice(f0, formants, n):
    """A pulse train at the pitch curve f0 (Hz per sample), shaped by band-pass formants."""
    phase = np.cumsum(f0) / SR
    pulse = np.diff(np.floor(phase), prepend=0.0)  # one click per period
    src = np.convolve(pulse, np.exp(-np.arange(40) / 6.0))[:n] + 0.05 * rng.standard_normal(n)
    out = np.zeros(n)
    for f, bw, g in formants:
        out += band(src, f - bw, f + bw) * g
    return out


# ---------------------------------------------------------------------------- loops
def transformer_hum():
    sec = 6.0
    t = t_axis(sec)
    x = np.sin(2 * math.pi * 120 * t) + 0.55 * np.sin(2 * math.pi * 240 * t) + 0.3 * np.sin(2 * math.pi * 360 * t)
    x += 0.12 * np.sin(2 * math.pi * 480 * t) + 0.08 * np.sin(2 * math.pi * 600 * t)
    x = np.tanh(x * 1.6)  # magnetostriction grit
    x *= 0.85 + 0.15 * np.sin(2 * math.pi * 0.23 * t)
    crack = (rng.random(len(t)) > 0.9992) * rng.standard_normal(len(t)) * 3
    x += band(np.convolve(crack, np.exp(-np.arange(200) / 25.0))[: len(t)], 1500, 7000) * 0.5
    x += band(noise(sec), 80, 400) * 0.08
    save("transformer_hum_loop", loopify(x, 0.4), 0.5)


def fuel_pour():
    sec = 5.0
    n = int(sec * SR)
    t = t_axis(sec)
    stream = band(noise(sec), 250, 2800) * (0.75 + 0.25 * np.sin(2 * math.pi * 3.1 * t))
    gl = np.zeros(n)
    at = 0.0
    while at < sec:  # glugs: little resonant bubbles with a rising pitch
        m = int(rng.uniform(0.03, 0.08) * SR)
        tt = np.arange(m) / SR
        f = rng.uniform(380, 900) * (1 + tt * 6)
        g = np.sin(2 * math.pi * np.cumsum(f) / SR) * env_ad(m, 0.003, rng.uniform(0.01, 0.03))
        place(gl, g * rng.uniform(0.4, 1.0), at)
        at += rng.uniform(0.04, 0.16)
    splash = band(noise(sec), 2500, 8000) * 0.25 * (0.6 + 0.4 * (rng.random(n) > 0.5))
    x = stream * 0.7 + gl * 0.9 + splash
    save("fuel_pour_loop", loopify(x, 0.4), 0.6)


# ---------------------------------------------------------------------------- one-shots
def tuko():
    """Tokay gecko: a dry rattle, then 6 two-part calls ("to" low, "ko" higher and longer) that slow and fade."""
    sec = 7.5
    out = np.zeros(int(sec * SR))
    # rattle: fast clicks for 0.5 s
    r = int(0.5 * SR)
    clicks = np.zeros(r)
    for k in range(18):
        clicks[int(k * r / 18)] = 1
    rat = band(np.convolve(clicks, np.exp(-np.arange(120) / 12.0))[:r] + 0.1 * rng.standard_normal(r), 600, 2500)
    place(out, rat * 0.5, 0.0)
    at = 0.8
    gap = 0.75
    for k in range(6):
        amp = 1.0 - k * 0.11
        for f_lo, f_hi, dur, fm in ((250, 230, 0.14, ((520, 120, 1.0), (1150, 200, 0.6))),
                                    (330, 270, 0.26, ((650, 150, 1.0), (1350, 250, 0.7), (2500, 300, 0.25)))):
            m = int(dur * SR)
            f0 = np.linspace(f_lo, f_hi, m)
            v = formant_voice(f0, fm, m) * env_ad(m, 0.01, dur * 0.5)
            place(out, v * amp, at)
            at += dur + 0.04
        at += gap
        gap *= 1.15
    out = band(out, 150, 4000)
    save("tuko_call", reverb(out, 1.0, 0.3), 0.6)


def dog_howl():
    sec = 9.0
    out = np.zeros(int(sec * SR))
    for at, base, dur, amp in ((0.2, 440, 3.6, 1.0), (4.6, 520, 3.0, 0.6)):
        m = int(dur * SR)
        tt = np.arange(m) / SR
        shape = np.interp(tt / dur, [0, 0.12, 0.7, 1.0], [0.75, 1.0, 1.02, 0.7])
        f0 = base * shape * (1 + 0.012 * np.sin(2 * math.pi * 5.5 * tt))
        ph = 2 * math.pi * np.cumsum(f0) / SR
        v = np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph) + 0.05 * rng.standard_normal(m)
        v *= np.minimum(tt / 0.25, 1) * np.minimum((dur - tt) / 0.8, 1)
        place(out, v * amp, at)
    out = band(out, 250, 1600)  # far away
    save("dog_howl_distant", reverb(out, 2.2, 0.5), 0.45)


def water_drip():
    sec = 3.2
    out = np.zeros(int(sec * SR))
    for at in (0.1, 1.05, 2.3):
        m = int(0.09 * SR)
        tt = np.arange(m) / SR
        f = rng.uniform(1100, 1500) * (1 + tt * 18)
        d = np.sin(2 * math.pi * np.cumsum(f) / SR) * env_ad(m, 0.001, 0.02)
        d += band(rng.standard_normal(m), 2000, 6000) * env_ad(m, 0.0005, 0.004) * 0.3
        place(out, d, at)
    save("water_drip", reverb(out, 0.9, 0.35), 0.6)


for fn in (transformer_hum, fuel_pour, tuko, dog_howl, water_drip):
    fn()
