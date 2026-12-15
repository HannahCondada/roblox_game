"""JATOT - procedural (original) sounds for the Guard's anomalies. No external samples.

  "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" HATINGGABI/Roblox/Sounds/gen_audio_entities.py
Writes ent_*.wav (44.1 kHz mono). Names match ReplicatedStorage.Modules.AnomalyConfig.Sounds.
"""
import math
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(1313)
PI2 = 2 * math.pi


def T(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def band(x, lo, hi, soft=0.15):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-6
    g = 1 / (1 + (lo / f) ** (2 / soft)) / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(X * g, len(x))


def curve(pts, n):
    """[(time 0..1, value)] -> n samples, smooth"""
    x = np.linspace(0, 1, n)
    a = np.interp(x, [p[0] for p in pts], [p[1] for p in pts])
    k = max(int(0.012 * SR), 3)
    return np.convolve(np.pad(a, k, "edge"), np.hanning(k) / np.hanning(k).sum(), "same")[k:-k]


def wobble(n, hz, amt):
    m = max(int(n / SR * hz) + 3, 4)
    return 1 + amt * np.interp(np.linspace(0, m - 1, n), np.arange(m), rng.standard_normal(m))


def reverb(x, decay=1.6, wet=0.3, lo=120, hi=5000):
    n = int(decay * SR)
    ir = band(rng.standard_normal(n), lo, hi) * np.exp(-np.arange(n) / SR * 6.9 / decay)
    m = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)
    o = np.zeros(m)
    o[: len(x)] = x / (np.abs(x).max() + 1e-9) * (1 - wet)
    return o + y / (np.abs(y).max() + 1e-9) * wet


def loopify(x, fade=0.5):
    n = int(fade * SR)
    w = np.sin(np.linspace(0, math.pi / 2, n))
    y = x[:-n].copy()
    y[:n] = x[:n] * w + x[-n:] * np.cos(np.linspace(0, math.pi / 2, n))
    return y


def put(buf, clip, at, g=1.0):
    i = int(at * SR)
    j = min(len(buf), i + len(clip))
    buf[i:j] += clip[: j - i] * g


def save(name, x, peak=0.85, drive=1.0):
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9)
    if drive > 1:
        x = np.tanh(x * drive)
        x /= np.abs(x).max()
    k = int(0.004 * SR)
    if not name.endswith("_loop"):
        x[:k] *= np.linspace(0, 1, k)
        x[-k * 8:] *= np.linspace(1, 0, k * 8)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x * peak, -1, 1) * 32767).astype(np.int16).tobytes())
    rms = float(np.sqrt(np.mean(x ** 2)))
    print("%-22s %5.2fs  rms %.2f" % (name, len(x) / SR, rms))


