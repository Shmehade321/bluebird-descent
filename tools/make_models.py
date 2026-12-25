"""Builds every 3D model in the game from code and writes assets/models/*.bbm.

BBM layout: uint32 header length, JSON header, then little-endian arrays. One file holds one mesh.
Vertex colour alpha means: props = glow, trees = sway, skier = palette region index.
"""
import json, pathlib, struct
import numpy as np

OUT = pathlib.Path(__file__).parent.parent / "assets/models"
rng = np.random.default_rng(7)
V = lambda *a: np.array(a, float)
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Mesh:
    def __init__(s): s.p, s.n, s.c, s.f, s.k = [], [], [], [], 0
    def add(s, p, n, c, f):
        p = np.asarray(p, float); c = np.asarray(c, float)
        s.p.append(p); s.n.append(np.broadcast_to(np.asarray(n, float), p.shape))
        s.c.append(np.broadcast_to(c, (len(p), 4))); s.f.append(np.asarray(f, int).reshape(-1, 3) + s.k); s.k += len(p)
        return s
    def quad(s, a, b, c, d, col):
        n = unit(np.cross(V(*b) - V(*a), V(*c) - V(*a)))
        return s.add([a, b, c, d], n, col, [[0, 1, 2], [0, 2, 3]])
    def box(s, ctr, size, col, yaw=0.0, top=None):
        cx, sx = np.cos(yaw), np.sin(yaw); h = V(*size) / 2
        for ax in range(3):
            for sg in (1, -1):
                u, w = (ax + 1) % 3, (ax + 2) % 3
                q = np.zeros((4, 3)); q[:, ax] = sg * h[ax]
                q[:, u] = V(-1, 1, 1, -1) * h[u] * sg; q[:, w] = V(-1, -1, 1, 1) * h[w]
                r = np.stack([q[:, 0] * cx + q[:, 2] * sx, q[:, 1], -q[:, 0] * sx + q[:, 2] * cx], 1) + V(*ctr)
                s.quad(*r, top if (top is not None and ax == 1 and sg == 1) else col)
        return s
    def tube(s, a, b, ra, rb, col, sides=8, cap=True):
        a, b = V(*a), V(*b); d = unit(b - a); t = V(1, 0, 0) if abs(d[0]) < .8 else V(0, 0, 1)
        u = unit(np.cross(d, t)); w = np.cross(d, u); th = np.arange(sides) / sides * 2 * np.pi
        ring = np.cos(th)[:, None] * u + np.sin(th)[:, None] * w
        f = [[i, (i + 1) % sides, sides + i] for i in range(sides)] + [[(i + 1) % sides, sides + (i + 1) % sides, sides + i] for i in range(sides)]
        s.add(np.vstack([a + ring * ra, b + ring * rb]), np.vstack([ring, ring]), col, f)
        if cap:
            for c0, r, dd in ((a, ra, -d), (b, rb, d)):
                if r > 1e-4: s.add(np.vstack([c0[None], c0 + ring * r]), dd, col, [[0, i + 1, (i + 1) % sides + 1] for i in range(sides)])
        return s
    def blob(s, ctr, rad, col, sub=1):
        p, f = icosphere(sub); return s.add(p * V(*np.broadcast_to(rad, 3)) + V(*ctr), unit(p / V(*np.broadcast_to(rad, 3))), col, f)
    def save(s, name, **extra):
        p, n, c, f = np.vstack(s.p), np.vstack(s.n), np.vstack(s.c), np.vstack(s.f)
        write(name, p, n, c, f, **extra)


