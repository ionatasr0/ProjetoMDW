"""MDW — pintor de texturas "hand-painted" (originais, geradas por código).

Gera texturas tileáveis com aparência de pintura à mão: manchas de pincel,
variação de matiz, sujeira escorrida, desgaste de tinta. Usado pelos scripts
de autoria em Blender (tools/blender/*.py). Saída: PNG em assets/textures/.

Uso isolado:  python3 tools/blender/mdw_paint.py  (gera todas as texturas)
Requer numpy + Pillow.
"""
from __future__ import annotations

import os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")


# ---------------------------------------------------------------- ruído base
def vnoise(res: int, cx: int, cy: int, rng: np.random.Generator) -> np.ndarray:
    """Ruído de valor tileável (res x res), cx células em X e cy em Y."""
    g = rng.random((cy, cx))

    def axis(n: int, cells: int):
        c = np.arange(n) * cells / n
        i0 = np.floor(c).astype(int)
        f = c - i0
        f = f * f * (3 - 2 * f)
        return i0 % cells, (i0 + 1) % cells, f

    x0, x1, fx = axis(res, cx)
    y0, y1, fy = axis(res, cy)
    a = g[:, x0] * (1 - fx) + g[:, x1] * fx  # (cy, res)
    return a[y0, :] * (1 - fy)[:, None] + a[y1, :] * fy[:, None]


def fbm(res: int, base: int, rng, octaves: int = 5, aniso: float = 1.0) -> np.ndarray:
    out = np.zeros((res, res))
    amp, tot = 1.0, 0.0
    for i in range(octaves):
        c = base * (2 ** i)
        out += vnoise(res, max(1, int(c)), max(1, int(c * aniso)), rng) * amp
        tot += amp
        amp *= 0.5
    out /= tot
    out -= out.min()
    return out / max(out.max(), 1e-6)


def posterize(n: np.ndarray, steps: int = 6, soft: float = 0.35) -> np.ndarray:
    """Quantização suave: dá o aspecto de pinceladas em camadas."""
    q = np.round(n * steps) / steps
    return q * (1 - soft) + n * soft


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.asarray(a)[None, None, :] * (1 - t) + np.asarray(b)[None, None, :] * t if np.ndim(a) == 1 else a * (1 - t) + b * t


def lerp_img(a: np.ndarray, b, t: np.ndarray) -> np.ndarray:
    b = np.asarray(b, dtype=float)
    if b.ndim == 1:
        b = np.broadcast_to(b, a.shape)
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def solid(res: int, col) -> np.ndarray:
    return np.ones((res, res, 3)) * np.asarray(col, dtype=float)


def smooth(t, a, b):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name: str, rgb: np.ndarray, alpha: np.ndarray | None = None) -> str:
    os.makedirs(OUT, exist_ok=True)
    arr = np.clip(rgb, 0, 1)
    if alpha is not None:
        arr = np.concatenate([arr, np.clip(alpha, 0, 1)[..., None]], axis=2)
    img = Image.fromarray((arr * 255 + 0.5).astype(np.uint8), "RGBA" if alpha is not None else "RGB")
    # Blender: v=0 embaixo; numpy linha 0 = topo. Mantemos convenção de imagem.
    path = os.path.join(OUT, name + ".png")
    img.save(path, optimize=True)
    return path


# ---------------------------------------------------------------- texturas
def plaster(res, base, light, dirt, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 3, rng, 5))
    img = lerp_img(solid(res, base), light, n * 0.9)
    streak = fbm(res, 24, rng, 3, aniso=0.08)            # escorridos verticais
    img = lerp_img(img, dirt, smooth(streak, 0.62, 0.95) * 0.55)
    peel = fbm(res, 5, rng, 5)                            # reboco descascado
    m = smooth(peel, 0.78, 0.82)
    img = lerp_img(img, np.array(base) * 0.62 + np.array([0.12, 0.1, 0.08]), m * 0.85)
    edge = smooth(peel, 0.76, 0.78) - smooth(peel, 0.78, 0.80)
    img = lerp_img(img, np.array(base) * 0.45, np.clip(edge, 0, 1) * 0.5)
    speck = rng.random((res, res))
    img *= (1 - (speck > 0.985)[..., None] * 0.15)
    return img


def blue_paint(res, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 4, rng, 5))
    img = lerp_img(solid(res, (0.11, 0.25, 0.55)), (0.24, 0.42, 0.72), n)
    chips = fbm(res, 7, rng, 5)
    img = lerp_img(img, (0.86, 0.80, 0.66), smooth(chips, 0.76, 0.79))
    streak = fbm(res, 30, rng, 3, aniso=0.08)
    img = lerp_img(img, (0.08, 0.12, 0.2), smooth(streak, 0.7, 0.98) * 0.4)
    return img


