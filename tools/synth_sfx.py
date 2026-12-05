#!/usr/bin/env python3
"""RuneBlót sound effects, synthesised from scratch (no samples, no licences).

Run:  python3 tools/synth_sfx.py      -> assets/audio/*.ogg
Every sound is built from noise, partials and envelopes, then put in a small
room (a short convolution reverb) so nothing sounds dry and electronic.
Deterministic: the same seed gives the same files.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(1207)


# ---------------------------------------------------------------- helpers
def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def filt(x, kind, f, order=2):
    sos = signal.butter(order, f, btype=kind, fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def env(sec, attack, decay, curve=1.0):
    """Fast attack, exponential decay (decay = time to ~-60 dB)."""
    t = t_axis(sec)
    a = np.clip(t / max(attack, 1e-4), 0, 1) ** curve
    d = np.exp(-6.9 * np.maximum(t - attack, 0) / decay)
    return a * d


def sweep_bp(x, f_from, f_to, q=2.0, shape=None):
    """Band-pass whose centre glides from f_from to f_to (state-variable filter)."""
    n = len(x)
    if shape is None:
        shape = np.linspace(0, 1, n)
    fc = f_from * (f_to / f_from) ** shape
    y = np.zeros(n)
    low = band = 0.0
    damp = 1.0 / q
    for i in range(n):
        f = 2.0 * np.sin(np.pi * fc[i] / SR)
        high = x[i] - low - damp * band
        band += f * high
        low += f * band
        y[i] = band
    return y


def partials(sec, freqs, decays, amps):
    t = t_axis(sec)
    out = np.zeros_like(t)
    for f, d, a in zip(freqs, decays, amps):
        ph = rng.uniform(0, 2 * np.pi)
        out += a * np.sin(2 * np.pi * f * t + ph) * np.exp(-6.9 * t / d)
    return out


def thump(sec, f_hi, f_lo, decay):
    t = t_axis(sec)
    f = f_lo + (f_hi - f_lo) * np.exp(-t / (decay * 0.25))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-6.9 * t / decay)


def room(x, size=0.5, mix=0.18, dark=3500):
    """Small timber hall: decaying noise as impulse response; highs die first."""
    ir_len = 0.2 + size * 1.0
    t = t_axis(ir_len)
    bright = filt(noise(ir_len), "low", dark, 4) * np.exp(-6.9 * t / (ir_len * 0.35))
    warm = filt(noise(ir_len), "low", dark * 0.35, 4) * np.exp(-6.9 * t / ir_len)
    ir = bright * 0.5 + warm
    ir[: int(0.015 * SR)] = 0.0   # pre-delay: the first reflection
    wet = signal.fftconvolve(x, ir)[: len(x) + len(ir)]
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    wet *= np.sqrt(np.mean(dry ** 2) / (np.mean(wet ** 2) + 1e-12))   # same loudness, then mix
    return dry + mix * 1.6 * wet


def fade(x, fin=0.002, fout=0.03):
    a, b = int(fin * SR), int(fout * SR)
    x = x.copy()
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def trim(x, floor=0.0015):
    idx = np.where(np.abs(x) > floor * np.max(np.abs(x)))[0]
    return x[: idx[-1] + 1] if len(idx) else x


def save(name, x, peak=0.89, loop=False):
    x = np.asarray(x, dtype=np.float64)
    if not loop:
        x = fade(trim(x))
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    pcm = (x * 32767).astype(np.int16)
    os.makedirs(OUT, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    os.unlink(path)
    print(f"  {name:18s} {len(x) / SR:5.2f}s  {os.path.getsize(dst) // 1024:4d} KB")


# ---------------------------------------------------------------- sounds
def hit_metal(i):
    """Blade on iron boss / mail: bright inharmonic ring over a dull knock."""
    f0 = rng.uniform(620, 980)
    ratios = [1, 2.32, 3.91, 5.4, 7.83, 10.6]
    ring = partials(0.9, [f0 * r * rng.uniform(0.98, 1.02) for r in ratios],
                    [0.55, 0.42, 0.3, 0.22, 0.16, 0.1], [1, 0.7, 0.5, 0.35, 0.22, 0.12])
    click = filt(noise(0.9), "high", 2500) * env(0.9, 0.0005, 0.03)
    knock = filt(noise(0.9), "band", [180, 900]) * env(0.9, 0.001, 0.09) * 1.6
    return room(ring * 0.5 + click * 0.9 + knock, 0.35, 0.16)


def hit_flesh(i):
    """Axe into wood-and-leather and body: a thick, short, low smack."""
    body = thump(0.5, rng.uniform(130, 170), 48, 0.16) * 1.2
    smack = filt(noise(0.5), "band", [250, rng.uniform(1400, 2200)]) * env(0.5, 0.0008, 0.07)
    crunch = filt(noise(0.5), "band", [1500, 4500]) * env(0.5, 0.0005, 0.025) * 0.35
    return room(body + smack + crunch, 0.3, 0.14)


def swing(i):
    """Air cut by a blade: a band of noise rising and falling in pitch."""
    sec = rng.uniform(0.26, 0.34)
    n = noise(sec)
    s = np.sin(np.linspace(0, np.pi, len(n)))
    y = sweep_bp(n, rng.uniform(380, 480), rng.uniform(1700, 2300), q=3.0, shape=s)
    return room(y * s ** 1.6, 0.25, 0.1)


def bow(i):
    """String release: plucked low twang with a woody body."""
    f = rng.uniform(140, 175)
    t = t_axis(0.6)
    twang = signal.sawtooth(2 * np.pi * f * t * (1 + 0.04 * np.exp(-t * 30))) * np.exp(-6.9 * t / 0.22)
    twang = filt(twang, "low", 1800)
    snap = filt(noise(0.6), "band", [800, 3500]) * env(0.6, 0.0004, 0.02)
    whiz = sweep_bp(noise(0.6), 2600, 1100, q=4) * env(0.6, 0.03, 0.4) * 0.6
    return room(twang * 0.7 + snap + whiz, 0.25, 0.12)


def arrow_hit(i):
    """Point into a shield or a body: a hard, short thunk."""
    tk = thump(0.35, rng.uniform(260, 330), 120, 0.07)
    wood = partials(0.35, [rng.uniform(420, 520), rng.uniform(900, 1100)], [0.08, 0.05], [0.6, 0.3])
    tick = filt(noise(0.35), "high", 2000) * env(0.35, 0.0003, 0.012)
    return room(tk + wood + tick * 0.7, 0.25, 0.12)


def bolt(i):
    """The völva's rune bolt: a low airy hiss with a glassy shimmer."""
    sec = 0.7
    t = t_axis(sec)
    shimmer = sum(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * 6 * t)) for f in (660, 990, 1320)) / 3
    hiss = sweep_bp(noise(sec), 900, 3200, q=2.5)
    e = env(sec, 0.06, 0.6)
    return room((shimmer * 0.45 + hiss * 0.8) * e, 0.6, 0.3)


