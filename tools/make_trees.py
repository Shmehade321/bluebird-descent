# Copyright (c) 2026 Shmehade321. All rights reserved, not under the GPL: see LICENSING.md.
"""Turns Poly Haven's scanned firs (CC0, millions of triangles) into cheap game trees.

usage: make_trees.py <folder with fir_tree_01/ and fir_sapling_medium/>. For each tree writes
  assets/trees/<name>.webp      colour and coverage of about a hundred branch cards
  assets/trees/<name>_n.webp    object-space normal, and how much sky each spot sees (where snow settles)
  assets/models/<name>_0.bbm    the cards and trunk
and one shared atlas of 8 views per tree for the distance: assets/trees/far.webp, far_n.webp, <name>_1.bbm
"""
import json, pathlib, sys
import numpy as np
from PIL import Image
from scipy.ndimage import maximum_filter, gaussian_filter, distance_transform_edt
import make_models as mm
ROOT = pathlib.Path(__file__).parent.parent; OUT = ROOT / "assets/trees"; OUT.mkdir(exist_ok=True)
SRC = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".tools/src/ph"
unit = mm.unit
#        name        asset, mesh, height in game
TREES = [("spruce_a", "fir_sapling_medium", 0, 13.5), ("spruce_b", "fir_sapling_medium", 1, 12.0), ("pine_a", "fir_tree_01", 0, 14.5), ("sapling_a", "fir_sapling_medium", 2, 5.0)]
ATLAS = {"spruce_a": 2048, "spruce_b": 2048, "pine_a": 2048, "sapling_a": 1024}
FAR = (224, 448)