def voice(f0, formants, n, rough=0.0, roughhz=70, breath=0.15, jitter=0.02, tilt=1.0):
    """throat: a sawtooth at f0 (array) with jitter and fold roughness, through moving formants [(array|hz, width, gain)]"""
    f0 = f0 * wobble(n, 45, jitter) * wobble(n, 7, jitter * 0.7)
    ph = np.cumsum(f0) / SR
    src = np.zeros(n)
    for h in range(1, 48):
        hz = f0 * h
        src += np.sin(PI2 * ph * h + h * h * 0.3) / h ** tilt * (hz < 15000)
    src *= 1 - rough * (0.5 + 0.5 * np.sin(PI2 * np.cumsum(roughhz * wobble(n, 12, 0.15)) / SR))
    src = src / np.abs(src).max() + breath * rng.standard_normal(n)
    # moving formants: short overlapping frames
    N, H = 2048, 512
    win = np.hanning(N)
    fr = np.fft.rfftfreq(N, 1 / SR)
    pad = np.concatenate([np.zeros(N), src, np.zeros(N)])
    out = np.zeros(len(pad))
    for s in range(0, len(pad) - N, H):
        i = min(max(s - N // 2, 0), n - 1)
        g = np.full(len(fr), 0.02)
        for f, w, a in formants:
            c = f[i] if hasattr(f, "__len__") else f
            g = g + a / (1 + ((fr - c) / w) ** 2)
        out[s:s + N] += np.fft.irfft(np.fft.rfft(pad[s:s + N] * win) * g, N) * win
    return out[N:N + n]


def thud(sec, f0, f1, dec, click=0.3):
    t = T(sec)
    f = f1 + (f0 - f1) * np.exp(-t * 28)
    x = np.sin(PI2 * np.cumsum(f) / SR) * np.exp(-t / dec)
    return x + band(noise(sec), 300, 3500) * np.exp(-t / 0.012) * click


# ---------------------------------------------------------------- jumpscare layers
def hit():
    """what every jumpscare lands on: a suction, a slam and a cluster of scraped metal"""
    n = int(2.4 * SR)
    t = T(2.4)
    x = np.zeros(n)
    put(x, thud(1.6, 150, 34, 0.55, 1.2), 0, 1.3)
    cl = np.zeros(n)
    for f in (523, 587, 671, 740, 1109, 1244, 1480, 1663, 2217, 2637):
        f = f * rng.uniform(0.985, 1.015)
        cl += np.sign(np.sin(PI2 * f * t * (1 - 0.02 * t))) * rng.uniform(0.5, 1)
    cl = band(cl, 500, 7000) * np.exp(-t / 0.5) * (1 - np.exp(-t / 0.004))
    x += cl / np.abs(cl).max() * 0.75
    x += band(noise(2.4), 900, 9000) * np.exp(-t / 0.10) * 0.5
    save("ent_hit", reverb(x, 1.8, 0.25), 0.95, 2.2)


def scream_woman():
    s = 1.9
    n = int(s * SR)
    f0 = curve([(0, 520), (0.06, 980), (0.3, 1120), (0.6, 1010), (0.85, 760), (1, 420)], n)
    a = voice(f0, [(curve([(0, 800), (0.1, 1250), (1, 950)], n), 260, 1.0), (2100, 400, 0.8), (3300, 600, 0.7), (5200, 900, 0.35)], n, 0.65, 83, 0.35, 0.03, 0.7)
    b = voice(f0 * 0.502, [(950, 300, 1.0), (1900, 500, 0.6)], n, 0.5, 47, 0.2, 0.04, 0.7)
    e = curve([(0, 0), (0.02, 1), (0.6, 0.9), (1, 0)], n)
    save("ent_scream_woman", reverb((a / np.abs(a).max() + 0.6 * b / np.abs(b).max()) * e, 1.3, 0.22), 0.92, 2.4)


def scream_watcher():
    """a dry, inhaled shriek: almost no pitch, all throat"""
    s = 1.7
    n = int(s * SR)
    f0 = curve([(0, 190), (0.08, 330), (0.5, 270), (1, 90)], n)
    a = voice(f0, [(1400, 350, 0.7), (2600, 450, 1.0), (3900, 700, 0.8)], n, 0.95, 38, 1.3, 0.10, 0.5)
    t = T(s)
    sc = np.sin(PI2 * np.cumsum(curve([(0, 2500), (0.1, 3700), (1, 1900)], n) * wobble(n, 60, 0.05)) / SR) * 0.35
    e = curve([(0, 0), (0.03, 1), (0.7, 0.8), (1, 0)], n)
    save("ent_scream_watcher", reverb((a / np.abs(a).max() + band(sc, 1000, 6000)) * e * (1 + 0 * t), 1.5, 0.28), 0.9, 2.6)


def shriek_manananggal():
    s = 2.0
    n = int(s * SR)
    f0 = curve([(0, 700), (0.1, 1650), (0.35, 1300), (0.5, 1750), (0.8, 1100), (1, 600)], n)
    a = voice(f0, [(1700, 400, 1), (3100, 500, 0.9), (4700, 800, 0.6)], n, 0.8, 115, 0.5, 0.05, 0.6)
    lo = voice(f0 * 0.12, [(500, 200, 1), (1200, 300, 0.6)], n, 0.7, 31, 0.4, 0.08, 0.8)
    e = curve([(0, 0), (0.03, 1), (0.75, 0.9), (1, 0)], n)
    save("ent_shriek_manananggal", reverb((a / np.abs(a).max() + 0.7 * lo / np.abs(lo).max()) * e, 1.8, 0.3), 0.9, 2.4)


def roar_kapre():
    s = 2.6
    n = int(s * SR)
    f0 = curve([(0, 58), (0.15, 92), (0.5, 80), (1, 38)], n)
    a = voice(f0, [(curve([(0, 260), (0.2, 620), (1, 300)], n), 160, 1), (1150, 260, 0.55), (2300, 500, 0.25)], n, 0.6, 23, 0.55, 0.06, 0.8)
    sub = np.sin(PI2 * np.cumsum(f0 * 0.5) / SR)
    e = curve([(0, 0), (0.06, 1), (0.6, 0.85), (1, 0)], n)
    save("ent_roar_kapre", reverb((a / np.abs(a).max() + 0.35 * sub) * e, 2.0, 0.25, 60, 3000), 0.92, 2.6)


def growl_kapre():
    s = 3.2
    n = int(s * SR)
    a = voice(curve([(0, 44), (0.4, 52), (1, 36)], n), [(230, 120, 1), (640, 200, 0.35)], n, 0.85, 14, 0.35, 0.05, 0.9)
    save("ent_growl_kapre", reverb(a * curve([(0, 0), (0.2, 1), (0.7, 0.8), (1, 0)], n), 1.2, 0.2, 60, 1500), 0.8, 1.6)


def laugh_tikbalang():
    """a neigh that breaks into a laugh"""
    s = 2.7
    n = int(s * SR)
    t = T(s)
    trem = 1 + curve([(0, 0.02), (0.3, 0.10), (1, 0.16)], n) * np.sin(PI2 * np.cumsum(curve([(0, 14), (0.4, 9), (1, 5.5)], n)) / SR)
    f0 = curve([(0, 420), (0.12, 900), (0.4, 720), (0.75, 420), (1, 210)], n) * trem
    a = voice(f0, [(1100, 300, 1), (2100, 400, 0.7), (3400, 600, 0.4)], n, 0.45, 60, 0.4, 0.04, 0.75)
    ha = 0.35 + 0.65 * np.clip(np.sin(PI2 * np.cumsum(curve([(0, 1), (0.35, 5), (1, 4)], n)) / SR) * 3, 0, 1)
    e = curve([(0, 0), (0.04, 1), (0.8, 0.8), (1, 0)], n) * np.where(t > 0.9, ha, 1)
    save("ent_laugh_tikbalang", reverb(a * e, 1.8, 0.32), 0.9, 2.0)


def scream_other():
    """the Guard's own radio, screaming: a voice that stutters and breaks into data noise"""
    s = 1.6
    n = int(s * SR)
    f0 = curve([(0, 300), (0.15, 520), (1, 340)], n)
    a = voice(f0, [(700, 200, 1), (1500, 300, 0.8), (2700, 400, 0.6)], n, 0.5, 90, 0.3, 0.03, 0.6)
    a /= np.abs(a).max()
    g = int(0.055 * SR)
    for i in range(0, n - g, g):  # stutter: some slices repeat or crush
        r = rng.random()
        if r < 0.35 and i > g:
            a[i:i + g] = a[i - g:i]
        elif r < 0.6:
            a[i:i + g] = np.repeat(a[i:i + g:14], 14)[:g] * 1.2
        elif r < 0.68:
            a[i:i + g] = np.sign(np.sin(PI2 * 1800 * T(1)[:g])) * 0.5
    save("ent_scream_other", band(a, 350, 5200) * curve([(0, 0.2), (0.03, 1), (0.9, 0.9), (1, 0)], n), 0.88, 2.4)


# ---------------------------------------------------------------- warnings and movement
def hum_woman():
    """a lullaby with one wrong note, hummed through a closed mouth"""
    notes = [(392, 0.7), (466, 0.7), (440, 0.35), (392, 0.35), (349, 1.0), (392, 0.7), (466, 0.7), (440, 0.35), (369, 1.5)]
    f, total = [], sum(d for _, d in notes)
    n = int((total + 0.4) * SR)
    at = 0
    for h, d in notes:
        f += [(at / (total + 0.4), h), ((at + d * 0.86) / (total + 0.4), h * 0.995)]
        at += d
    t = np.arange(n) / SR
    f0 = curve(f, n) * (1 + 0.010 * np.sin(PI2 * 5.1 * t))
    a = voice(f0, [(310, 130, 1), (900, 200, 0.12)], n, 0.05, 40, 0.10, 0.006, 1.6)
    save("ent_hum_woman", reverb(a * curve([(0, 0), (0.06, 1), (0.9, 0.9), (1, 0)], n), 2.4, 0.45), 0.7)


def tiktik():
    """tik-tik-tik: the Manananggal's warning. In the stories it grows quieter as she comes closer (the game fades it)"""
    s = 3.0
    x = np.zeros(int(s * SR))
    at, gap = 0.05, 0.34
    while at < s - 0.5:
        t = T(0.09)
        f = rng.uniform(2300, 2600)
        c = (np.sin(PI2 * f * t) + 0.6 * np.sin(PI2 * f * 1.53 * t)) * np.exp(-t / 0.009) + band(noise(0.09), 1500, 7000) * np.exp(-t / 0.003) * 0.5
        put(x, c, at, rng.uniform(0.7, 1))
        put(x, c, at + 0.085, 0.6)
        at += gap
        gap = max(gap * 0.93, 0.17)
    save("ent_tiktik", reverb(x, 1.6, 0.4, 300, 6000), 0.8)


def wings():
    s = 1.15
    x = np.zeros(int(s * SR))
    for at, g in ((0.02, 1.0), (0.56, 0.85)):
        t = T(0.5)
        x_ = band(noise(0.5), 90, 900) * np.sin(np.clip(t / 0.34, 0, 1) * math.pi) ** 1.5 + band(noise(0.5), 900, 3800) * np.exp(-((t - 0.20) / 0.03) ** 2) * 0.35
        put(x, x_, at, g)
        put(x, thud(0.3, 95, 42, 0.09, 0.1), at + 0.14, 0.7)
    save("ent_wings", x, 0.9, 1.5)


def step_kapre():
    x = np.zeros(int(1.2 * SR))
    put(x, thud(1.0, 85, 27, 0.24, 0.5), 0)
    put(x, band(noise(0.6), 200, 2500) * np.exp(-T(0.6) / 0.10) * 0.35, 0.02)
    save("ent_step_kapre", reverb(x, 0.9, 0.18, 50, 1500), 0.95, 1.5)


def hoof():
    x = np.zeros(int(0.5 * SR))
    for at, g, f in ((0, 1, 820), (0.11, 0.75, 690)):
        t = T(0.16)
        c = np.sin(PI2 * f * t) * np.exp(-t / 0.018) + 0.5 * np.sin(PI2 * f * 2.3 * t) * np.exp(-t / 0.010) + thud(0.16, 190, 90, 0.04, 0.5) * 0.8
        put(x, c, at, g)
    save("ent_hoof", reverb(x, 0.6, 0.15), 0.85)


def breath():
    """someone breathes in and out right behind your ear"""
    s = 2.6
    n = int(s * SR)
    a = band(noise(s), 500, 2600) * curve([(0, 0), (0.20, 0.8), (0.36, 0.05), (0.44, 0.0), (0.55, 1), (0.9, 0.2), (1, 0)], n)
    v = voice(np.full(n, 74.0), [(420, 160, 1), (1300, 260, 0.5)], n, 0.9, 17, 0.5, 0.08, 0.9) * curve([(0, 0), (0.48, 0), (0.58, 0.9), (0.85, 0.5), (1, 0)], n)
    save("ent_breath", a / np.abs(a).max() + 0.5 * v / np.abs(v).max(), 0.8)


def watcher_loop():
    s = 8.5
    n = int(s * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f in (61.7, 92.5, 98.0, 146.8, 155.6):
        x += np.sin(PI2 * f * t + 2.2 * np.sin(PI2 * 0.13 * t + f)) * (0.6 + 0.4 * np.sin(PI2 * 0.11 * t + f * 3))
    w = band(noise(s), 1800, 5200) * (0.25 + 0.75 * np.clip(band(noise(s), 0.3, 3) * 40, 0, 1))
    save("ent_watcher_loop", loopify(x / np.abs(x).max() + 0.35 * w / np.abs(w).max(), 0.8), 0.7)


def chase_loop():
    """the chase: a heart that beats too fast, a bowed low string, a metal tick"""
    beat = 60 / 138
    bars = 16
    n = int(beat * bars * SR)
    x = np.zeros(n + SR)
    for i in range(bars):
        put(x, thud(0.4, 110, 44, 0.12, 0.25), i * beat, 1.0)
        put(x, thud(0.3, 90, 40, 0.08, 0.15), i * beat + beat * 0.36, 0.6)
        if i % 2 == 1:
            t = T(0.2)
            put(x, band(noise(0.2), 2500, 9000) * np.exp(-t / 0.02) * 0.35, i * beat + beat * 0.5)
    x[: SR] += x[n:]  # the tail wraps round
    x = x[:n]
    t = np.arange(n) / SR
    L = n / SR
    for f, g in ((55, 0.30), (58.27, 0.26), (110, 0.12), (164.8, 0.10), (174.6, 0.10)):
        f = round(f * L) / L  # whole cycles, so the loop has no click
        s = 2 * ((f * t) % 1) - 1
        x += s * g * (0.55 + 0.45 * np.sin(PI2 * (4 / L) * t + f))
    save("ent_chase_loop", x, 0.85, 1.4)


def radio_other():
    """the duplicate answers on the radio: a voice played backwards through a bad channel"""
    s = 2.6
    n = int(s * SR)
    f0 = curve([(0, 118), (0.2, 150), (0.45, 105), (0.7, 138), (1, 92)], n)
    a = voice(f0, [(curve([(0, 400), (0.2, 750), (0.4, 350), (0.6, 800), (0.8, 450), (1, 600)], n), 120, 1), (curve([(0, 1900), (0.3, 1100), (0.6, 2100), (1, 1200)], n), 180, 0.7)], n, 0.2, 60, 0.08, 0.02, 1.0)
    syl = np.clip(np.sin(PI2 * 3.3 * np.arange(n) / SR) * 2 + 0.6, 0, 1)
    a = (a / np.abs(a).max() * syl)[::-1]
    h = band(noise(s), 600, 4000)
    save("ent_radio_other", band(a, 400, 2900) + 0.10 * h / np.abs(h).max(), 0.8, 2.2)


for f in (hit, scream_woman, scream_watcher, shriek_manananggal, roar_kapre, growl_kapre, laugh_tikbalang, scream_other, hum_woman, tiktik, wings, step_kapre, hoof, breath,
          watcher_loop, chase_loop, radio_other):
    f()
