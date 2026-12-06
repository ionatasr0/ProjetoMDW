"""MDW — máscara de desgaste (original, gerada por script). Saída: assets/materials/decay_mask.png (RGBA, sem emenda).
R = rachaduras (rede de Voronoi + fissuras finas)   G = buracos / remendos (manchas)
B = campo médio (sujeira, reboco caído)            A = campo largo (musgo, poeira)
Uso: python tools/textures/make_decay_mask.py"""
import numpy as np
from PIL import Image

N = 1024
rng = np.random.default_rng(1931)


def fbm(beta, seed):
    r = np.random.default_rng(seed)
    w = r.standard_normal((N, N))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(N)[:, None]
    kx = np.fft.fftfreq(N)[None, :]
    k = np.sqrt(kx * kx + ky * ky)
    k[0, 0] = 1.0
    f /= k ** beta
    f[0, 0] = 0
    out = np.real(np.fft.ifft2(f))
    out -= out.min()
    return out / out.max()


def voronoi_edges(npts, seed, jitter_field):
    r = np.random.default_rng(seed)
    pts = r.random((npts, 2))
    ys, xs = np.mgrid[0:N, 0:N] / N
    # distorce as coordenadas para as rachaduras não ficarem retas
    xs = (xs + (jitter_field - 0.5) * 0.06) % 1.0
    ys = (ys + (np.roll(jitter_field, N // 3, axis=0) - 0.5) * 0.06) % 1.0
    f1 = np.full((N, N), 9.0)
    f2 = np.full((N, N), 9.0)
    for px, py in pts:
        dx = np.abs(xs - px)
        dx = np.minimum(dx, 1 - dx)
        dy = np.abs(ys - py)
        dy = np.minimum(dy, 1 - dy)
        d = np.sqrt(dx * dx + dy * dy)
        nf1 = np.minimum(f1, d)
        f2 = np.where(d < f1, f1, np.minimum(f2, d))
        f1 = nf1
    return f2 - f1


warp = fbm(1.6, 7)
big = voronoi_edges(26, 11, warp)
small = voronoi_edges(110, 12, fbm(1.4, 8))
fade = fbm(1.5, 9)  # nem toda borda vira rachadura
cr_big = np.clip(1.0 - big / 0.0045, 0, 1) * np.clip((fade - 0.38) * 4.0, 0, 1)
cr_small = np.clip(1.0 - small / 0.0022, 0, 1) * np.clip((fbm(1.5, 10) - 0.55) * 5.0, 0, 1)
R = np.clip(cr_big + cr_small * 0.7, 0, 1)

G = fbm(2.1, 21)           # manchas grandes e suaves (o shader decide o limiar)
B = fbm(1.7, 31) * 0.75 + fbm(1.1, 32) * 0.25
A = fbm(2.4, 41)

img = np.stack([R, G, B, A], axis=-1)
Image.fromarray((img * 255).astype(np.uint8), "RGBA").save("assets/materials/decay_mask.png", optimize=True)
print("ok", [round(float(c.mean()), 3) for c in (R, G, B, A)])