def load(asset, mesh):
    g = json.loads((SRC / asset / f"{asset}.gltf").read_text()); raw = np.memmap(SRC / asset / g["buffers"][0]["uri"], "u1", "r")
    def acc(i):
        a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0); n = a["count"] * k * np.dtype(t).itemsize; return np.frombuffer(raw[o:o + n].tobytes(), t).reshape(-1, k)
    parts = []
    for p in g["meshes"][mesh]["primitives"]:
        m = g["materials"][p["material"]]; at = p["attributes"]; tex = g["images"][g["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["uri"]
        parts.append((m["name"], acc(at["POSITION"]).astype("f4"), acc(at["NORMAL"]).astype("f4"), (acc(at[next(k for k in at if k.startswith("TEXCOORD"))]).astype("f4") if any(k.startswith("TEXCOORD") for k in at) else np.full((g["accessors"][at["POSITION"]]["count"], 2), .05, "f4")), acc(p["indices"]).reshape(-1, 3).astype("i8"), np.asarray(Image.open(SRC / asset / tex).convert("RGB"))))
    return parts

def samples(parts, scale, trunk, rng):
    """Points spread over every triangle: position, normal, colour."""
    P, N, C = [], [], []
    for name, p, n, uv, f, tex in parts:
        if ("trunk" in name) != trunk: continue
        a, b, c = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]; area = np.linalg.norm(np.cross(b - a, c - a), axis=1) * .5 * scale ** 2
        k = np.maximum(1, np.minimum(400, np.ceil(area / .006 ** 2))).astype(int) if (area.mean() > 2e-5) else np.full(len(f), 2)
        i = np.repeat(np.arange(len(f)), k); u = rng.random((len(i), 2), "f4"); s = u.sum(1) > 1; u[s] = 1 - u[s]; w = np.stack([1 - u.sum(1), u[:, 0], u[:, 1]], 1).astype("f4")
        mix = lambda q: sum(q[f[i, j]] * w[:, j:j + 1] for j in range(3))
        t = mix(uv) % 1.0; h, wd = tex.shape[:2]; P.append(mix(p) * scale); N.append(mix(n)); C.append(tex[(t[:, 1] * (h - 1)).astype(int), (t[:, 0] * (wd - 1)).astype(int)])
    return np.vstack(P), unit(np.vstack(N)), np.vstack(C).astype("f4") / 255

def sky(P):
    """1 where nothing hangs above, 0 deep under other branches."""
    cell = .07; lo = P.min(0); ix = ((P[:, [0, 2]] - lo[[0, 2]]) / cell).astype(int); shape = ix.max(0) + 1
    top = np.full(shape, -1e9, "f4"); np.maximum.at(top, (ix[:, 0], ix[:, 1]), P[:, 1])
    # Layered: compare with the top of the same column inside a 1.1 m slab, so every tier of branches catches snow.
    slab = .55; k = ((P[:, 1] - lo[1]) / slab).astype(int); ny = k.max() + 2; t = np.full((ny, *shape), -1e9, "f4"); np.maximum.at(t, (k, ix[:, 0], ix[:, 1]), P[:, 1])
    here = t[k, ix[:, 0], ix[:, 1]]; above = t[np.minimum(k + 1, ny - 1), ix[:, 0], ix[:, 1]]; above = np.where(above > P[:, 1] + .35, -1e9, above)
    return np.clip(1 - (np.maximum(here, above) - P[:, 1]) / .085, 0, 1)

def splat(P, N, C, S, right, up, toward, x0, y0, w, h, px):
    """Orthographic picture of the points, 2x supersampled. Returns rgba, normal+snow."""
    W, H = int(w) * 2, int(h) * 2; x = ((P @ right - x0) / px * 2).astype(int); y = ((y0 - P @ up) / px * 2).astype(int); d = P @ toward
    ok = (x >= 0) & (x < W) & (y >= 0) & (y < H); i = np.nonzero(ok)[0]; i = i[np.argsort(d[i])]                  # nearest is written last
    idx = y[i] * W + x[i]; a = np.zeros(W * H, "f4"); a[idx] = 1; c = np.zeros((W * H, 3), "f4"); c[idx] = C[i]; n = np.zeros((W * H, 3), "f4"); n[idx] = N[i]; s = np.zeros(W * H, "f4"); s[idx] = S[i]
    a = a.reshape(H, W); hole = maximum_filter(a, 3) * (gaussian_filter(a, 1.0) > .34); k = distance_transform_edt(a < .5, return_indices=True)[1]; near = lambda q: q.reshape(H, W, -1)[k[0], k[1]]
    a = np.maximum(a, hole); down = lambda q: q.reshape(H // 2, 2, W // 2, 2, -1).mean((1, 3))
    return np.concatenate([down(near(c)), down(a[..., None])], 2), np.concatenate([down(near(n)), down(near(s))], 2)

def save(img, path, normal=False):
    if normal: img = np.concatenate([img[..., :3] * .5 + .5, img[..., 3:]], 2)
    Image.fromarray((np.clip(img, 0, 1) * 255).round().astype("u1")).save(path, quality=92, method=5, exact=True)

def build(row, name, asset, mesh, height):
    far = np.zeros((FAR[1], FAR[0] * 8, 4), 'f4'); far_n = far.copy()
    rng = np.random.default_rng(row + 1); parts = load(asset, mesh); top = max(p.max(0)[1] for _, p, *_ in parts); k = height / top
    P, N, C = samples(parts, k, False, rng); base = np.array([0, 0, 0], "f4")
    tp = samples(parts, k, True, rng) if any("trunk" in p[0] for p in parts) else None
    S = sky(P); rad = np.hypot(P[:, 0], P[:, 2]); band = np.clip((P[:, 1] / height * 24).astype(int), 0, 23); edge = np.array([np.quantile(rad[band == b], .93) if (band == b).sum() > 50 else 1.0 for b in range(24)])
    C = C * np.array([.74, .80, .80]) * np.clip(.30 + .80 * (rad / np.maximum(edge[band], .15)) ** .8, .3, 1.08)[:, None]      # darker towards the trunk
    out = unit(P * np.array([1, 0, 1]) + np.array([0, .35, 0])); flip = np.sign(np.einsum("ij,ij->i", N, out)); flip[flip == 0] = 1; Nf = unit(N * flip[:, None] * .55 + out * .75)
    az = np.arctan2(P[:, 2], P[:, 0]); y = P[:, 1] + .16 * np.sin(P[:, 0] * 5.1 + 1.3 * np.sin(P[:, 2] * 7.3)) * np.sin(P[:, 2] * 4.3 + P[:, 1] * 6.7); az = az + .22 * np.sin(rad * 6.1 + P[:, 1] * 5.3); lim = P[:, 1].min() - 1; lo = np.quantile(y, .002)
    tiers = max(6, int(round(height * .62))) + 1; edges = lo + (height - lo) * np.linspace(0, 1, tiers + 1) ** .92; cards = []
    for t in range(tiers):
        u = t / (tiers - 1); wed = max(3, int(round(8 * (1 - u) + 2))) if t < tiers - 1 else 1; off = rng.uniform(0, 6.28)
        inn = (y >= (edges[t] if t else lim)) & (y < (edges[t + 1] if t < tiers - 1 else 1e9)); q = np.nonzero(inn)[0]; w = (((az[q] + off) % (2 * np.pi)) / (2 * np.pi) * wed).astype(int)
        for j in range(wed):
            i = q[w == j]
            if len(i) < 400: continue
            a = (j + .5) / wed * 2 * np.pi - off; r = np.array([np.cos(a), 0, np.sin(a)]); s = np.array([-r[2], 0, r[0]]); c = P[i].mean(0)
            if wed == 1: cards += [(i, np.array([1., 0, 0]), np.array([0, 1., 0]), c * [0, 1, 0]), (i, np.array([0, 0, 1.]), np.array([0, 1., 0]), c * [0, 1, 0])]; continue
            rr = (P[i] - c) @ r; yy = P[i, 1] - c[1]; sl = np.clip((rr * yy).mean() / (rr * rr).mean(), -.9, .5); d = unit(r + np.array([0, sl, 0])); nn = np.cross(s, d); nn *= np.sign(nn[1])
            cards.append((i, s, d, c)); cards.append((i, d, nn, c))                    # one from above, one from the side
    # Pack all cards at one texel density.
    A = ATLAS[name]; box = []
    for i, r, uu, c in cards: a, b = P[i] @ r, P[i] @ uu; box.append((np.quantile(a, .002) - .03, np.quantile(a, .998) + .03, np.quantile(b, .002) - .03, np.quantile(b, .998) + .03))
    order = sorted(range(len(cards)), key=lambda q: -(box[q][3] - box[q][2])); bark = (A // 16, A // 4)
    def pack(px):
        x, yy, sh, pos = bark[0] + 4, 0, 0, {}
        for q in order:
            w, h = int((box[q][1] - box[q][0]) / px) + 1, int((box[q][3] - box[q][2]) / px) + 1
            if x + w + 3 > A: x, yy, sh = (bark[0] + 4 if yy + sh + 3 < bark[1] else 0), yy + sh + 3, 0
            if yy + h > A or w > A - 80: return None
            pos[q] = (x, yy, w, h); x += w + 3; sh = max(sh, h)
        return pos
    lo_, hi_ = .002, .2
    for _ in range(22):
        mid = (lo_ + hi_) / 2
        if pack(mid): hi_ = mid
        else: lo_ = mid
    px = hi_; pos = pack(px); img = np.zeros((A, A, 4), "f4"); nor = np.zeros((A, A, 4), "f4"); nor[..., 1] = 1
    m = mm.Mesh(); m.uv = []
    for q, (x, yy, w, h) in pos.items():
        i, r, uu, c = cards[q]; tw = np.cross(r, uu); tw = tw if (tw[1] > .2 or tw @ (c * [1, 0, 1]) > 0) else -tw
        im, no = splat(P[i], Nf[i], C[i], S[i], r, uu, tw, box[q][0], box[q][3], w, h, px); img[yy:yy + h, x:x + w] = im; nor[yy:yy + h, x:x + w] = no
        o = c - r * (c @ r) - uu * (c @ uu); X = np.array([box[q][0], box[q][0] + w * px]); Y = np.array([box[q][3], box[q][3] - h * px])
        V = [o + r * X[a] + uu * Y[b] for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]; rad = [np.hypot(v[0], v[2]) for v in V]
        m.add(V, tw, np.array([[1, 1, 1, min(1, rr / 2.2) * (.4 + .6 * c[1] / height)] for rr in rad]), [[0, 1, 2], [0, 2, 3]]); m.uv += [((x + a * w) / A, (yy + b * h) / A) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
    bk = next((p[5] for p in parts if "trunk" in p[0]), next(p[5] for p in parts if "twig" not in p[0])); b = np.asarray(Image.fromarray(bk).resize(bark), "f4") / 255
    img[:bark[1], :bark[0], :3] = b; img[:bark[1], :bark[0], 3] = 1; nor[:bark[1], :bark[0], 3] = 0
    tall = np.array([-1.2, height * .12, height * .35, height * .62, height * .96]); rad = np.array([1.35, 1.0, .74, .42, .05]) * height * .0125; sides = 7
    ang = np.arange(sides + 1) / sides * 2 * np.pi; ring = np.stack([np.cos(ang), 0 * ang, np.sin(ang)], 1)
    for lv in range(4):
        Q = np.vstack([ring * rad[lv] + [0, tall[lv], 0], ring * rad[lv + 1] + [0, tall[lv + 1], 0]])
        m.add(Q, np.vstack([ring, ring]), [1, 1, 1, 0], [[i, i + 1, sides + 1 + i] for i in range(sides)] + [[i + 1, sides + 2 + i, sides + 1 + i] for i in range(sides)])
        m.uv += [(.5 / A + (i / sides) * (bark[0] - 1) / A, vv * (bark[1] - 1) / A) for vv in (0, 1) for i in range(sides + 1)]
    mask = img[..., 3] > .25; k_ = distance_transform_edt(~mask, return_indices=True)[1]                    # bleed colour outwards so mipmaps do not darken the edges
    img[..., :3] = img[k_[0], k_[1], :3]; nor = nor[k_[0], k_[1]]
    save(img, OUT / f"{name}.webp"); save(nor, OUT / f"{name}_n.webp", True); reach = float(np.quantile(np.hypot(P[:, 0], P[:, 2]), .995))
    m.save(f"{name}_0", meta={"height": height, "radius": reach}, uv=np.array(m.uv))
    # Eight views for the distance.
    if tp is not None: tP, tN, tC = tp
    else: tP, tN, tC = np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3))
    AP, AN, AC, AS = np.vstack([P, tP]), np.vstack([Nf, tN]), np.vstack([C, tC]), np.r_[S, np.zeros(len(tP))]; w, h = FAR; px = max(height * 1.02 / h, reach * 2.06 / w)
    for v in range(8):
        a = v / 8 * 2 * np.pi; to = np.array([np.sin(a), 0, np.cos(a)]); r = np.array([np.cos(a), 0, -np.sin(a)])
        im, no = splat(AP, AN, AC, AS, r, np.array([0, 1., 0]), to, -w / 2 * px, h * px, w, h, px); mask = im[..., 3] > .25; k_ = distance_transform_edt(~mask, return_indices=True)[1]
        im[..., :3] = im[k_[0], k_[1], :3]; far[:, v * w:(v + 1) * w] = im; far_n[:, v * w:(v + 1) * w] = no[k_[0], k_[1]]
    m = mm.Mesh(); W2, H2 = w * px / 2, h * px; m.add([(-W2, 0, 0), (W2, 0, 0), (W2, H2, 0), (-W2, H2, 0)], (0, 0, 1), [1, 1, 1, .5], [[0, 1, 2], [0, 2, 3]]); R = len(TREES)
    m.save(f"{name}_1", uv=np.array([(0, (row + 1) / R), (1 / 8, (row + 1) / R), (1 / 8, row / R), (0, row / R)])); print(name, "points", len(P), "cards", len(cards), "mm/px %.1f" % (hi_ * 1000), flush=True); return far, far_n

if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(3) as e: rows = list(e.map(build, range(len(TREES)), *zip(*TREES)))
    save(np.vstack([r[0] for r in rows]), OUT / "far.webp"); save(np.vstack([r[1] for r in rows]), OUT / "far_n.webp", True)
