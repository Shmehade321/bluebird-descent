# Copyright (c) 2026 Shmehade321. All rights reserved, not under the GPL: see LICENSING.md.
"""Synthesises every sound and music track in the game into assets/audio/*.ogg."""
import pathlib
from concurrent.futures import ProcessPoolExecutor
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

OUT = pathlib.Path(__file__).parent.parent / "assets/audio"
SR = 44100
def t_(d): return np.arange(int(d * SR)) / SR
def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x, axis=0)
def noise(d, seed): return np.random.default_rng(seed).normal(size=int(d * SR))
def env(n, a, r):
    e = np.ones(n); a, r = min(int(a * SR), n // 2), min(int(r * SR), n // 2)
    if a: e[:a] = np.linspace(0, 1, a)
    if r: e[-r:] *= np.linspace(1, 0, r) ** 1.5
    return e
def loopable(x, fade=.5):
    n = int(fade * SR); w = np.linspace(0, 1, n)
    w = w[:, None] if x.ndim > 1 else w
    y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w); return y
def save(name, x, peak=.85):
    x = np.asarray(x, float); x = x / np.abs(x).max() * peak
    with sf.SoundFile(OUT / f"{name}.ogg", "w", SR, 1 if x.ndim == 1 else 2, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(x), 16384): f.write(x[i:i + 16384])            # large single writes crash libvorbis on Windows
    return name

def sfx():
    r = []
    st = lambda d, s: np.stack([noise(d, s), noise(d, s + 1)], 1)
    t = t_(8.5); w = filt(st(8.5, 1), "bandpass", [140, 900]) + .35 * filt(st(8.5, 3), "bandpass", [900, 3200])
    r.append(save("wind", loopable(w * (1 + .25 * np.sin(2 * np.pi * t * .24) + .12 * np.sin(2 * np.pi * t * .71))[:, None]), .7))
    g = np.interp(t_(5.5), np.arange(0, 5.5, .012), np.random.default_rng(5).uniform(.55, 1, len(np.arange(0, 5.5, .012))))
    r.append(save("glide", loopable(filt(noise(5.5, 6), "bandpass", [500, 2600]) * g), .6))
    g2 = np.interp(t_(5.5), np.arange(0, 5.5, .006), np.random.default_rng(8).uniform(.2, 1, len(np.arange(0, 5.5, .006))))
    r.append(save("carve", loopable(filt(noise(5.5, 9), "bandpass", [1700, 7500]) * g2 + .5 * filt(noise(5.5, 10), "bandpass", [250, 700]) * g2), .7))
    r.append(save("powder", loopable(filt(noise(5.5, 12), "lowpass", 620, 3) * g), .7))
    t = t_(6.5); a = filt(st(6.5, 14), "lowpass", 130, 4) * 3 + filt(st(6.5, 16), "bandpass", [130, 420]) * .5
    r.append(save("avalanche", loopable(a * (1 + .3 * np.sin(2 * np.pi * t * 1.3 + np.sin(t * 2.2)))[:, None]), .95))
    t = t_(1.6)
    r.append(save("grind", loopable(filt(noise(1.6, 18), "bandpass", [2200, 5200]) * .4 + sum(np.sin(2 * np.pi * f * t + np.sin(t * 40)) * .1 for f in (810, 1290, 2110)), .3), .5))
    t = t_(.45); r.append(save("land", np.sin(2 * np.pi * (95 * t - 70 * t * t)) * np.exp(-t * 13) + filt(noise(.45, 20), "lowpass", 1500) * np.exp(-t * 16) * .7))
    t = t_(1.3); th = lambda t0, f: np.where(t > t0, np.sin(2 * np.pi * f * (t - t0)) * np.exp(-np.maximum(t - t0, 0) * 17), 0)
    r.append(save("crash", th(0, 80) + .7 * th(.22, 70) + .5 * th(.5, 60) + filt(noise(1.3, 21), "bandpass", [300, 3500]) * np.exp(-t * 3.2) * .55))
    t = t_(.28); r.append(save("gate", filt(noise(.28, 22), "bandpass", [900, 4200]) * np.exp(-t * 60) * 1.2 + np.sin(2 * np.pi * 340 * t) * np.exp(-t * 28) * .7 + np.sin(2 * np.pi * 905 * t) * np.exp(-t * 40) * .3))
    t = t_(.4); r.append(save("jump", filt(noise(.4, 23), "bandpass", [500, 2800]) * np.sin(np.pi * np.minimum(t / .4, 1)) ** 2, .6))
    def tone(f, d, dec, h=(1, .3, .1)): tt = t_(d); return sum(a * np.sin(2 * np.pi * f * (i + 1) * tt) for i, a in enumerate(h)) * np.exp(-tt * dec) * env(len(tt), .003, .05)
    r.append(save("beep", tone(660, .22, 9), .6)); r.append(save("go", tone(1320, .6, 5), .65))
    r.append(save("ui_move", tone(1150, .06, 60, (1,)), .25)); r.append(save("ui_ok", np.concatenate([tone(740, .07, 20), tone(1110, .2, 16)]), .4)); r.append(save("ui_back", np.concatenate([tone(740, .07, 20), tone(494, .18, 18)]), .4))
    r.append(save("split_good", np.concatenate([tone(988, .09, 10), tone(1319, .3, 9)]), .5)); r.append(save("split_bad", np.concatenate([tone(440, .1, 10), tone(349, .3, 9)]), .5))
    r.append(save("trick", np.concatenate([tone(f, .07, 9) for f in (784, 988, 1175)] + [tone(1568, .4, 7)]), .5)); r.append(save("ring", tone(1047, .7, 6, (1, .5, .25, .12)) + tone(1568, .7, 6), .5))
    d = 6.5; cr = np.random.default_rng(30); x = np.zeros((int(d * SR), 2)); tt = t_(d)
    for i in range(70):                                              # crowd: many wavering formant voices plus cowbells
        f = cr.uniform(180, 480); ph = np.cumsum(f * (1 + .04 * np.sin(2 * np.pi * cr.uniform(.3, 2) * tt + cr.uniform(0, 6)))) / SR
        v = np.sign(np.sin(2 * np.pi * ph)) * np.clip(np.sin(2 * np.pi * cr.uniform(.12, .4) * tt + cr.uniform(0, 6)), 0, 1); p = cr.uniform(0, 1); x += np.stack([v * (1 - p), v * p], 1)
    x = filt(x, "bandpass", [450, 1900]) + filt(st(d, 31), "bandpass", [600, 2600]) * 1.6
    bell = tone(540, .25, 14, (1, 0, .6, 0, .5)) + tone(800, .25, 14) * .6
    for i in range(46):
        k = cr.integers(0, len(x) - len(bell)); p = cr.uniform(0, 1); x[k:k + len(bell)] += np.stack([bell * (1 - p), bell * p], 1) * cr.uniform(.6, 1.8)
    r.append(save("crowd", loopable(x), .7))
    return r