def death(i):
    """A fighter goes down: body fall, mail rattle, the weapon dropping."""
    sec = 1.1
    fall = thump(sec, 110, 40, 0.3) * 1.1
    dirt = filt(noise(sec), "low", 700) * env(sec, 0.002, 0.25)
    rattle = np.zeros(int(sec * SR))
    for k in range(9):
        at = int((0.05 + k * 0.025 + rng.uniform(0, 0.02)) * SR)
        r = filt(noise(0.08), "band", [2500, 7000]) * env(0.08, 0.0004, 0.04) * rng.uniform(0.2, 0.5)
        rattle[at: at + len(r)] += r
    drop = np.zeros(int(sec * SR))
    at = int(rng.uniform(0.28, 0.38) * SR)
    m = partials(0.5, [rng.uniform(1100, 1500), rng.uniform(2700, 3300)], [0.25, 0.15], [0.4, 0.2])
    drop[at: at + len(m)] += m[: len(drop) - at]
    return room(fall + dirt * 0.7 + rattle + drop * 0.6, 0.4, 0.18)


def lightning():
    """Odin's spear of light: a tearing crack, then thunder rolling away."""
    sec = 3.2
    crack = filt(noise(sec), "high", 900) * env(sec, 0.001, 0.12) * 1.6
    tear = np.zeros(int(sec * SR))
    for k in range(14):
        at = int(rng.uniform(0, 0.12) * SR)
        b = filt(noise(0.05), "high", 1500) * env(0.05, 0.0002, 0.02)
        tear[at: at + len(b)] += b * rng.uniform(0.4, 1)
    roll = filt(noise(sec), "low", 180) * env(sec, 0.12, 2.6, 0.5)
    roll *= 1 + 0.6 * np.sin(2 * np.pi * 2.3 * t_axis(sec)) * np.exp(-t_axis(sec))
    boom = thump(sec, 70, 28, 1.0) * 1.4
    return room(crack * 0.8 + tear * 0.6 + roll * 4.0 + boom * 1.2, 1.0, 0.3, dark=2500)


