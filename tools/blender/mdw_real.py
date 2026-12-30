"""MDW — texturas realistas originais (numpy): substituem as "pintadas à mão" na área inicial.

Cada textura nasce de um mapa de ALTURA + máscaras de desgaste; a cor recebe sombra de relevo (sol da cena) e oclusão,
porque o cenário usa luz pré-calculada e não tem mapa de normais. Todas emendam sem costura.
Uso: python tools/blender/mdw_real.py  → assets/textures/*.png
"""
from __future__ import annotations

import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
N = 1024


def spec(beta=1.8, seed=0, lo=0, hi=1e9, ax=1.0, ay=1.0, n=N):
    """ruído espectral 1/f^beta sem emenda, 0..1"""
    r = np.random.default_rng(seed)
    fx = np.fft.fftfreq(n) * n
    f = np.hypot(fx[None, :] * ay, fx[:, None] * ax)   # ay < 1 = traço vertical
    a = np.where((f >= max(lo, 0.5)) & (f <= hi), 1 / np.maximum(f, 1) ** beta, 0)
    z = np.fft.ifft2(a * np.exp(2j * np.pi * r.random((n, n)))).real
    lo_, hi_ = np.percentile(z, [0.5, 99.5])
    return np.clip((z - lo_) / (hi_ - lo_), 0, 1)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def g(x, s):
    return gaussian_filter(x, s, mode="wrap")


