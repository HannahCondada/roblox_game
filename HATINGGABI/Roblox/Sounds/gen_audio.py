"""HATINGGABI - procedural (original) sound effects. No external samples.

Run with Blender's bundled Python (has numpy):
  blender -b --factory-startup -P HATINGGABI/Roblox/Sounds/gen_audio.py
Writes 16-bit mono WAV files next to this script.
"""
import math
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(230)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def band(x, lo, hi):
    """FFT band-pass (vectorised, fine for short clips)."""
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


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) or 1
    return x / m * peak


def save(name, x, peak=0.8):
    x = norm(x, peak)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name, len(x) / SR)


def place(buf, clip, at):
    i = int(at * SR)
    j = min(len(buf), i + len(clip))
    buf[i:j] += clip[: j - i]


# ---- ambience -------------------------------------------------------------------------
def crickets():
    sec = 12
    out = np.zeros(int(sec * SR))
    for c in range(7):
        f = rng.uniform(3800, 5200)
        rate = rng.uniform(2.5, 5.5)
        pan_gain = rng.uniform(0.25, 1.0)
        t = t_axis(sec)
        chirp = np.sin(2 * math.pi * f * t) * (np.sin(2 * math.pi * 60 * t) > 0.2)
        gate = ((t * rate + rng.random()) % 1.0) < rng.uniform(0.18, 0.35)
        slow = 0.5 + 0.5 * np.sin(2 * math.pi * t / rng.uniform(5, 11) + rng.random() * 6)
        out += chirp * gate * slow * pan_gain
    out += band(noise(sec), 2000, 8000) * 0.05
    save("crickets_loop", loopify(out))


def wind():
    sec = 14
    t = t_axis(sec)
    x = band(noise(sec), 80, 900)
    gust = 0.4 + 0.6 * (0.5 + 0.5 * np.sin(2 * math.pi * t / 7 + 1)) * (0.5 + 0.5 * np.sin(2 * math.pi * t / 3.1))
    leaves = band(noise(sec), 2500, 7000) * 0.25 * gust ** 2
    save("wind_trees_loop", loopify(x * gust + leaves), 0.6)


def fluorescent_hum():
    sec = 4
    t = t_axis(sec)
    x = sum(np.sin(2 * math.pi * 120 * k * t) / k for k in range(1, 9))
    x += band(noise(sec), 3000, 9000) * 0.08 * (np.sin(2 * math.pi * 120 * t) > 0.95)
    save("fluorescent_hum_loop", loopify(x, 0.3), 0.5)


def fridge_hum():
    sec = 8
    t = t_axis(sec)
    x = np.sin(2 * math.pi * 60 * t) + 0.5 * np.sin(2 * math.pi * 120 * t) + 0.3 * np.sin(2 * math.pi * 181 * t)
    x *= 0.8 + 0.2 * np.sin(2 * math.pi * 0.3 * t)
    x += band(noise(sec), 40, 300) * 0.6
    save("fridge_hum_loop", loopify(x), 0.5)


def highway():
    sec = 24
    t = t_axis(sec)
    base = band(noise(sec), 30, 400) * 0.25
    for at in (3.0, 13.5):  # two distant trucks/cars passing
        d = np.exp(-((t - at - 2.5) / 2.2) ** 2)
        base += band(noise(sec), 40, 700) * d * 1.2
    save("highway_distant_loop", loopify(base, 1.0), 0.5)


def tv_static():
    sec = 4
    x = band(noise(sec), 500, 10000)
    x += (rng.random(int(sec * SR)) > 0.9993) * 4 * rng.standard_normal(int(sec * SR))
    save("tv_static_loop", loopify(x, 0.2), 0.5)


def radio_static():
    sec = 6
    t = t_axis(sec)
    x = band(noise(sec), 300, 4000) * (0.7 + 0.3 * np.sin(2 * math.pi * 0.7 * t))
    x += np.sin(2 * math.pi * 1000 * t) * 0.05 * (np.sin(2 * math.pi * 0.2 * t) > 0.7)
    x += (rng.random(len(t)) > 0.9985) * 3 * rng.standard_normal(len(t))
    save("radio_static_loop", loopify(x, 0.3), 0.55)


def drone():
    sec = 16
    t = t_axis(sec)
    x = np.sin(2 * math.pi * 43.65 * t) + 0.6 * np.sin(2 * math.pi * 46.2 * t) + 0.3 * np.sin(2 * math.pi * 87.3 * t + np.sin(t))
    x *= 0.6 + 0.4 * np.sin(2 * math.pi * t / 8)
    x += band(noise(sec), 60, 250) * 0.3
    save("horror_drone_loop", loopify(x, 1.0), 0.5)


def electric_buzz():
    sec = 3
    t = t_axis(sec)
    saw = ((t * 60) % 1.0) * 2 - 1
    x = saw * 0.6 + band(noise(sec), 2000, 6000) * 0.3 * (rng.random(len(t)) > 0.6)
    save("electric_buzz_loop", loopify(x, 0.2), 0.45)


# ---- one-shots ------------------------------------------------------------------------
def knock(name="knock", hits=(0.0, 0.32, 0.6), heavy=1.0):
    sec = hits[-1] + 0.6
    out = np.zeros(int(sec * SR))
    for h in hits:
        n = int(0.35 * SR)
        tt = np.arange(n) / SR
        thud = np.sin(2 * math.pi * (95 + 40 * np.exp(-tt * 30)) * tt) * env_ad(n, 0.002, 0.07 * heavy)
        click = band(rng.standard_normal(n), 300, 2500) * env_ad(n, 0.001, 0.015)
        place(out, thud + click * 0.6, h)
    save(name, out, 0.9)