def write(name, p, n, c, f, bones=None, weights=None, meta=None, uv=None):
    fn = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    flip = np.einsum("ij,ij->i", fn, n[f].mean(1)) > 0          # Godot front faces wind clockwise
    f = f.copy(); f[flip] = f[flip][:, [0, 2, 1]]
    head = dict(verts=len(p), indices=f.size, skinned=bones is not None, uv=uv is not None, meta=meta or {})
    j = json.dumps(head).encode()
    with open(OUT / f"{name}.bbm", "wb") as o:
        o.write(struct.pack("<I", len(j))); o.write(j)
        o.write(p.astype("<f4").tobytes()); o.write(n.astype("<f4").tobytes())
        o.write((np.clip(c, 0, 1) * 255).round().astype("u1").tobytes()); o.write(f.astype("<i4").tobytes())
        if uv is not None: o.write(uv.astype("<f4").tobytes())
        if bones is not None: o.write(bones.astype("<i4").tobytes()); o.write(weights.astype("<f4").tobytes())
    print(f"{name:14s} {len(p):6d} verts {len(f):6d} tris")


def icosphere(sub):
    t = (1 + 5 ** .5) / 2
    p = [V(*q) for q in [(-1,t,0),(1,t,0),(-1,-t,0),(1,-t,0),(0,-1,t),(0,1,t),(0,-1,-t),(0,1,-t),(t,0,-1),(t,0,1),(-t,0,-1),(-t,0,1)]]
    f = [(0,11,5),(0,5,1),(0,1,7),(0,7,10),(0,10,11),(1,5,9),(5,11,4),(11,10,2),(10,7,6),(7,1,8),(3,9,4),(3,4,2),(3,2,6),(3,6,8),(3,8,9),(4,9,5),(2,4,11),(6,2,10),(8,6,7),(9,8,1)]
    p = [unit(q) for q in p]
    for _ in range(sub):
        m, g = {}, []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in m: m[k] = len(p); p.append(unit((p[a] + p[b]) / 2))
            return m[k]
        for a, b, c in f:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a); g += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        f = g
    return np.array(p), np.array(f)


# ------------------------------------------------------------------ skis and poles (the skier is in make_skier.py)
def make_ski():
    m = Mesh(); L = 1.76; N = 28
    z = np.linspace(.80, -.96, N)                                   # tail to tip, -Z is forward
    t = np.linspace(0, 1, N); half = .036 + .020 * np.abs(2 * t - .92) ** 1.7
    half *= np.clip(np.minimum((1.0 - t) * 11, 1), 0, 1) ** .5 * np.clip(.72 + t * 6, 0, 1); half[-1] = .006
    y = np.where(t > .84, ((t - .84) / .16) ** 2 * .13, 0) + np.where(t < .06, ((.06 - t) / .06) ** 2 * .02, 0)
    th = np.interp(t, [0, .3, .55, .85, 1], [.008, .016, .020, .010, .006])
    for sgn, yy in ((1, y + th), (-1, y)):
        for lane in range(4):
            x0, x1 = -1 + lane * .5, -.5 + lane * .5
            P = np.vstack([np.stack([half * x0, yy, z], 1), np.stack([half * x1, yy, z], 1)])
            f = [[i, i + 1, N + i] for i in range(N - 1)] + [[i + 1, N + i + 1, N + i] for i in range(N - 1)]
            band = np.tile(((t > .62) & (t < .93)) | (t < .17), 2)
            c = np.where(band[:, None], V(1, 1, 1, 1), V(1, 1, 1, 0)) if sgn > 0 else np.tile(V(.12, .12, .14, .5), (2 * N, 1))
            m.add(P, V(0, sgn, 0), c, f)
    for sx in (-1, 1):
        P = np.vstack([np.stack([half * sx, y, z], 1), np.stack([half * sx, y + th, z], 1)])
        m.add(P, V(sx, 0, 0), V(.75, .77, .8, .5), [[i, i + 1, N + i] for i in range(N - 1)] + [[i + 1, N + i + 1, N + i] for i in range(N - 1)])
    m.box((0, .034, -.19), (.062, .036, .085), V(.13, .13, .15, .5)); m.box((0, .038, .13), (.066, .044, .10), V(.13, .13, .15, .5))
    m.box((0, .024, -.03), (.055, .012, .34), V(.55, .57, .6, .5)); m.save("ski")