def roof_tiles(res, seed, rows=8, cols=10):
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:res, 0:res] / res
    row = np.floor(v * rows).astype(int)
    fu = (u * cols + (row % 2) * 0.5) % 1.0
    col = np.floor(u * cols + (row % 2) * 0.5).astype(int) % cols
    fv = (v * rows) % 1.0
    tid = rng.random((rows, cols))
    base = np.array([0.62, 0.27, 0.14])
    var = tid[row, col][..., None]
    img = base * (0.82 + var * 0.35) + np.array([0.06, 0.02, -0.02]) * (var - 0.5)
    barrel = np.sin(fu * np.pi) ** 0.6                     # telha canal
    img = img * (0.55 + 0.45 * barrel[..., None])
    img = img * (0.7 + 0.3 * smooth(fv, 0.0, 0.25))[..., None]  # sombra da fiada de cima
    n = fbm(res, 6, rng, 4)
    img = lerp_img(img, (0.28, 0.3, 0.16), smooth(n, 0.68, 0.9) * 0.7)  # musgo
    soot = fbm(res, 3, rng, 4)
    img = lerp_img(img, (0.2, 0.12, 0.08), smooth(soot, 0.55, 0.95) * 0.35)
    return np.clip(img, 0, 1)


def asphalt(res, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 5, rng, 6), 5)
    img = lerp_img(solid(res, (0.2, 0.2, 0.21)), (0.36, 0.35, 0.34), n * 0.8)
    sp = rng.random((res, res))
    img = lerp_img(img, (0.55, 0.53, 0.5), (sp > 0.97) * 0.6)
    # rachaduras: caminhadas aleatórias
    crack = np.zeros((res, res))
    for _ in range(14):
        x, y = rng.integers(0, res, 2)
        ang = rng.random() * 6.28
        for _ in range(rng.integers(80, 260)):
            ang += rng.normal(0, 0.35)
            x = (x + np.cos(ang) * 2) % res
            y = (y + np.sin(ang) * 2) % res
            crack[int(y), int(x)] = 1
            crack[int(y) - 1, int(x)] = 0.5
    img = lerp_img(img, (0.08, 0.08, 0.08), crack * 0.9)
    return img


def pavers(res, seed, n=8):
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:res, 0:res] / res
    r = np.floor(v * n).astype(int)
    c = np.floor(u * n + (r % 2) * 0.5).astype(int) % n
    fu = (u * n + (r % 2) * 0.5) % 1
    fv = (v * n) % 1
    tid = rng.random((n, n))
    pal = np.array([[0.62, 0.57, 0.5], [0.7, 0.62, 0.5], [0.55, 0.5, 0.46], [0.66, 0.52, 0.42], [0.74, 0.7, 0.62]])
    pick = (rng.random((n, n)) * len(pal)).astype(int)
    img = pal[pick[r, c]] * (0.82 + 0.3 * tid[r, c])[..., None]
    noise = fbm(res, 8, rng, 4)
    img *= (0.85 + 0.25 * noise)[..., None]
    gap = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv))
    grout = 1 - smooth(gap, 0.03, 0.08)
    weeds = smooth(fbm(res, 4, rng, 4), 0.6, 0.8)
    gcol = lerp_img(solid(res, (0.18, 0.16, 0.13)), (0.3, 0.42, 0.14), weeds)
    img = img * (1 - grout[..., None]) + gcol * grout[..., None]
    img *= (0.8 + 0.2 * smooth(gap, 0.0, 0.2))[..., None]
    return img


def grass_ground(res, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 4, rng, 6), 6)
    img = lerp_img(solid(res, (0.40, 0.42, 0.20)), (0.62, 0.58, 0.30), n)   # capim queimado de sol
    d = fbm(res, 3, rng, 5)
    img = lerp_img(img, (0.6, 0.47, 0.3), smooth(d, 0.58, 0.76) * 0.9)
    blades = fbm(res, 64, rng, 2, aniso=0.25)
    img *= (0.85 + 0.3 * blades)[..., None]
    return img


def rust(res, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 4, rng, 6))
    paint = lerp_img(solid(res, (0.62, 0.55, 0.42)), (0.74, 0.68, 0.56), n)
    r = fbm(res, 5, rng, 6)
    rcol = lerp_img(solid(res, (0.36, 0.16, 0.07)), (0.68, 0.34, 0.12), fbm(res, 12, rng, 4))
    img = lerp_img(paint, rcol, smooth(r, 0.35, 0.55))
    holes = smooth(fbm(res, 9, rng, 4), 0.8, 0.86)
    img = lerp_img(img, (0.12, 0.06, 0.03), holes)
    return img


