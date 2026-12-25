"""Turns Poly Haven HDRIs (CC0) into the game's sky panoramas.

usage: make_skies.py <folder with .hdr files>. Writes assets/skies/<mood>.webp: the upper half of the sky, 4096 x 1024,
turned so the sun sits at u = 0.5. Each channel is stored as L / (1 + L) after exposure, so highlights survive in 8 bits.
"""
import pathlib, sys, json
import numpy as np
from PIL import Image
OUT = pathlib.Path(__file__).parent.parent / "assets/skies"; OUT.mkdir(parents=True, exist_ok=True)
MOODS = {"bluebird": ("kloofendal_48d_partly_cloudy_puresky", .55), "morning": ("qwantani_morning_puresky", .60), "golden": ("qwantani_late_afternoon_puresky", .55),
         "sunset": ("qwantani_sunset_puresky", .45), "overcast": ("kloofendal_overcast_puresky", .70)}

def read_hdr(p):
    b = p.read_bytes(); i = b.index(b"\n\n") + 2; j = b.index(b"\n", i); _, h, _, w = b[i:j].split(); h, w = int(h), int(w)
    d = np.frombuffer(b, "u1", offset=j + 1); out = np.empty((h, w, 4), "u1"); k = 0
    for y in range(h // 2 + 8):
        assert d[k] == 2 and d[k + 1] == 2; k += 4
        for c in range(4):
            x = 0
            while x < w:
                n = int(d[k])
                if n > 128: out[y, x:x + n - 128, c] = d[k + 1]; x += n - 128; k += 2
                else: out[y, x:x + n, c] = d[k + 1:k + 1 + n]; x += n; k += n + 1
    o = out[:h // 2].astype(np.float32); return o[..., :3] * np.exp2(o[..., 3:] - 136.0)

for mood, (name, target) in MOODS.items():
    a = read_hdr(pathlib.Path(sys.argv[1]) / f"{name}.hdr"); h, w, _ = a.shape; lum = a @ np.array([.2126, .7152, .0722], np.float32)
    el = (1 - (np.arange(h) + .5) / h) * 90; peak = lum > lum.max() * .5 if mood != "overcast" else lum >= np.quantile(lum, .995)
    ys, xs = np.nonzero(peak); ang = np.angle(np.exp(2j * np.pi * xs / w).mean()) % (2 * np.pi); sx = int(ang / 2 / np.pi * w); elev = float(el[ys].mean())
    a = np.roll(a, w // 2 - sx, 1); lum = np.roll(lum, w // 2 - sx, 1); a *= target / np.median(lum[:int(h * .95)])
    a = np.minimum(a, 30.0)
    band = a[int(h * .93):int(h * .985)].reshape(-1, w, 3); ahead = band[:, w * 3 // 10:w * 7 // 10].mean((0, 1)); top = a[:h // 4].mean((0, 1))
    if mood == "overcast": a = (a + np.roll(a, 1, 1) + np.roll(a, 1, 0) + np.roll(a, (1, 1), (0, 1))) / 4
    e = a / (1 + a); e = np.clip(e * 255 + np.random.default_rng(1).uniform(-.5, .5, e.shape[:2])[..., None], 0, 255).astype("u1")
    f = OUT / f"{mood}.webp"
    if mood == "overcast": Image.fromarray(e[::2, ::2]).save(f, lossless=True, method=6)      # soft greys show every compression block
    else: Image.fromarray(e).save(f, quality=93, method=6)
    print(mood, a.shape, "sun elevation %.1f" % elev, "horizon", ahead.round(2), "top", top.round(2), f.stat().st_size >> 10, "KB", flush=True)