def make_pole():
    m = Mesh(); g = V(.10, .10, .12, 1)                             # origin at the grip, tip towards -Y
    m.tube((0, .06, 0), (0, -.07, 0), .017, .014, g, 8); m.tube((0, -.07, 0), (0, -1.06, 0), .0085, .0055, V(.86, .88, .92, 1), 6)
    m.tube((0, -.96, 0), (0, -.975, 0), .045, .038, g, 10); m.save("pole")


# ------------------------------------------------------------------ nature
def make_conifer(name, h, rad, whorls, per, seed, start=.10):
    r = np.random.default_rng(seed); m = Mesh(); bark = V(.24, .17, .13, 0)
    m.tube((0, -.6, 0), (0, h * .93, 0), .022 * h + .05, .02, bark, 6, False)
    for w in range(whorls):
        u = w / (whorls - 1); y = h * (start + (1 - start) * u ** .88 * .97)
        R = rad * (1 - u) ** .82 * r.uniform(.9, 1.1) + .10; n = max(4, int(round(per * (1 - .55 * u))))
        off = r.uniform(0, 6.28)
        for i in range(n):
            a = off + i / n * 2 * np.pi + r.uniform(-.22, .22); L = R * r.uniform(.78, 1.12)
            d = V(np.cos(a), 0, np.sin(a)); s = V(-d[2], 0, d[0]); wd = L * r.uniform(.30, .40)
            drop = L * r.uniform(.34, .52); y0 = y + r.uniform(-.1, .1) * h / whorls
            c0 = V(0, y0, 0); c1 = d * L * .55 + V(0, y0 - drop * .38, 0); c2 = d * L + V(0, y0 - drop, 0)
            P = np.array([c0, c1 + s * wd - V(0, .16 * L, 0), c1 + V(0, .05 * L, 0), c1 - s * wd - V(0, .16 * L, 0), c2])
            nn = unit(np.array([V(0, 1, 0) + d * .2, d * .35 + s * .75 + V(0, .75, 0), d * .35 + V(0, 1, 0), d * .35 - s * .75 + V(0, .75, 0), d + V(0, .55, 0)]))
            hue = r.uniform(.8, 1.15); dark = V(.055, .125, .085) * hue; tip = V(.12, .25, .16) * hue
            sn = r.uniform(.55, 1.0)
            col = np.array([[*(dark * .55), .1], [*tip, .75], [*(dark + .02), .5], [*tip, .75], [*(tip * 1.1), 1.0]])
            col[:, 3] = np.array([.05, .6, .35, .6, 1.0]) * (.35 + .65 * u)
            m.add(P, nn, col, [[0, 1, 2], [0, 2, 3], [1, 4, 2], [2, 4, 3]])
    m.save(name, meta={"height": h, "radius": rad})

def make_conifer_lod(name, h, rad, tiers, sides, seed):
    r = np.random.default_rng(seed); m = Mesh()
    if sides > 4: m.tube((0, -.6, 0), (0, h * .2, 0), .022 * h + .05, .03 * h, V(.24, .17, .13, 0), 4, False)
    for t in range(tiers):
        u = t / tiers; y0 = h * (.07 + .93 * u); y1 = min(h, y0 + h * 1.55 / tiers); R = rad * (1 - u) ** .85 * 1.02 + .06
        a = np.arange(sides) / sides * 2 * np.pi + r.uniform(0, 3); rr = R * np.where(np.arange(sides) % 2, .70, 1.0) if sides > 4 else np.full(sides, R * .92)
        ring = np.stack([np.cos(a) * rr, np.full(sides, y0 - .10 * R), np.sin(a) * rr], 1)
        P = np.vstack([ring, [[0, y1, 0]]]); N = np.vstack([unit(ring * V(1, 0, 1)) * .8 + V(0, .6, 0), [[0, 1, 0]]])
        c = np.vstack([np.tile(V(.115, .235, .15, .5 * (.35 + .65 * u)), (sides, 1)), [[.05, .11, .075, .2]]])
        m.add(P, unit(N), c, [[i, (i + 1) % sides, sides] for i in range(sides)])
    m.save(name)