# ---------------------------------------------------------------- music
A4 = 440.0
def hz(n): return A4 * 2 ** ((n - 69) / 12)
def saw(f, t, det=0.0): return sum(((f * 2 ** (c / 1200) * t + k * .37) % 1) * 2 - 1 for k, c in enumerate((-det, 0, det) if det else (0,)))
def reverb(x, sec, seed, mix):
    n = int(sec * SR); ir = np.random.default_rng(seed).normal(size=(n, 2)) * np.exp(-np.linspace(0, 7, n))[:, None]
    ir = filt(ir, "lowpass", 5200); ir /= np.sqrt((ir ** 2).sum(0)); w = np.stack([fftconvolve(x[:, c], ir[:, c]) for c in (0, 1)], 1); return x, w * mix
class Song:
    """Notes that ring past the end wrap to the start, so every track loops without a seam."""
    def __init__(s, bpm, bars): s.b = 60 / bpm; s.n = int(round(bars * 4 * s.b * SR)); s.x = {}
    def put(s, bus, beat, y, gain=1.0, pan=0.0):
        b = s.x.setdefault(bus, np.zeros((s.n, 2))); k = int(beat * s.b * SR) % s.n; y = y[:s.n] * gain
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4); m = min(len(y), s.n - k)
        b[k:k + m, 0] += y[:m] * l; b[k:k + m, 1] += y[:m] * r
        if m < len(y): b[:len(y) - m, 0] += y[m:] * l; b[:len(y) - m, 1] += y[m:] * r
    def mix(s, wet):
        out = np.zeros((s.n, 2))
        for i, (bus, x) in enumerate(s.x.items()):
            d, w = reverb(x, 2.4, 50 + i, wet.get(bus, 0)); out += d; k = w.shape[0]
            for a in range(0, k, s.n): seg = w[a:a + s.n]; out[:len(seg)] += seg
        return np.tanh(out / np.abs(out).max() * 1.7)
