# Copyright (c) 2026 Shmehade321. All rights reserved, not under the GPL: see LICENSING.md.
"""Groomed-piste detail: old ski tracks and edge marks as a tiling normal map (24 m square, 1024 px).
R,G = surface slope in x and z, B = height."""
import pathlib, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
N = 1024; M = 24.0; r = np.random.default_rng(3); h = np.zeros((N, N)); y = np.arange(N)
for i in range(46):
    amp = r.uniform(.2, 2.6); k = r.integers(1, 3); ph = r.uniform(0, 6.28); x0 = r.uniform(0, M); deep = r.uniform(.25, 1.0); a, b = sorted(r.integers(0, N, 2))
    for gap in (0, r.uniform(.22, .42)):
        t = y / N * 2 * np.pi * k + ph; x = (x0 + gap + amp * np.sin(t)) / M * N; edge = np.clip(np.abs(np.cos(t + .6)), .2, 1)
        on = deep * edge * np.where((y > a) & (y < b), 1, .35 if i % 3 else 0)
        for o in range(-5, 6):
            p = np.exp(-(o / 1.5) ** 2) * -1.0 + np.exp(-((abs(o) - 3.2) / 1.0) ** 2) * .55
            np.add.at(h, (y, (x.astype(int) + o) % N), p * on)
crumb = gaussian_filter(r.normal(size=(N, N)), 1.2, mode="wrap"); crumb /= crumb.std()
patch = gaussian_filter(r.normal(size=(N, N)), 40, mode="wrap"); patch = np.clip(patch / patch.std() * .5 + .5, 0, 1)
h = np.clip(gaussian_filter(h, .7, mode="wrap"), -1.6, 1.2) + np.maximum(crumb - 1.4, 0) * .35 * patch + gaussian_filter(r.normal(size=(N, N)), 9, mode="wrap") * 3.0
gx = np.roll(h, -1, 1) - np.roll(h, 1, 1); gz = np.roll(h, -1, 0) - np.roll(h, 1, 0)
o = np.stack([.5 - gx * .22, .5 - gz * .22, .5 + h * .2], 2)
Image.fromarray((np.clip(o, 0, 1) * 255).astype("u1")).save(pathlib.Path(__file__).parent.parent / "assets/textures/piste_marks.png")