def wood_paint(res, seed, col=(0.14, 0.4, 0.38)):
    rng = np.random.default_rng(seed)
    grain = fbm(res, 40, rng, 3, aniso=0.05)
    planks = (np.mgrid[0:res, 0:res][1] / res * 6) % 1
    img = lerp_img(solid(res, col), np.array(col) * 1.35, grain * 0.5)
    wear = smooth(fbm(res, 6, rng, 5), 0.64, 0.7)
    img = lerp_img(img, (0.45, 0.33, 0.2), wear)
    img *= (1 - (planks < 0.04) * 0.45)[..., None]
    return img


def concrete(res, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 5, rng, 6))
    img = lerp_img(solid(res, (0.6, 0.58, 0.54)), (0.8, 0.78, 0.72), n)
    s = fbm(res, 20, rng, 3, aniso=0.1)
    return lerp_img(img, (0.35, 0.3, 0.24), smooth(s, 0.6, 0.95) * 0.5)


def hazard(res, seed):
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:res, 0:res] / res
    stripe = ((u + v) * 4) % 1 < 0.5
    img = np.where(stripe[..., None], np.array([0.92, 0.7, 0.12]), np.array([0.85, 0.83, 0.78]))
    return lerp_img(img, (0.4, 0.36, 0.3), smooth(fbm(res, 5, rng, 5), 0.55, 0.85) * 0.6)


def trunk(res, seed):
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:res, 0:res] / res
    rings = np.abs(((v * 14 + fbm(res, 4, rng, 3) * 0.3) % 1) - 0.5) * 2
    img = lerp_img(solid(res, (0.36, 0.3, 0.22)), (0.58, 0.5, 0.38), smooth(rings, 0.2, 0.9))
    fib = fbm(res, 48, rng, 2, aniso=0.1)
    return img * (0.85 + 0.3 * fib)[..., None]


def frond(res, seed):
    """Folha de coqueiro: nervura central em V, folíolos inclinados. RGBA."""
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:res, 0:res] / res
    v = 1 - v  # v=0 base (embaixo da imagem)
    du = np.abs(u - 0.5) * 2
    width = np.sin(np.clip(v, 0, 1) * np.pi) ** 0.6 * 0.98
    leaflet = ((v * 20 - du * 4.0) % 1.0)
    jitter = vnoise(res, 20, 3, rng) * 0.2
    a = (du < width) & (leaflet > 0.12 + jitter) & (v > 0.03) & (v < 0.99)
    a = a | ((du < 0.03) & (v < 0.98))
    tip = smooth(du / np.maximum(width, 1e-3), 0.6, 1.0)
    img = lerp_img(solid(res, (0.18, 0.36, 0.08)), (0.46, 0.6, 0.15), smooth(v, 0.1, 0.9) * 0.7)
    img = lerp_img(img, (0.72, 0.66, 0.3), tip * 0.6)
    img *= (0.75 + 0.35 * leaflet)[..., None]
    img = lerp_img(img, (0.62, 0.58, 0.3), (du < 0.03) * 0.8)
    return img, soften(a.astype(float))


def soften(a: np.ndarray, it: int = 2) -> np.ndarray:
    """Borda de alfa suave: mipmaps mantêm a cobertura (menos serrilhado/cintilação)."""
    for _ in range(it):
        a = (a * 4 + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 8
    return a


def dry_earth(res, seed):
    rng = np.random.default_rng(seed)
    n = posterize(fbm(res, 5, rng, 6), 6)
    img = lerp_img(solid(res, (0.58, 0.45, 0.3)), (0.74, 0.62, 0.44), n)
    c = fbm(res, 24, rng, 3)
    img = lerp_img(img, (0.4, 0.3, 0.2), smooth(np.abs(c - 0.5), 0.0, 0.03)[...] * 0.0 + (smooth(c, 0.7, 0.75) - smooth(c, 0.75, 0.8)) * 0.6)
    tufts = smooth(fbm(res, 6, rng, 4), 0.7, 0.85)
    return lerp_img(img, (0.5, 0.5, 0.26), tufts * 0.6)


def sign(res_w, res_h, text, sub):
    from PIL import ImageDraw, ImageFont
    rng = np.random.default_rng(31)
    base = lerp_img(np.ones((res_h, res_w, 3)) * np.array([0.9, 0.86, 0.74]), (0.75, 0.68, 0.55),
                    fbm(max(res_w, res_h), 6, rng, 4)[:res_h, :res_w])
    im = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    try:  # fonte do sistema com acentos (só na autoria; a textura vai pronta no GLB)
        f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(res_h * 0.36))
        f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(res_h * 0.15))
    except OSError:
        f1 = ImageFont.load_default(size=int(res_h * 0.36))
        f2 = ImageFont.load_default(size=int(res_h * 0.15))
    d.text((res_w / 2, res_h * 0.42), text, fill=(28, 62, 128), font=f1, anchor="mm")
    d.text((res_w / 2, res_h * 0.82), sub, fill=(120, 60, 30), font=f2, anchor="mm")
    d.rectangle((4, 4, res_w - 5, res_h - 5), outline=(28, 62, 128), width=6)
    arr = np.asarray(im).astype(float) / 255
    stain = fbm(max(res_w, res_h), 4, rng, 4)[:res_h, :res_w]
    return lerp_img(arr, (0.45, 0.38, 0.28), smooth(stain, 0.6, 0.9) * 0.5)