def roots():
    """Earth binds: deep groan of wood and soil, creaks working through it."""
    sec = 2.2
    t = t_axis(sec)
    groan = filt(noise(sec), "band", [60, 260]) * env(sec, 0.25, 1.9, 0.6) * 2.2
    creak = np.zeros_like(t)
    for k in range(5):
        at = rng.uniform(0.1, 1.3)
        f = rng.uniform(180, 320)
        length = rng.uniform(0.18, 0.35)
        tt = t_axis(length)
        c = signal.sawtooth(2 * np.pi * f * tt * (1 + 0.3 * tt)) * np.sin(np.pi * tt / length) ** 2
        c = filt(c, "band", [400, 2400]) * 0.5
        a = int(at * SR)
        creak[a: a + len(c)] += c[: len(creak) - a]
    return room(groan + creak, 0.8, 0.25, dark=2000)


def valkyrie():
    """A chooser of the slain descends: an airy chord swelling, bright and cold."""
    sec = 2.6
    t = t_axis(sec)
    chord = [220, 329.6, 440, 554.4, 659.3]
    pad = np.zeros_like(t)
    for f in chord:
        for det in (-0.6, 0, 0.6):
            vib = 1 + 0.004 * np.sin(2 * np.pi * rng.uniform(4.5, 5.5) * t)
            pad += np.sin(2 * np.pi * (f + det) * vib * t + rng.uniform(0, 6))
    pad = filt(pad, "low", 3000) / 15
    breath = filt(noise(sec), "band", [1500, 6000]) * 0.08
    e = np.clip(t / 0.7, 0, 1) ** 2 * np.exp(-6.9 * np.maximum(t - 0.9, 0) / 1.7)
    return room((pad + breath) * e, 1.0, 0.4)