def door_creak():
    sec = 1.6
    t = t_axis(sec)
    f = 180 + 120 * np.sin(2 * math.pi * 0.6 * t) + 40 * rng.standard_normal(len(t)).cumsum() / SR
    phase = 2 * math.pi * np.cumsum(f) / SR
    stick = (np.sin(phase) > 0.6).astype(float)
    x = band(stick + 0.2 * np.sin(phase * 3), 150, 3500) * np.minimum(t / 0.1, 1) * np.minimum((sec - t) / 0.2, 1)
    save("door_creak", x, 0.7)


def door_chime():
    """Two-tone shop-door chime."""
    sec = 2.2
    out = np.zeros(int(sec * SR))
    for at, f in ((0.0, 1318.5), (0.45, 1046.5)):
        n = int(1.6 * SR)
        tt = np.arange(n) / SR
        tone = (np.sin(2 * math.pi * f * tt) + 0.3 * np.sin(2 * math.pi * f * 2.76 * tt)) * env_ad(n, 0.003, 0.5)
        place(out, tone, at)
    save("door_chime", out, 0.6)


def glass_door():
    sec = 0.9
    n = int(sec * SR)
    x = band(rng.standard_normal(n), 200, 2500) * env_ad(n, 0.01, 0.12)
    x += np.sin(2 * math.pi * 70 * np.arange(n) / SR) * env_ad(n, 0.005, 0.08)
    save("door_glass_shut", x, 0.7)


def bell():
    sec = 2.0
    n = int(sec * SR)
    tt = np.arange(n) / SR
    x = sum(a * np.sin(2 * math.pi * f * tt) * np.exp(-tt * d) for f, a, d in
            ((2490, 1, 2.2), (4130, 0.5, 3.5), (6020, 0.3, 5), (1270, 0.25, 1.8)))
    x *= np.minimum(tt / 0.002, 1)
    save("cashier_bell", x, 0.8)


def click():
    n = int(0.12 * SR)
    x = band(rng.standard_normal(n), 800, 6000) * env_ad(n, 0.0005, 0.008)
    save("switch_click", x, 0.8)


def dog_bark():
    sec = 3.0
    out = np.zeros(int(sec * SR))
    for at in (0.0, 0.45, 1.6):
        n = int(0.28 * SR)
        tt = np.arange(n) / SR
        f0 = 380 * np.exp(-tt * 4)
        src = np.sign(np.sin(2 * math.pi * np.cumsum(f0) / SR)) + 0.4 * rng.standard_normal(n)
        b = band(src, 400, 1800) * env_ad(n, 0.01, 0.08)
        place(out, b, at)
    out = band(out, 200, 1200)  # distance
    save("dog_bark_distant", out, 0.5)


def motorcycle():
    sec = 9.0
    t = t_axis(sec)
    dist = 1 / (1 + ((t - 4.5) / 1.8) ** 2)
    f = 42 * (1 + 0.06 * np.tanh((4.5 - t) / 1.0))  # doppler-ish drop
    phase = 2 * math.pi * np.cumsum(f) / SR
    eng = np.sign(np.sin(phase)) * 0.5 + np.sin(phase * 2) * 0.5
    x = band(eng + 0.3 * rng.standard_normal(len(t)), 60, 1500) * dist
    save("motorcycle_passby", x, 0.55)


def whisper():
    sec = 6.0
    t = t_axis(sec)
    x = band(noise(sec), 1500, 7000)
    syll = (0.5 + 0.5 * np.sin(2 * math.pi * 3.3 * t + 2 * np.sin(2 * math.pi * 0.7 * t))) ** 3
    gaps = (np.sin(2 * math.pi * 0.45 * t) > -0.3)
    save("whisper", x * syll * gaps, 0.45)


def radio_voice():
    """Murmured, unintelligible AM-radio 'voice' (formant babble) under static. Captions carry the words."""
    sec = 10.0
    t = t_axis(sec)
    f0 = 115 + 25 * np.sin(2 * math.pi * 0.9 * t) + 15 * np.sin(2 * math.pi * 2.3 * t)
    phase = 2 * math.pi * np.cumsum(f0) / SR
    pulse = (np.sin(phase) > 0.92).astype(float)
    syll = (0.5 + 0.5 * np.sin(2 * math.pi * 4.1 * t + 3 * np.sin(2 * math.pi * 0.6 * t))) ** 2
    words = (np.sin(2 * math.pi * 0.35 * t) > -0.5)
    v = band(pulse, 300, 900) * 0.8 + band(pulse, 1100, 2600) * 0.5
    v *= syll * words
    v = band(v, 300, 3000)  # AM radio bandwidth
    v += band(noise(sec), 300, 3500) * 0.35
    save("radio_voice", v, 0.6)


def stinger():
    sec = 3.5
    t = t_axis(sec)
    x = sum(np.sin(2 * math.pi * f * t) for f in (311, 329.6, 349.2, 466)) * np.exp(-t * 0.9)
    x += band(noise(sec), 2000, 8000) * np.exp(-t * 3) * 0.5
    save("stinger_soft", x * np.minimum(t / 0.4, 1), 0.5)


def footstep():
    n = int(0.18 * SR)
    x = band(rng.standard_normal(n), 150, 3000) * env_ad(n, 0.002, 0.03)
    x += np.sin(2 * math.pi * 80 * np.arange(n) / SR) * env_ad(n, 0.002, 0.03) * 0.5
    save("footstep_concrete", x, 0.6)


for fn in (crickets, wind, fluorescent_hum, fridge_hum, highway, tv_static, radio_static, drone, electric_buzz,
           door_creak, door_chime, glass_door, bell, click, dog_bark, motorcycle, whisper, radio_voice, stinger,
           footstep):
    fn()
knock()
knock("knock_heavy", (0.0, 0.5, 1.0, 1.25), heavy=2.0)