def grass_blades(res, seed):
    rng = np.random.default_rng(seed)
    img = np.zeros((res, res, 3))
    al = np.zeros((res, res))
    yy = np.arange(res)
    for _ in range(70):
        x0 = rng.random() * res
        h = rng.uniform(0.45, 0.98) * res
        w = rng.uniform(3, 7) * res / 256
        lean = rng.normal(0, 0.25) * res
        col = np.array([0.25, 0.42, 0.1]) * rng.uniform(0.8, 1.25) + np.array([0.1, 0.05, 0]) * rng.random()
        for y in range(int(h)):
            t = y / h
            cx = x0 + lean * t * t
            ww = w * (1 - t)
            row = res - 1 - y
            xs = np.arange(int(cx - ww - 1), int(cx + ww + 2))
            xs = xs[(xs >= 0) & (xs < res)]
            m = np.abs(xs - cx) <= ww
            xs = xs[m]
            al[row, xs] = 1
            img[row, xs] = col * (0.55 + 0.6 * t) + np.array([0.15, 0.12, 0.02]) * t * t
    return img, soften(al, 1)


def vine(res, seed):
    rng = np.random.default_rng(seed)
    img = np.zeros((res, res, 3))
    al = np.zeros((res, res))
    yy, xx = np.mgrid[0:res, 0:res]
    for _ in range(260):
        cx, cy = rng.random(2) * res
        r = rng.uniform(5, 13) * res / 256
        m = ((xx - cx) ** 2 / (r * r) + (yy - cy) ** 2 / (r * r * 0.5)) < 1
        col = np.array([0.16, 0.34, 0.08]) * rng.uniform(0.7, 1.5)
        img[m] = col * (0.8 + 0.4 * (1 - (yy[m] - cy + r) / (2 * r)))[..., None]
        al[m] = 1
    fade = smooth(np.mgrid[0:res, 0:res][0] / res, 1.0, 0.35)  # some embaixo
    al = al * (rng.random((res, res)) < (0.35 + 0.65 * fade))
    return img, al


def all_textures() -> dict:
    t = {}
    t["reboco_amarelo"] = save("reboco_amarelo", plaster(1024, (0.86, 0.7, 0.4), (0.96, 0.86, 0.58), (0.45, 0.36, 0.22), 11))
    t["reboco_verde"] = save("reboco_verde", plaster(1024, (0.72, 0.78, 0.62), (0.88, 0.9, 0.78), (0.4, 0.42, 0.32), 12))
    t["reboco_branco"] = save("reboco_branco", plaster(512, (0.84, 0.8, 0.72), (0.96, 0.94, 0.88), (0.5, 0.46, 0.38), 13))
    t["tinta_azul"] = save("tinta_azul", blue_paint(512, 14))
    t["telhado_barro"] = save("telhado_barro", roof_tiles(1024, 15))
    t["asfalto"] = save("asfalto", asphalt(1024, 16))
    t["calcada"] = save("calcada", pavers(512, 17))
    t["chao_mato"] = save("chao_mato", grass_ground(1024, 18))
    t["ferrugem"] = save("ferrugem", rust(512, 19))
    t["madeira_verde"] = save("madeira_verde", wood_paint(512, 20))
    t["madeira_azul"] = save("madeira_azul", wood_paint(512, 21, (0.12, 0.24, 0.48)))
    t["concreto"] = save("concreto", concrete(512, 22))
    t["listras_alerta"] = save("listras_alerta", hazard(256, 23))
    t["tronco_coqueiro"] = save("tronco_coqueiro", trunk(256, 24))
    t["folha_coqueiro"] = save("folha_coqueiro", *frond(512, 25))
    t["capim"] = save("capim", *grass_blades(256, 26))
    t["trepadeira"] = save("trepadeira", *vine(512, 27))
    t["terra_seca"] = save("terra_seca", dry_earth(512, 28))
    t["placa_mercado"] = save("placa_mercado", sign(1024, 256, "MERCADO PÚBLICO", "VILA DO TRAPICHE · 1931"))
    return t


if __name__ == "__main__":
    for k, p in all_textures().items():
        print(k, p)
