"""Builds the real mountain ranges on the horizon from public elevation data.

Source: AWS Open Data "Terrain Tiles" (USGS 3DEP and others). For each resort this finds a valley floor with a
strong skyline down-valley, then writes to assets/ranges:
  <resort>.rng    "low high" as float32, then deflated uint16 heights over that span, 512 x 512
  <resort>_n.png  surface normal x and z, and concavity, 1024 x 1024
Samples cover the same square, 16 m apart in the image. -Z (image up) is down the ski run.
"""
import pathlib, subprocess, sys, zlib
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter
ROOT = pathlib.Path(__file__).parent.parent; OUT = ROOT / "assets/ranges"; CACHE = ROOT / ".tools/src/dem"
Z, N, STEP = 12, 1024, 16.0
PLACES = {"colorado": (39.07, -106.98, 14), "vermont": (44.53, -72.80, 12), "michigan": (47.42, -88.05, 10),
          "utah": (38.50, -109.27, 12), "california": (37.69, -119.13, 14), "alaska": (61.20, -145.55, 18)}

def tile(x, y):
    p = CACHE / f"{Z}_{x}_{y}.png"
    if not p.exists():
        p.parent.mkdir(parents=True, exist_ok=True)
        d = subprocess.run(["curl", "-sSfL", "--retry", "3", f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{Z}/{x}/{y}.png"], check=True, stdout=subprocess.PIPE).stdout
        p.write_bytes(d)
    a = np.asarray(Image.open(p).convert("RGB")).astype(float)
    return a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768

def build(name):
    lat, lon, span = PLACES[name]
    n = 2 ** Z; px = (lon + 180) / 360 * n; la = np.radians(lat); py = (1 - np.arcsinh(np.tan(la)) / np.pi) / 2 * n
    mpp = 156543.034 * np.cos(la) / n; half = int(np.ceil((span * 1000 + N * STEP * .75) / (mpp * 256)))
    x0, y0 = int(px) - half, int(py) - half
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(8) as e: t = list(e.map(lambda q: tile(x0 + q % (2 * half + 1), y0 + q // (2 * half + 1)), range((2 * half + 1) ** 2)))
    dem = np.vstack([np.hstack(t[r * (2 * half + 1):(r + 1) * (2 * half + 1)]) for r in range(2 * half + 1)])
    c = np.array([(py - y0) * 256, (px - x0) * 256]); smooth = gaussian_filter(dem, 3)
    # Score valley floors: open ahead for 2 km, high skyline from 3 to 7 km, walls to the sides.
    best = (-1e9,); r = np.random.default_rng(1)
    dist = np.arange(300, 7600, 150.0)
    for _ in range(5000):
        o = c + r.uniform(-span * 500, span * 500, 2) / mpp; h0 = map_coordinates(smooth, o[:, None], order=1)[0]
        head = r.uniform(0, 2 * np.pi); a = head + np.radians(np.linspace(-34, 34, 9))
        P = o[:, None, None] + np.stack([-np.cos(a), np.sin(a)])[..., None] * dist / mpp
        ang = np.degrees(np.arctan2(map_coordinates(smooth, P.reshape(2, -1), order=1).reshape(9, -1) - h0 - 60, dist))
        near = ang[:, dist < 2000].max(1); sky = ang[:, dist > 2600].max(1)
        s = np.minimum(sky, 13).mean() + sky.std() * .7 - np.maximum(near[2:7] - 1, 0).mean() * 1.6 - np.maximum(sky - 15, 0).mean()
        if s > best[0]: best = (s, o, head, h0)
    _, o, head, h0 = best
    g = (np.arange(N) - N / 2 + .5) * STEP; X, Y = np.meshgrid(g, g)          # Y down the image = uphill behind the skier
    east = X * np.cos(head) - Y * np.sin(head); north = -Y * np.cos(head) - X * np.sin(head)
    H = map_coordinates(dem, np.stack([o[0] - north / mpp, o[1] + east / mpp]).reshape(2, -1), order=3).reshape(N, N) - h0
    cav = np.clip(.5 + (H - gaussian_filter(H, 7)) / 60, 0, 1)
    OUT.mkdir(parents=True, exist_ok=True)
    low = H.reshape(N // 2, 2, N // 2, 2).mean((1, 3)); lo, hi = low.min(), low.max()
    q = np.clip((low - lo) / (hi - lo) * 65535, 0, 65535).astype("<u2")
    (OUT / f"{name}.rng").write_bytes(np.array([lo, hi], "<f4").tobytes() + zlib.compress(q.tobytes(), 9))
    gy, gx = np.gradient(H, STEP); nn = np.stack([-gx, np.ones_like(H), -gy], 2); nn /= np.linalg.norm(nn, axis=2, keepdims=True)
    Image.fromarray((np.stack([nn[..., 0] * .5 + .5, nn[..., 2] * .5 + .5, cav], 2) * 255).round().astype("u1")).save(OUT / f"{name}_n.png", optimize=True)
    print(name, "score %.1f relief %.0f..%.0f" % (best[0], lo, hi), (OUT / f"{name}.rng").stat().st_size >> 10, "KB", (OUT / f"{name}_n.png").stat().st_size >> 10, "KB", flush=True)
for nme in sys.argv[1:] or PLACES: build(nme)