def make_aspen(name, h, seed, detail):
    r = np.random.default_rng(seed); m = Mesh(); bark = V(.80, .78, .72, 0); twig = V(.42, .36, .32, .5)
    m.tube((0, -.5, 0), (.12, h * .55, .05), .13, .09, bark, 6 if detail else 3, False); m.tube((.12, h * .55, .05), (.0, h, .1), .09, .012, bark, 5 if detail else 3, False)
    for i in range(20 if detail else 7):
        u = r.uniform(.34, .95); a = r.uniform(0, 6.28); L = h * .27 * (1.1 - u) + .35
        b = V(.1, h * u, .05); e = b + V(np.cos(a) * L * .7, L * .85, np.sin(a) * L * .7)
        m.tube(b, e, .035 * (1.2 - u), .006, twig, 3, False)
        if detail:
            for k in range(2):
                q = b + (e - b) * r.uniform(.4, .8); a2 = a + r.uniform(-1.1, 1.1)
                m.tube(q, q + V(np.cos(a2) * L * .3, L * .4, np.sin(a2) * L * .3), .012, .003, twig, 3, False)
    m.save(name)

def make_rock(name, seed, scale, sub=2, layers=False):
    r = np.random.default_rng(seed); p, f = icosphere(sub)
    dirs = unit(r.normal(size=(11, 3))); cut = r.uniform(.55, .86, 11)
    rad = np.ones(len(p))
    for d, c in zip(dirs, cut):
        k = p @ d; rad = np.where(k * rad > c, c / np.maximum(k, 1e-3), rad)
    q = p * rad[:, None] * V(*scale)
    if layers: q[:, [0, 2]] *= (1 + .16 * np.sin(q[:, 1] * 2.3 + seed) + .08 * np.sin(q[:, 1] * 6.1))[:, None]
    tri = q[f].reshape(-1, 3); fn = unit(np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])); fn *= np.sign(np.einsum("ij,ij->i", fn, q[f].mean(1)))[:, None]
    sm = unit(p[f].reshape(-1, 3)); n = unit(np.repeat(fn, 3, 0) * .75 + sm * .25)
    s = r.uniform(.85, 1.1, len(f)).repeat(3)
    m = Mesh(); m.add(tri, n, np.stack([s, s, s, np.zeros_like(s)], 1), np.arange(len(tri)).reshape(-1, 3)); m.save(name)


# ------------------------------------------------------------------ props
SNOW, WOOD, DARK, GLOW = V(.93, .96, 1, 0), V(.36, .21, .13, 0), V(.12, .12, .14, 0), V(1, .72, .34, 1)
def gable(m, x, y, z, w, h, d, col, snow=True):                      # ridge runs along z
    hw = w / 2
    for sx in (-1, 1):
        a, b = V(x + sx * hw, y, z - d / 2), V(x, y + h, z - d / 2); dz = V(0, 0, d); up = V(0, .28 if snow else .08, 0)
        m.quad(a + up, a + up + dz, b + up + dz, b + up, SNOW if snow else col) if sx < 0 else m.quad(a + up, b + up, b + up + dz, a + up + dz, SNOW if snow else col)
        m.quad(a, a + dz, a + dz + up, a + up, SNOW if snow else col); m.quad(a, a + up, b + up, b, SNOW if snow else col); m.quad(a + dz, b + dz, b + dz + up, a + dz + up, SNOW if snow else col)
        m.quad(a, b, b + dz, a + dz, V(*(col[:3] * .6), 0))