def horn():
    """Ambush! A raider's horn: low, rough, with a falling end."""
    sec = 1.9
    t = t_axis(sec)
    f = 98 * (1 + 0.035 * np.clip(t / 0.15, 0, 1)) * (1 - 0.06 * np.clip((t - 1.3) / 0.5, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = signal.sawtooth(ph) + 0.5 * signal.sawtooth(2 * ph + 0.3)
    tone = filt(tone, "low", 900, 2) + 0.4 * filt(tone, "band", [500, 1200])
    rasp = filt(noise(sec), "band", [300, 1600]) * 0.08
    e = np.clip(t / 0.12, 0, 1) * np.clip((sec - t) / 0.35, 0, 1)
    return room((tone + rasp) * e, 1.0, 0.35, dark=2200)


def drum(i):
    """War drum: skin over a big hollow, felt beater."""
    sec = 1.2
    skin = thump(sec, rng.uniform(95, 110), 52, 0.7) * 1.3
    shell = partials(sec, [140, 228, 305], [0.4, 0.25, 0.18], [0.3, 0.18, 0.1])
    hit = filt(noise(sec), "low", 1200) * env(sec, 0.001, 0.06)
    return room(skin + shell + hit * 0.6, 0.7, 0.25, dark=2000)


def smash():
    """The berserker's two-hander into the ground: boom and flying dirt."""
    sec = 1.6
    boom = thump(sec, 90, 30, 0.6) * 1.6
    crash = filt(noise(sec), "low", 1500) * env(sec, 0.001, 0.35)
    debris = np.zeros(int(sec * SR))
    for k in range(18):
        at = int(rng.uniform(0.05, 0.8) * SR)
        p = filt(noise(0.04), "band", [900, 4000]) * env(0.04, 0.0003, 0.02) * rng.uniform(0.1, 0.35)
        debris[at: at + len(p)] += p
    return room(boom + crash + debris, 0.7, 0.22, dark=2500)


def fire():
    """Fire arrows land: a whump of flame and crackling."""
    sec = 1.8
    whump = filt(noise(sec), "low", 500) * env(sec, 0.04, 0.7) * 1.4
    roar = filt(noise(sec), "band", [300, 2000]) * env(sec, 0.08, 1.5) * 0.5
    crackle = np.zeros(int(sec * SR))
    for k in range(40):
        at = int(rng.uniform(0.05, 1.5) * SR)
        c = filt(noise(0.01), "high", 2500) * env(0.01, 0.0002, 0.006) * rng.uniform(0.2, 0.8)
        crackle[at: at + len(c)] += c
    return room(whump + roar + crackle, 0.5, 0.15)


def galdr():
    """A völva's chant takes hold: a low, beating drone of fifths."""
    sec = 2.4
    t = t_axis(sec)
    drone = sum(np.sin(2 * np.pi * f * t) for f in (110, 110.7, 165, 165.9, 220.4)) / 5
    drone = drone * (1 + 0.3 * np.sin(2 * np.pi * 3.1 * t))
    e = np.clip(t / 0.4, 0, 1) * np.exp(-6.9 * np.maximum(t - 1.0, 0) / 1.4)
    return room(filt(drone, "low", 1200) * e, 0.9, 0.35)


def loot():
    """Silver into the pouch: a few small chimes."""
    sec = 0.9
    out = np.zeros(int(sec * SR))
    for k, f in enumerate([2093, 2637, 3136]):
        at = int((k * 0.06 + rng.uniform(0, 0.015)) * SR)
        c = partials(0.6, [f, f * 2.76], [0.35, 0.18], [0.6, 0.2])
        out[at: at + len(c)] += c[: len(out) - at]
    jingle = filt(noise(sec), "high", 4000) * env(sec, 0.001, 0.2) * 0.25
    return room(out + jingle, 0.4, 0.2)


def gate():
    """The palisade gate swings: heavy timber creaking on its pegs."""
    sec = 2.0
    t = t_axis(sec)
    f = 95 + 40 * np.sin(np.pi * t / sec) + 6 * np.sin(2 * np.pi * 7 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    pulses = (np.sin(ph) > 0.97).astype(float)          # stick-slip: a train of clicks
    creak = filt(pulses, "band", [300, 1900], 2) * 3
    thud = np.zeros_like(t)
    th = thump(sec - 1.6, 120, 45, 0.3)
    a = int(1.6 * SR)
    thud[a: a + len(th)] = th[: len(thud) - a]
    e = np.clip(t / 0.1, 0, 1)
    return room(creak * e + thud * 1.2, 0.6, 0.2, dark=2400)


def victory():
    """Two drum beats and the horn rising."""
    sec = 2.8
    out = np.zeros(int(sec * SR))
    d1 = drum(0)
    out[: len(d1)] += d1[: len(out)] * 0.8
    out[int(0.32 * SR): int(0.32 * SR) + len(d1)] += d1[: len(out) - int(0.32 * SR)] * 0.8
    t = t_axis(1.9)
    f = 131 * (1 + 0.5 * np.clip((t - 0.3) / 0.12, 0, 1))      # a fourth up: c → f
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = filt(signal.sawtooth(ph) + 0.4 * signal.sawtooth(2 * ph), "low", 1300)
    e = np.clip(t / 0.08, 0, 1) * np.clip((1.9 - t) / 0.5, 0, 1)
    a = int(0.62 * SR)
    out[a: a + len(t)] += tone * e * 0.7
    return room(out, 1.0, 0.3, dark=2400)


def defeat():
    """A lone horn falling away."""
    sec = 2.6
    t = t_axis(sec)
    f = 110 * (1 - 0.16 * np.clip((t - 0.6) / 1.4, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = filt(signal.sawtooth(ph) + 0.4 * signal.sawtooth(2 * ph), "low", 800)
    e = np.clip(t / 0.25, 0, 1) * np.clip((sec - t) / 1.0, 0, 1)
    return room(tone * e, 1.0, 0.4, dark=1800)


def click():
    """A rune stone set down: soft wooden tick for buttons and toasts."""
    return room(partials(0.25, [880, 1760], [0.05, 0.03], [1, 0.3]) + filt(noise(0.25), "band", [800, 3000]) * env(0.25, 0.0003, 0.015), 0.2, 0.1)


# ---------------------------------------------------------------- ambience (seamless loops)
def loop_xfade(x, xf=1.5):
    n = int(xf * SR)
    head, body = x[:n], x[n:]
    w = np.linspace(0, 1, n)
    body[-n:] = body[-n:] * (1 - w) + head * w
    return body


def wind():
    sec = 24
    t = t_axis(sec + 1.5)
    base = filt(noise(sec + 1.5), "band", [120, 900])
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / 7.9) * np.sin(2 * np.pi * t / 3.3 + 1)
    whistle = sweep_bp(noise(sec + 1.5), 500, 900, q=9, shape=0.5 + 0.5 * np.sin(2 * np.pi * t / 6.1)) * 0.25
    return loop_xfade((base + whistle) * gust)


def sea():
    sec = 20
    t = t_axis(sec + 1.5)
    surf = np.zeros_like(t)
    for start in np.arange(0.0, sec + 1.5, 4.6):
        s = start + rng.uniform(-0.6, 0.6)
        tt = t - s
        swell = np.where(tt > 0, (tt / 1.4) ** 2 * np.exp(-tt / 1.0), 0)
        surf += np.clip(swell, 0, 1)
    wash = filt(noise(sec + 1.5), "low", 1400) * surf
    hiss = filt(noise(sec + 1.5), "band", [2000, 6000]) * surf ** 2 * 0.3
    bed = filt(noise(sec + 1.5), "low", 300) * 0.25
    return loop_xfade(wash + hiss + bed)


def campfire():
    sec = 12
    bed = filt(noise(sec + 1.5), "low", 600) * 0.3
    out = bed.copy()
    for k in range(260):
        at = int(rng.uniform(0, sec + 1.4) * SR)
        c = filt(noise(0.012), "high", 1800) * env(0.012, 0.0002, 0.008) * rng.uniform(0.2, 1.0) ** 2 * 3
        out[at: at + len(c)] += c[: len(out) - at]
    return loop_xfade(out)



def step(i):
    """A heavy boot on turf and grit: low thud, a short crunch."""
    thud = thump(0.3, rng.uniform(90, 120), 50, 0.07)
    crunch = filt(noise(0.3), "band", [rng.uniform(900, 1300), rng.uniform(3500, 5000)]) * env(0.3, 0.004, 0.06) * 0.45
    scuff = filt(noise(0.3), "band", [300, 900]) * env(0.3, 0.01, 0.09) * 0.4
    return room(thud + crunch + scuff, 0.15, 0.06)


def fight_music():
    """A loop for the fight: war drums at 84 bpm over a low bowed drone (D and A)."""
    bpm = 84.0
    beat = 60.0 / bpm
    bars = 8
    n = int(round(bars * 4 * beat * SR))
    out = np.zeros(n)

    def put(x, at, gain):
        a = int(at * SR) % n
        idx = (np.arange(len(x)) + a) % n
        np.add.at(out, idx, x * gain)

    big = [drum(0), drum(1)]
    frame = []
    for k in range(3):
        f = thump(0.4, rng.uniform(210, 240), 150, 0.12) + filt(noise(0.4), "band", [600, 3000]) * env(0.4, 0.001, 0.05) * 0.5
        frame.append(f)
    for bar in range(bars):
        t0 = bar * 4 * beat
        put(big[bar % 2], t0, 1.0)
        put(big[(bar + 1) % 2], t0 + 2 * beat, 0.85)
        if bar % 2 == 1:
            put(big[0], t0 + 3.5 * beat, 0.6)
        for b in (1, 3):
            put(frame[b % 3], t0 + b * beat, 0.45)
        if bar >= 4:   # the second half drives harder
            for b in (0.5, 1.5, 2.5, 3.5):
                put(frame[2], t0 + b * beat, 0.22)
    t = np.arange(n) / SR
    drone = np.zeros(n)
    for f, a in ((73.42, 1.0), (110.0, 0.6), (146.83, 0.3)):   # D2, A2, D3
        cycles = round(f * n / SR)            # whole cycles: seamless loop
        ff = cycles * SR / n
        drone += a * signal.sawtooth(2 * np.pi * ff * t + rng.uniform(0, 6))
    drone = filt(drone, "low", 520, 2)
    swell = 0.65 + 0.35 * np.sin(2 * np.pi * t / (n / SR) * 2 - np.pi / 2)
    out = out / (np.max(np.abs(out)) + 1e-9) + drone / np.max(np.abs(drone)) * 0.22 * swell
    return out


def main():
    print("RuneBlót sfx →", os.path.abspath(OUT))
    for i in range(4):
        save(f"hit_metal_{i}", hit_metal(i))
        save(f"hit_flesh_{i}", hit_flesh(i))
    for i in range(3):
        save(f"swing_{i}", swing(i))
        save(f"arrow_hit_{i}", arrow_hit(i))
        save(f"death_{i}", death(i))
    for i in range(2):
        save(f"bow_{i}", bow(i))
        save(f"bolt_{i}", bolt(i))
        save(f"drum_{i}", drum(i))
    save("lightning", lightning())
    save("roots", roots())
    save("valkyrie", valkyrie())
    save("horn", horn())
    save("smash", smash())
    save("fire", fire())
    save("galdr", galdr())
    save("loot", loot())
    save("gate", gate())
    save("victory", victory())
    save("defeat", defeat())
    save("click", click())
    for i in range(4):
        save(f"step_{i}", step(i))
    save("mus_fight", fight_music(), peak=0.8, loop=True)
    save("amb_wind", wind(), peak=0.6, loop=True)
    save("amb_sea", sea(), peak=0.6, loop=True)
    save("amb_fire", campfire(), peak=0.5, loop=True)


if __name__ == "__main__":
    main()