def cells(k, seed, jitter=1.0, n=N):
    """voronoi sem emenda: (id, distância à borda em px)"""
    r = np.random.default_rng(seed)
    p = r.random((k, 2)) * n
    q = np.concatenate([p + [i * n, j * n] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    yy, xx = np.mgrid[0:n, 0:n]
    d, i = cKDTree(q).query(np.stack([yy.ravel(), xx.ravel()], 1), k=2)
    return (i[:, 0] % k).reshape(n, n), (d[:, 1] - d[:, 0]).reshape(n, n)


def mix(a, b, t):
    a, b = np.asarray(a, float), np.asarray(b, float)
    return a * (1 - t[..., None]) + b * t[..., None]


def shade(col, h, k=1.0, ao=1.0):
    """relevo: sol vindo de cima-esquerda + cavidade"""
    dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    dy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    l = 1 + np.clip((dx * 0.7 + dy * 0.9) * k, -0.5, 0.45)
    cav = np.clip((h - g(h, 6)) * ao, -0.45, 0.25)
    return col * (l + cav)[..., None]


def save(name, col, a=None, n=None):
    im = Image.fromarray((np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8))
    if a is not None:
        im.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)))
    if n:
        im = im.resize((n, n), Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"), optimize=True)


def plaster(name, tint, seed, under=(0.62, 0.55, 0.45)):
    """reboco caiado: camadas de tinta velha, bolhas, escorrido e áreas descascadas até a massa"""
    big, mid, fin = spec(1.7, seed, 2), spec(1.3, seed + 1, 10), spec(0.5, seed + 2, 80)
    col = np.asarray(tint)[None, None] * (0.86 + 0.2 * big + 0.08 * (mid - .5))[..., None]
    col = mix(col, np.asarray(tint) * 0.6 + 0.36, ss(0.5, 0.8, spec(1.5, seed + 3, 3)) * 0.45)     # cal desbotada
    m = 0.6 * spec(1.55, seed + 4, 4) + 0.4 * mid
    layer = ss(0.6, 0.615, m)
    peel = ss(0.68, 0.692, m)
    col = mix(col, np.array([0.78, 0.74, 0.66]) * 1.0, layer * 0.75)
    col = mix(col, np.asarray(under)[None, None] * (0.8 + 0.4 * fin)[..., None], peel)
    st = spec(1.2, seed + 6, 4, ax=1.0, ay=0.07)
    col *= (1 - 0.3 * ss(0.55, 0.95, st) * (0.4 + big))[..., None]
    col = mix(col, [0.26, 0.25, 0.19], ss(0.72, 0.95, spec(1.6, seed + 8, 3)) * 0.4)
    h = big * 6 + mid * 3 + fin * 0.7 - layer * 0.9 - peel * 2.4
    save(name, shade(col, h, 0.16, 0.12))


def wood(name, paint, seed, plank=5, wear=0.5, horizontal=False):
    y = np.linspace(0, plank, N, endpoint=False)
    f = y % 1
    pid = np.floor(y).astype(int)
    r = np.random.default_rng(seed)
    grain = spec(1.0, seed, 3, ax=1.0, ay=0.045)
    fine = spec(0.6, seed + 1, 40, ax=1.0, ay=0.05)
    off = r.integers(0, N, plank)
    for p in range(plank):
        s = pid == p
        grain[:, s] = np.roll(grain[:, s], off[p], 0)
        fine[:, s] = np.roll(fine[:, s], off[p], 0)
    base = np.array([0.34, 0.26, 0.19]) * (0.6 + 0.75 * grain * 0.7 + 0.3 * fine)[..., None]
    base = mix(base, [0.45, 0.42, 0.38], 0.45 * spec(1.6, seed + 2, 3))
    v = r.uniform(0.86, 1.1, plank)[pid][None, :]
    gap = ss(0.0, 0.022, np.minimum(f, 1 - f))[None, :] * np.ones((N, 1))
    h = grain * 2.5 + fine * 1.5
    if paint is not None:
        m = 0.45 * spec(1.5, seed + 3, 4) + 0.3 * grain + 0.25 * spec(1.0, seed + 4, 12, ay=0.25)
        t = 1 - ss(1 - wear - 0.05, 1 - wear, m)
        pc = np.asarray(paint) * (0.8 + 0.28 * spec(1.6, seed + 5, 2) + 0.12 * (fine - .5))[..., None]
        base = mix(base, pc, t)
        h = h + t * 1.6
    col = base * (v * (0.22 + 0.78 * gap))[..., None]
    h = h + gap * 5
    save(name, shade(col, h, 0.13, 0.1))


def asphalt():
    b, m, f = spec(1.6, 1, 2), spec(1.0, 2, 20), spec(0.05, 3, 90)
    st, _ = cells(9000, 4)
    peb = np.random.default_rng(5).random(9000)[st]
    col = np.array([0.225, 0.22, 0.215]) * (0.68 + 0.36 * b + 0.26 * peb * peb + 0.16 * f)[..., None]
    col = mix(col, [0.4, 0.36, 0.29], ss(0.6, 0.95, spec(1.7, 6, 2)) * 0.4)
    col = mix(col, [0.075, 0.075, 0.078], ss(0.72, 0.8, spec(1.8, 7, 2)) * 0.4)                  # remendo/óleo
    _, e = cells(34, 8)
    e = e + (m - 0.5) * 26 + (f - .5) * 6
    cr = (1 - ss(1.0, 4.5, np.abs(e))) * ss(0.4, 0.6, spec(1.7, 9, 2))
    col = mix(col, [0.045, 0.042, 0.04], cr)
    save("asfalto", shade(col, peb * 2 + b * 4 - cr * 5, 0.13, 0.08))


def cobble():
    """calçada de pedra irregular (portuguesa gasta), terra e musgo nas juntas — 2 m"""
    i, e = cells(150, 11)
    r = np.random.default_rng(12)
    v, w = r.random(150)[i], r.random(150)[i]
    m, f = spec(1.2, 13, 8), spec(0.4, 14, 60)
    e = e + (m - 0.5) * 9
    st = ss(3, 12, e)
    c = mix(np.broadcast_to(np.array([0.53, 0.49, 0.42]), (N, N, 3)), [0.4, 0.38, 0.36], (v > 0.55) * 1.0)
    c = mix(c, [0.24, 0.23, 0.225], (w > 0.86) * 1.0)
    c = c * (0.7 + 0.3 * v + 0.25 * (m - .5) + 0.3 * (f - .3))[..., None]
    soil = mix(np.broadcast_to(np.array([0.2, 0.155, 0.105]), (N, N, 3)), [0.17, 0.21, 0.08], ss(0.45, 0.7, spec(1.6, 15, 3)))
    col = mix(soil * (0.7 + 0.6 * f)[..., None], c, st)
    save("calcada", shade(col, st * 8 + v * 3 + m * 2 + f, 0.1, 0.07))


def roof():
    """telha colonial (capa e canal) — 3 m, 12 colunas, 7 fiadas"""
    yy, xx = np.mgrid[0:N, 0:N] / N
    C, F = 12, 7
    ci = np.floor(xx * C).astype(int)
    odd = ci % 2
    u = (xx * C) % 1 - 0.5
    r = np.random.default_rng(21)
    jit = r.uniform(-0.12, 0.12, C)[ci]
    ry = yy * F + jit + odd * 0.5
    fi = np.floor(ry).astype(int) % F
    v = ry % 1
    prof = np.sqrt(np.clip(1 - (u * 1.95) ** 2, 0, 1))
    h = np.where(odd == 0, prof, -0.55 * prof)
    t = r.random((F, C))[fi, ci]
    t2 = r.random((F, C))[fi, ci]
    m, f = spec(1.5, 22, 3), spec(0.6, 23, 40)
    c = mix(np.broadcast_to(np.array([0.5, 0.215, 0.115]), (N, N, 3)), [0.6, 0.33, 0.19], t)
    c = mix(c, [0.24, 0.12, 0.085], (t2 > 0.85) * 0.4)
    c = c * (0.7 + 0.35 * m + 0.2 * f)[..., None]
    lich = ss(0.6, 0.75, spec(1.3, 24, 8)) * (0.35 + 0.65 * (odd == 1))
    c = mix(c, [0.24, 0.255, 0.14], lich * 0.6)
    c = mix(c, [0.62, 0.58, 0.47], ss(0.78, 0.84, spec(1.1, 25, 14)) * 0.5)
    lip = ss(0.9, 1.0, v)
    c = c * (0.42 + 0.58 * np.where(odd == 0, 0.35 + 0.65 * prof, 0.62 - 0.42 * prof + 0.2))[..., None]
    c = c * (1 - 0.6 * ss(0.93, 1.0, v) - 0.0 + 0.16 * ss(0.12, 0.0, v))[..., None]
    c = c * (1 + 0.32 * np.where(odd == 0, -u, u))[..., None]
    save("telhado_barro", shade(c, h * 3 + f * 1.5 + lip, 0.1, 0.0))


def rust():
    b, m, f = spec(1.7, 31, 2), spec(1.2, 32, 8), spec(0.4, 33, 50)
    c = mix(np.broadcast_to(np.array([0.3, 0.125, 0.055]), (N, N, 3)), [0.5, 0.24, 0.09], m)
    c = mix(c, [0.14, 0.07, 0.045], ss(0.55, 0.85, b) * 0.8)
    k = 0.6 * b + 0.4 * m
    pt = ss(0.47, 0.455, k)
    c = mix(c, np.array([0.47, 0.44, 0.38])[None, None] * (0.85 + 0.2 * f)[..., None], pt * 0.88)       # tinta bege que sobrou
    st = spec(1.2, 35, 4, ay=0.08)
    c = mix(c, [0.36, 0.16, 0.06], pt * ss(0.5, 0.9, st) * 0.65)
    save("ferrugem", shade(c * (0.8 + 0.35 * f)[..., None], m * 3 + f * 1.6 + pt * 1.4, 0.13, 0.08))


def concrete(name="concreto", tint=(0.47, 0.455, 0.42), seed=41):
    b, m, f = spec(1.7, seed, 2), spec(1.2, seed + 1, 10), spec(0.3, seed + 2, 80)
    c = np.asarray(tint) * (0.68 + 0.36 * b + 0.18 * m + 0.14 * f)[..., None]
    c = mix(c, [0.2, 0.2, 0.17], ss(0.62, 0.95, spec(1.3, seed + 3, 3, ay=0.12)) * 0.6)
    pit = ss(0.86, 0.92, spec(0.6, seed + 4, 30))
    c = mix(c, [0.16, 0.15, 0.13], pit * 0.6)
    save(name, shade(c, m * 3 + f - pit * 3, 0.13, 0.1))


def soil():
    b, m, f = spec(1.7, 51, 2), spec(1.1, 52, 12), spec(0.3, 53, 70)
    e = mix(np.broadcast_to(np.array([0.3, 0.225, 0.145]), (N, N, 3)), [0.4, 0.32, 0.21], m) * (0.65 + 0.5 * f)[..., None]
    save("terra_seca", shade(e, m * 4 + f * 2, 0.12, 0.08))
    blades = spec(0.35, 54, 60, ax=1.0, ay=0.35)
    gr = mix(np.broadcast_to(np.array([0.115, 0.145, 0.045]), (N, N, 3)), [0.36, 0.34, 0.14], ss(0.35, 0.9, blades) * (0.45 + 0.55 * m)) * (0.5 + 0.8 * blades)[..., None]
    save("chao_mato", shade(mix(e * 0.9, gr, ss(0.34, 0.5, b + (blades - .5) * .25)), blades * 4 + m * 4, 0.1, 0.07))


def tiles():
    """ladrilho hidráulico: 4 peças de 20 cm por repetição (0,8 m), motivo de estrela e folha"""
    P = N // 4
    yy, xx = (np.mgrid[0:P, 0:P] + 0.5) / P * 2 - 1
    r = np.hypot(xx, yy)
    a = np.arctan2(yy, xx)
    cre, ter, blu, pre = (np.array(c) for c in ((0.68, 0.62, 0.5), (0.43, 0.175, 0.11), (0.15, 0.23, 0.3), (0.1, 0.095, 0.09)))
    t = np.broadcast_to(cre, (P, P, 3)).copy()
    star = r < 0.4 + 0.2 * np.cos(4 * a)
    t[star] = ter
    t[r < 0.2] = cre
    t[r < 0.11] = blu
    ax, ay = 1 - np.abs(xx), 1 - np.abs(yy)
    rc = np.hypot(ax, ay)
    t[(rc < 0.62) & (rc > 0.5)] = blu
    t[(rc < 0.34)] = ter
    t[(rc < 0.17)] = cre
    leaf = (np.abs(np.abs(xx) - np.abs(yy)) < 0.09 * np.sin(np.clip((r - 0.58) / 0.42, 0, 1) * np.pi)) & (r > 0.58)
    t[leaf] = pre
    col = np.tile(t, (4, 4, 1))
    y2, x2 = np.mgrid[0:N, 0:N]
    ex, ey = np.minimum(x2 % P, P - 1 - x2 % P), np.minimum(y2 % P, P - 1 - y2 % P)
    e = np.minimum(ex, ey) + (spec(0.8, 61, 30) - 0.5) * 4
    idx = (y2 // P) * 4 + x2 // P
    v = np.random.default_rng(62).uniform(0.82, 1.06, 16)[idx]
    b, m, f = spec(1.7, 63, 2), spec(1.2, 64, 10), spec(0.3, 65, 90)
    col = col * (v * (0.82 + 0.26 * m))[..., None]
    col = mix(col, col.mean(2, keepdims=True) * np.array([1.0, 0.92, 0.8]), 0.25 + 0.45 * ss(0.4, 0.8, b))     # gasto
    col = mix(col, [0.27, 0.215, 0.15], ss(0.5, 0.95, 0.6 * b + 0.4 * m) * 0.65)
    gr = 1 - ss(1.5, 4.0, e)
    col = mix(col, [0.12, 0.1, 0.08], gr * 0.85)
    _, ce = cells(26, 66)
    cr = (1 - ss(0.8, 2.6, np.abs(ce + (m - .5) * 14))) * ss(0.5, 0.62, spec(1.6, 67, 2))
    col = mix(col, [0.09, 0.075, 0.06], cr * 0.9)
    save("ladrilho", shade(col * (0.92 + 0.14 * f)[..., None], -gr * 3 - cr * 3 + m, 0.12, 0.08))
    # azulejo branco de banca (15 cm)
    P = N // 8
    ex, ey = np.minimum(x2 % P, P - 1 - x2 % P), np.minimum(y2 % P, P - 1 - y2 % P)
    e = np.minimum(ex, ey)
    v = np.random.default_rng(68).uniform(0.88, 1.03, 64)[(y2 // P) * 8 + x2 // P]
    col = np.array([0.66, 0.665, 0.62]) * (v * (0.86 + 0.18 * b))[..., None]
    col = mix(col, [0.36, 0.3, 0.2], ss(0.5, 0.95, spec(1.5, 69, 3)) * 0.6)
    miss = (np.random.default_rng(70).random(64) > 0.9)[(y2 // P) * 8 + x2 // P]
    col = np.where(miss[..., None], np.array([0.42, 0.37, 0.3]) * (0.7 + 0.5 * m)[..., None], col)
    gr = 1 - ss(1.0, 3.2, e)
    save("azulejo", shade(mix(col, [0.2, 0.17, 0.13], gr), -gr * 4 - miss * 3, 0.12, 0.06))


def cloth():
    y2, x2 = np.mgrid[0:N, 0:N] / N
    for nm, a, b_, sd in (("lona_vermelha", (0.42, 0.1, 0.075), (0.62, 0.57, 0.47), 71), ("lona_azul", (0.1, 0.2, 0.31), (0.6, 0.57, 0.48), 75)):
        s = ((x2 * 8) % 2 < 1)
        m = spec(1.6, sd, 2)
        c = np.where(s[..., None], np.array(a), np.array(b_)) * (0.68 + 0.42 * m)[..., None]
        c = mix(c, c.mean(2, keepdims=True), 0.3 * spec(1.5, sd + 1, 2))
        c = mix(c, [0.17, 0.14, 0.09], ss(0.55, 0.95, spec(1.5, sd + 2, 3)) * 0.65)
        save(nm, shade(c * (0.9 + 0.16 * spec(0.1, sd + 3, 200))[..., None], spec(1.5, sd + 1, 3) * 9, 0.14, 0.05))


def stripes():
    y2, x2 = np.mgrid[0:N, 0:N] / N
    s = ((x2 + y2) * 4 % 1) < 0.5
    m, f = spec(1.5, 81, 3), spec(0.4, 82, 60)
    c = np.where(s[..., None], np.array([0.66, 0.43, 0.07]), np.array([0.62, 0.6, 0.54])) * (0.72 + 0.35 * m)[..., None]
    pe = ss(0.55, 0.6, 0.6 * m + 0.4 * spec(1.2, 83, 10))
    c = mix(c, np.array([0.4, 0.38, 0.34])[None, None] * (0.7 + 0.5 * f)[..., None], pe * 0.9)
    save("listras_alerta", shade(c, m * 3 + f - pe * 2, 0.13, 0.1))


def bark():
    y2 = np.mgrid[0:N, 0:N][0] / N
    m, f = spec(1.4, 91, 3), spec(0.5, 92, 30, ay=0.3)
    ring = np.abs(np.sin((y2 * 9 + 0.12 * (m - .5)) * np.pi)) ** 0.5
    c = np.array([0.35, 0.3, 0.235]) * (0.45 + 0.5 * ring + 0.35 * (f - .4) + 0.2 * m)[..., None]
    save("tronco_coqueiro", shade(mix(c, [0.24, 0.27, 0.15], ss(0.6, 0.9, m) * 0.4), ring * 6 + f * 2, 0.12, 0.08))


# ------------------------------------------------------------------ vegetação (recorte alfa)
def _leaf(d, dc, p, ang, L, W, col, S):
    ca, sa = np.cos(ang), np.sin(ang)
    t = np.linspace(0, 1, 9)
    w = W * np.sin(np.pi * t ** 0.75) * (1 - 0.25 * t)
    up = [(p[0] + ca * L * a - sa * b, p[1] + sa * L * a + ca * b) for a, b in zip(t, w)]
    dn = [(p[0] + ca * L * a + sa * b, p[1] + sa * L * a - ca * b) for a, b in zip(t, w)]
    mid = [(p[0] + ca * L * a, p[1] + sa * L * a) for a in t]
    lo = tuple(int(max(0, c * 0.7)) for c in col)
    hi = tuple(int(min(255, c * 1.22)) for c in col)
    dc.polygon(up + dn[::-1], fill=col)
    dc.polygon(up + mid[::-1], fill=hi)
    dc.line(mid, fill=lo, width=max(1, int(W * 0.12)))
    d.polygon(up + dn[::-1], fill=255)


def foliage():
    S = 2048
    r = np.random.default_rng(101)

    def green(v, dry=0.0):
        a, b = np.array([38, 58, 20]), np.array([104, 122, 44])
        c = a * (1 - v) + b * v
        c = c * (1 - dry) + np.array([140, 108, 56]) * dry
        return tuple(int(x) for x in c)

    # trepadeira: folhas em coração em camadas, caindo em cachos (densa em cima, rala embaixo)
    a, c = Image.new("L", (S, S), 0), Image.new("RGB", (S, S), (44, 60, 26))
    d, dc = ImageDraw.Draw(a), ImageDraw.Draw(c)
    for _ in range(26):
        x = r.uniform(0, S)
        L = r.uniform(0.35, 1.0) * S
        px = [x + 40 * np.sin(t * 5 + x) for t in np.linspace(0, 1, 30)]
        ln = [(px[i], i / 29 * L) for i in range(30)]
        d.line(ln, fill=255, width=7)
        dc.line(ln, fill=(70, 55, 34), width=7)
    n = 2600
    for k in range(n):
        lay = k / n
        x = r.uniform(-20, S + 20)
        lim = S * (0.38 + 0.6 * (0.5 + 0.5 * np.sin(x / S * 9 + 1.3) * np.cos(x / S * 23)))
        y = r.beta(1.0, 1.7) * lim
        _leaf(d, dc, (x, y), np.pi / 2 + r.normal(0, 0.8), r.uniform(46, 92), r.uniform(16, 30), green(0.15 + 0.75 * lay * r.uniform(.5, 1.1), 0.7 if r.random() > .95 else 0), S)
    Image.merge("RGBA", (*c.split(), a)).resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "trepadeira.png"))
    # capim: lâminas curvas com pontas secas
    a, c = Image.new("L", (S, S), 0), Image.new("RGB", (S, S), (70, 82, 34))
    d, dc = ImageDraw.Draw(a), ImageDraw.Draw(c)
    for k in range(230):
        x0 = r.normal(S / 2, S * 0.17)
        hh = r.uniform(0.35, 0.97) * S * (1 - 0.5 * abs(x0 - S / 2) / S)
        bend = (x0 - S / 2) * 0.9 + r.normal(0, 190)
        w = r.uniform(9, 20)
        t = np.linspace(0, 1, 14)
        cx, cy = x0 + bend * t ** 2, S - hh * t + 60 * t ** 3 * abs(bend) / 300
        L_ = [(cx[i] - w * (1 - t[i]) - 1, cy[i]) for i in range(14)]
        R_ = [(cx[i] + w * (1 - t[i]) + 1, cy[i]) for i in range(14)]
        dry = r.random() ** 3
        v = 0.2 + 0.7 * k / 230
        for i in range(13):
            dc.polygon([L_[i], L_[i + 1], R_[i + 1], R_[i]], fill=green(v * (0.5 + 0.6 * t[i]), min(1, dry * 0.6 + 0.55 * t[i] ** 3)))
        d.polygon(L_ + R_[::-1], fill=255)
    Image.merge("RGBA", (*c.split(), a)).resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "capim.png"))
    # folha de coqueiro: nervura e folíolos (V: base = 0 embaixo na UV do construtor)
    a, c = Image.new("L", (S, S), 0), Image.new("RGB", (S, S), (70, 84, 32))
    d, dc = ImageDraw.Draw(a), ImageDraw.Draw(c)
    for k in range(64):
        t = k / 64
        y = S - t * S * 0.97
        ln = S * 0.47 * np.sin(np.pi * min(1, t * 0.9 + 0.12)) ** 0.6
        for s in (-1, 1):
            if r.random() < 0.06:
                continue
            _leaf(d, dc, (S / 2, y), -np.pi / 2 + s * (1.0 - 0.45 * t + r.normal(0, 0.06)), ln * r.uniform(0.85, 1.12), 17, green(0.25 + 0.6 * r.random(), 0.5 * r.random() ** 3), S)
    d.line([(S / 2, S), (S / 2, S * 0.03)], fill=255, width=22)
    dc.line([(S / 2, S), (S / 2, S * 0.03)], fill=(126, 118, 60), width=22)
    Image.merge("RGBA", (*c.split(), a)).resize((512, 1024), Image.LANCZOS).save(os.path.join(OUT, "folha_coqueiro.png"))


def sign():
    """letreiro pintado na parede: tinta azul gasta sobre a cal"""
    from PIL import ImageFont
    W, H = 1024, 220
    fp = next((p for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf") if os.path.exists(p)), None)
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(fp, 84) if fp else ImageFont.load_default(104)
    d.text((W / 2, 88), "MERCADO PÚBLICO", font=f, fill=255, anchor="mm")
    f2 = ImageFont.truetype(fp, 40) if fp else ImageFont.load_default(40)
    d.text((W / 2, 176), "VILA DO TRAPICHE  ·  1931", font=f2, fill=255, anchor="mm")
    t = np.asarray(im, float) / 255
    m = (0.55 * spec(1.4, 111, 5) + 0.45 * spec(0.9, 112, 25))[:H, :W]
    t = t * ss(0.62, 0.5, m)
    big = spec(1.6, 113, 2)[:H, :W]
    c = np.array([0.62, 0.58, 0.49]) * (0.74 + 0.34 * big)[..., None]
    c = mix(c, [0.32, 0.29, 0.22], ss(0.6, 0.95, spec(1.2, 114, 3, ay=.08)[:H, :W]) * 0.5)
    c = mix(c, [0.075, 0.13, 0.26], t * 0.92)
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "placa_mercado.png"))


def all_textures():
    os.makedirs(OUT, exist_ok=True)
    plaster("reboco_amarelo", (0.64, 0.5, 0.27), 201)
    plaster("reboco_verde", (0.52, 0.55, 0.4), 221)
    plaster("reboco_branco", (0.68, 0.65, 0.57), 241, (0.5, 0.45, 0.38))
    plaster("tinta_azul", (0.13, 0.235, 0.37), 261, (0.5, 0.45, 0.37))
    wood("madeira_verde", (0.13, 0.26, 0.19), 301, 6, 0.46)
    wood("madeira_azul", (0.12, 0.21, 0.33), 321, 6, 0.46)
    wood("madeira_velha", None, 341, 5)
    asphalt()
    cobble()
    roof()
    rust()
    concrete()
    concrete("ferro_verde", (0.12, 0.17, 0.14), 45)
    soil()
    tiles()
    cloth()
    stripes()
    bark()
    foliage()
    sign()


if __name__ == "__main__":
    all_textures()
    ns = "asfalto calcada reboco_amarelo tinta_azul telhado_barro ladrilho azulejo madeira_azul madeira_velha ferrugem lona_vermelha chao_mato trepadeira capim folha_coqueiro placa_mercado".split()
    s = Image.new("RGB", (1600, 1600), (120, 140, 160))
    for i, k in enumerate(ns):
        im = Image.open(os.path.join(OUT, k + ".png")).convert("RGBA").resize((396, 396 if k != "placa_mercado" else 90))
        s.paste(im, ((i % 4) * 400, (i // 4) * 400), im)
    s.save("/tmp/s/tex.png")