def wall_tri(m, x, y, z, w, h, col, sg):
    m.add([(x - w / 2, y, z), (x + w / 2, y, z), (x, y + h, z)], V(0, 0, sg), col, [[0, 1, 2]])

def make_lodge(name, stone, main, w, d, h):
    m = Mesh(); m.box((0, -1, 0), (w + .4, 4, d + .4), stone)
    m.box((0, 1 + h / 2, 0), (w, h, d), main)
    for i in range(int(h / .42)): m.box((0, 1.2 + i * .42, 0), (w + .12, .09, d + .12), V(*(main[:3] * .72), 0))
    rh = w * .48; gable(m, 0, 1 + h - .1, 0, w + 2.4, rh, d + 2.4, WOOD)
    for sg in (-1, 1):
        wall_tri(m, 0, 1 + h, sg * d / 2, w, rh * w / (w + 2.4), main, sg)
        n = max(2, int(w / 3))
        for i in range(n):
            x = (i - (n - 1) / 2) * w / n
            for yy in ([2.6, 5.2] if h > 5 else [2.6]):
                m.box((x, yy, sg * d / 2), (1.5, 1.4, .16), GLOW); m.box((x, yy, sg * d / 2), (.10, 1.5, .24), WOOD); m.box((x, yy - .75, sg * d / 2), (1.8, .14, .4), WOOD, top=SNOW)
        m.box((0, 1 + h + rh * .28, sg * d / 2), (w * .22, rh * .32, .16), GLOW)
    for sg in (-1, 1):
        n = max(2, int(d / 3.4))
        for i in range(n): m.box((sg * w / 2, 2.6, (i - (n - 1) / 2) * d / n), (.16, 1.4, 1.5), GLOW)
    m.box((w * .27, 1 + h + rh * .75, d * .2), (1.1, rh * .9, 1.1), stone, top=SNOW)
    m.box((0, .9, -d / 2 - 2), (w + 1, .25, 4), WOOD, top=V(.55, .42, .32, 0))
    for i in range(7): m.box(((i - 3) * w / 6.2, 1.5, -d / 2 - 3.9), (.12, 1.1, .12), WOOD)
    m.box((0, 2.05, -d / 2 - 3.9), (w + 1, .12, .16), WOOD, top=SNOW); m.save(name)