def pad(n, d, bright=1200): t = t_(d); return filt(sum(saw(hz(k), t, 9) for k in n), "lowpass", bright) * env(len(t), .5, .8) * .10
def pluck(n, d=.5, b=9, bright=3200): t = t_(d); return filt(saw(hz(n), t, 5) * np.exp(-t * b), "lowpass", bright) * env(len(t), .002, .05) * .3
def keys(n, d=2.2): t = t_(d); f = hz(n); return (np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t * 5) * np.sin(2 * np.pi * f * 2 * t)) + .25 * np.sin(2 * np.pi * f * 3 * t) * np.exp(-t * 6)) * np.exp(-t * 2.0) * env(len(t), .004, .2) * .4
def lead(n, d): t = t_(d); v = 1 + .004 * np.sin(2 * np.pi * 5.3 * t) * np.clip(t * 3, 0, 1); return filt(saw(hz(n) * v, t, 7), "lowpass", 2600) * env(len(t), .02, .12) * .13
def bass(n, d): t = t_(d); f = hz(n); return np.tanh(filt(saw(f, t), "lowpass", 420) * 1.6 + np.sin(2 * np.pi * f * t)) * env(len(t), .004, .04) * .42
def kick(): t = t_(.38); return np.sin(2 * np.pi * (46 * t + 9.5 * (1 - np.exp(-t * 32)) / 2)) * np.exp(-t * 9)
def snare(): t = t_(.28); return filt(noise(.28, 40), "bandpass", [900, 8000]) * np.exp(-t * 17) * .6 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 24) * .5
def hat(o=False): d = .22 if o else .06; t = t_(d); return filt(noise(d, 41), "highpass", 7500) * np.exp(-t * (16 if o else 60)) * .3

def music_menu():
    s = Song(82, 24); ch = [(45, [57, 60, 64, 67]), (41, [57, 60, 65, 69]), (48, [55, 60, 64, 67]), (43, [55, 59, 62, 67])]
    mel = {8: [(0, 76, 2), (2, 79, 1), (3, 77, 1)], 9: [(0, 76, 3), (3, 72, 1)], 10: [(0, 74, 2), (2, 76, 2)], 11: [(0, 71, 4)], 12: [(0, 76, 2), (2, 81, 2)], 13: [(0, 79, 2), (2, 77, 2)], 14: [(0, 76, 3), (3, 74, 1)], 15: [(0, 74, 4)],
           16: [(0, 81, 2), (2, 79, 2)], 17: [(0, 77, 3), (3, 76, 1)], 18: [(0, 79, 2), (2, 76, 2)], 19: [(0, 74, 4)]}
    for bar in range(24):
        root, c = ch[bar % 4]; b = bar * 4; s.put("pad", b, pad(c, 4.6 * s.b, 900 + 500 * (bar >= 8)))
        s.put("bass", b, bass(root - 12, 3.4 * s.b), .5 if bar >= 4 else .25)
        for i, k in enumerate([0, 2, 1, 3, 2, 3, 1, 2]): s.put("keys", b + i * .5, keys(c[k] + 12 * (i % 3 == 0)), .34 + .1 * (i == 0), (-.5, .5)[i % 2] * .7)
        for bt, n, d in mel.get(bar, []): s.put("lead", b + bt, keys(n, 3.0), .75, .1)
        if bar >= 8 and bar < 22:
            s.put("drum", b, kick(), .55); s.put("drum", b + 2.5, kick(), .35); s.put("drum", b + 2, snare(), .20)
            for i in range(8): s.put("drum", b + i * .5, hat(), .22 + .12 * (i % 2), .3)
    return save("music_menu", s.mix(dict(pad=.5, keys=.6, lead=.8, drum=.15)), .8)