def make_props():
    m = Mesh()                                                       # start hut, skier leaves towards -Z
    m.box((0, -.6, 1.2), (5, 1.2, 5.2), V(.5, .53, .58, 0), top=SNOW)
    for x in (-2.3, 2.3):
        for z in (-1.0, 3.4): m.box((x, 1.8, z), (.22, 3.6, .22), V(.75, .12, .12, 0))
    m.box((0, 1.6, 3.5), (4.6, 3.2, .12), V(.10, .19, .36, 0)); m.box((-2.3, .9, 1.2), (.1, 1.2, 4.4), V(.10, .19, .36, 0)); m.box((2.3, .9, 1.2), (.1, 1.2, 4.4), V(.10, .19, .36, 0))
    gable(m, 0, 3.55, 1.2, 6.0, 1.2, 6, V(.12, .2, .36, 0)); m.box((0, 3.30, -1.15), (4.7, .7, .1), V(.92, .94, .97, .15))
    m.box((0, 3.30, -1.21), (4.0, .16, .04), V(.86, .16, .15, .2)); m.save("start_hut")
    m = Mesh()                                                       # finish arch
    for x in (-13, 13): m.box((x, 2.8, 0), (1.3, 7.6, 1.3), V(.86, .13, .14, 0), top=SNOW); m.box((x, 2.8, -.68), (.5, 6.4, .04), V(1, 1, 1, .3))
    m.box((0, 7.2, 0), (27.3, 2.0, 1.0), V(.07, .15, .32, 0), top=SNOW)
    for i in range(26):
        for j in range(2): m.box(((i - 12.5) * 1.0, 5.9 + j * .42, 0), (1.0, .42, .7), V(.95, .95, .97, 0) if (i + j) % 2 else DARK)
    for x in (-9.5, 9.5): m.box((x, 7.2, .53), (3.4, 1.0, .06), V(1, .82, .4, .9))
    m.save("finish_arch")
    m = Mesh()                                                       # lift tower
    m.tube((0, -3, 0), (0, 12.6, 0), .42, .30, V(.55, .60, .66, 0), 10); m.box((0, 12.6, 0), (7.4, .42, .5), V(.45, .50, .56, 0), top=SNOW)
    for x in (-3.4, 3.4): m.box((x, 12.95, 0), (.3, .24, 3.0), DARK); [m.tube((x - .12, 13.15, z), (x + .12, 13.15, z), .22, .22, DARK, 8) for z in (-1.2, -.4, .4, 1.2)]
    for i in range(18): m.box((0, .5 + i * .6, .42), (.5, .05, .05), DARK)
    m.save("lift_tower")
    m = Mesh()                                                       # chair hanging from y=0
    m.tube((0, 0, 0), (0, -2.0, .10), .045, .045, DARK, 5); m.box((0, -2.05, .1), (2.0, .08, .08), DARK)
    for x in (-1, 1): m.tube((x, -2.05, .1), (x, -3.2, -.1), .035, .035, DARK, 4)
    m.box((0, -3.15, -.1), (2.1, .12, .55), V(.13, .33, .62, 0)); m.box((0, -2.78, .2), (2.1, .55, .10), V(.13, .33, .62, 0), top=SNOW); m.save("chair")
    m = Mesh()                                                       # floodlight pole, lamp faces -X
    m.tube((0, -2, 0), (0, 13, 0), .20, .13, V(.42, .46, .52, 0), 7); m.box((-.3, 13, 0), (.4, 1.6, 2.6), DARK, top=SNOW)
    for y in (12.55, 13.4):
        for z in (-.8, 0, .8): m.box((-.52, y, z), (.06, .6, .62), V(1, .96, .85, 1))
    m.save("floodlight")
    m = Mesh()                                                       # safety net panel, 8 m along z
    for z in (-4, 0): m.tube((0, -.8, z), (0, 1.9, z), .035, .035, V(.85, .87, .9, 0), 5)
    for i in range(9): m.box((0, .15 + i * .2, 0), (.025, .03, 8), V(.90, .20, .12, 0))
    for i in range(16): m.box((0, .95, -4 + i * .5), (.025, 1.7, .03), V(.90, .20, .12, 0))
    m.save("net")
    m = Mesh()                                                       # sponsor banner, 6 m along x
    m.box((0, .65, 0), (6, 1.1, .10), V(1, 1, 1, .0)); m.box((0, .65, .055), (5.7, .22, .02), V(.95, .96, .98, 0)); m.box((0, .65, -.055), (5.7, .22, .02), V(.95, .96, .98, 0))
    for x in (-2.9, 2.9): m.tube((x, -.6, 0), (x, 1.3, 0), .05, .05, DARK, 5)
    m.save("banner")
    m = Mesh(); m.tube((0, -.5, 0), (0, 1.9, 0), .017, .014, V(1, 1, 1, 1), 6); m.save("gate_pole")
    m = Mesh()                                                       # GS panel, 0.75 m wide
    z = np.linspace(-.375, .375, 5); P = np.array([(x, y, 0) for y in (.95, 1.62) for x in z]); m.add(P, V(0, 0, 1), V(1, 1, 1, 1), [[i, i + 1, 5 + i] for i in range(4)] + [[i + 1, 6 + i, 5 + i] for i in range(4)]); m.save("gate_flag")
    m = Mesh()                                                       # spectator, coat tinted per instance through white
    m.tube((0, 0, 0), (0, .85, 0), .13, .17, V(.14, .16, .22, 0), 6); m.tube((0, .8, 0), (0, 1.42, 0), .23, .19, V(1, 1, 1, .5), 7); m.blob((0, 1.60, 0), (.115, .14, .12), V(.85, .64, .52, 0)); m.blob((0, 1.70, .01), (.135, .09, .135), V(1, 1, 1, .5))
    for sx in (-1, 1): m.tube((sx * .21, 1.36, 0), (sx * .42, 1.72, -.10), .065, .05, V(1, 1, 1, .5), 5)
    m.save("fan")
    m = Mesh()                                                       # rail, 12 m along z, top at y=0
    m.tube((0, -.05, -6), (0, -.05, 6), .06, .06, V(.95, .75, .12, 0), 8)
    for z in (-5, -1.7, 1.7, 5): m.tube((0, -2.4, z), (0, -.06, z), .05, .05, V(.35, .38, .42, 0), 6)
    m.save("rail")
    m = Mesh()                                                       # snow cat groomer
    red = V(.82, .16, .10, 0); m.box((0, 1.15, 0), (2.6, .9, 4.4), red); m.box((0, 2.2, -.5), (2.3, 1.3, 2.0), V(.12, .18, .24, .06)); m.box((0, 2.92, -.5), (2.5, .16, 2.2), red, top=SNOW)
    for x in (-1.65, 1.65): m.box((x, .55, 0), (.95, 1.1, 5.0), DARK)
    m.box((0, .7, -3.3), (4.6, 1.1, .25), red); m.box((0, .5, 3.2), (4.4, .7, 1.2), V(.3, .32, .36, 0)); m.box((.7, 3.1, -1.2), (.3, .2, .2), GLOW); m.box((-.7, 3.1, -1.2), (.3, .2, .2), GLOW); m.save("groomer")
    m = Mesh()                                                       # freeride waypoint ring, unit radius
    th = np.linspace(0, 2 * np.pi, 41); a = np.stack([np.cos(th), np.sin(th), 0 * th], 1)
    P = np.vstack([a * .93, a]); m.add(P, V(0, 0, 1), V(1, 1, 1, 1), [[i, i + 1, 41 + i] for i in range(40)] + [[i + 1, 42 + i, 41 + i] for i in range(40)]); m.save("ring")
    m = Mesh(); m.blob((0, 0, 0), 1, V(1, 1, 1, 1), 2); m.save("puff")
    m = Mesh()                                                       # covered bridge style barn
    m.box((0, 1.5, 0), (6, 5, 11), V(.55, .13, .11, 0)); gable(m, 0, 4, 0, 7.4, 3.2, 12, WOOD)
    for sg in (-1, 1): wall_tri(m, 0, 4, sg * 5.5, 6, 2.6, V(.55, .13, .11, 0), sg); m.box((0, 1.4, sg * 5.5), (2.6, 3.0, .14), V(.88, .88, .86, 0)); m.box((0, 1.4, sg * 5.52), (2.2, 2.7, .16), V(.42, .10, .09, 0)); m.box((0, 4.7, sg * 5.5), (1, 1, .16), GLOW)
    m.save("barn")

if __name__ == "__main__":
    make_ski(); make_pole()
    make_aspen("aspen_0", 9, 4, True); make_aspen("aspen_1", 9, 4, False)
    make_rock("rock_a", 11, (1.3, .85, 1.0)); make_rock("rock_b", 12, (1.0, 1.15, .9)); make_rock("rock_c", 13, (1.6, .7, 1.2)); make_rock("hoodoo", 14, (.9, 3.4, .9), 3, True)
    make_lodge("lodge", V(.42, .41, .42, 0), V(.42, .25, .15, 0), 15, 20, 6.2); make_lodge("cabin", V(.40, .39, .4, 0), V(.33, .20, .13, 0), 7, 9, 3.4)
    make_props()