def drive(name, bpm, prog, scale_lead, dark, seed):
    bars = 32; s = Song(bpm, bars); r = np.random.default_rng(seed)
    for bar in range(bars):
        root, c = prog[(bar // (1 if not dark else 2)) % len(prog)]; b = bar * 4; sec = bar // 8
        full = sec in (1, 3); s.put("pad", b, pad(c, 4.3 * s.b, 1100 + 900 * full), 1.0)
        pat = [0, 1, 2, 3, 2, 1, 3, 2, 0, 2, 1, 3, 2, 3, 1, 2]
        for i in range(16):
            if sec != 2 or i % 4 != 3: s.put("arp", b + i * .25, pluck(c[pat[i]] + 12, .4, 11, 1800 + 260 * sec + 900 * (i % 4 == 0)), .55 + .2 * (i % 4 == 0), .55 * (-1) ** i)
        for i in range(8):
            if sec == 0 and bar < 4 and i % 4: continue
            s.put("bass", b + i * .5, bass(root - 12 + (12 if i in (3, 7) and full else 0), .44 * s.b), .75)
        if sec != 2 or bar % 8 >= 4:
            for q in ((0, 1, 2, 3) if not dark else (0, 1.5, 2.5)): s.put("drum", b + q, kick(), .95)
            for q in ((1, 3) if not dark else (2,)): s.put("drum", b + q, snare(), .62)
        for i in range(16 if full else 8): s.put("drum", b + i * (.25 if full else .5), hat(i % 4 == 2 and full), .30 + .18 * (i % 2 == 0), .25)
        if bar % 8 == 7: [s.put("drum", b + 3 + i * .25, snare(), .3 + .13 * i) for i in range(4)]
        if full:
            for bt, deg, d in scale_lead[bar % 8]: s.put("lead", b + bt, lead(deg, d * s.b), 1.0, -.1)
    return save(name, s.mix(dict(pad=.35, arp=.35, lead=.55, drum=.08)), .8)
def music_ride():
    p = [(40, [59, 64, 67, 71]), (36, [60, 64, 67, 72]), (43, [59, 62, 67, 71]), (38, [57, 62, 66, 69])]
    L = [[(0, 83, 1.5), (1.5, 81, .5), (2, 79, 2)], [(0, 76, 1), (1, 79, 1), (2, 84, 2)], [(0, 83, 1.5), (1.5, 81, .5), (2, 79, 1), (3, 74, 1)], [(0, 78, 3), (3, 81, 1)],
         [(0, 83, 1), (1, 86, 1), (2, 88, 2)], [(0, 84, 1.5), (1.5, 83, .5), (2, 79, 2)], [(0, 81, 1), (1, 83, 1), (2, 79, 2)], [(0, 78, 2), (2, 74, 2)]]
    return drive("music_ride", 126, p, L, False, 60)
def music_night():
    p = [(38, [57, 62, 65, 69]), (34, [58, 62, 65, 70]), (41, [57, 60, 65, 69]), (36, [55, 60, 64, 67])]
    L = [[(0, 74, 3), (3, 77, 1)], [(0, 81, 2), (2, 79, 2)], [(0, 77, 3), (3, 76, 1)], [(0, 74, 4)], [(0, 77, 3), (3, 81, 1)], [(0, 84, 2), (2, 81, 2)], [(0, 79, 2), (2, 76, 2)], [(0, 72, 2), (2, 76, 2)]]
    return drive("music_night", 138, p, L, True, 61)
def music_win():
    s = Song(100, 5)
    for b, c in ((0, [55, 59, 62, 67]), (2, [60, 64, 67, 72]), (4, [62, 66, 69, 74]), (6, [67, 71, 74, 79])): s.put("pad", b, pad(c, (2.3 if b < 6 else 6) * s.b, 2600), 1.4); [s.put("arp", b + i * .25, pluck(c[i % 4] + 12, .6, 6), .7, .4 * (-1) ** i) for i in range(8)]
    for b, n, d in ((0, 79, .7), (.75, 79, .25), (1, 83, 1), (2, 84, 1), (3, 88, 1), (4, 86, 1.8), (6, 91, 4)): s.put("lead", b, lead(n, d * s.b), 1.4)
    for b in (0, 2, 4, 6): s.put("drum", b, kick()); s.put("drum", b + 1, snare(), .5)
    x = s.mix(dict(pad=.5, arp=.5, lead=.6)); x *= env(len(x), 0, 2.0)[:, None]; return save("win", x, .8)

def run(f): return globals()[f]()
if __name__ == "__main__":
    with ProcessPoolExecutor(5) as ex: print(list(ex.map(run, ["sfx", "music_menu", "music_ride", "music_night", "music_win"])))
