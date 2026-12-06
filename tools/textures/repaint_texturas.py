"""MDW — repintura original (script) de texturas do cenário com cara de abandono.
Sobrescreve os PNGs extraídos do GLB (o Godot usa estes arquivos). Se o build do Blender for
rodado de novo, rode este script depois: python tools/textures/repaint_texturas.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = "assets/models/cena_teste/"
S = 1024  # pinta em 1024 e reduz para 512 (bordas suaves)


def fbm(n, beta, seed):
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    k = np.sqrt(np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None, :] ** 2)
    k[0, 0] = 1
    f /= k ** beta
    f[0, 0] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.min()
    return o / o.max()


def to_img(a):
    return Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "RGB")


# ------------------------------------------------------------ calçada de paralelepípedos
def calcada():
    rng = np.random.default_rng(1931)
    base = np.zeros((S, S, 3))
    grout = np.array([0.24, 0.21, 0.17])
    dirt = fbm(S, 1.8, 3)
    base[:] = grout * (0.7 + 0.5 * dirt[..., None])
    img = to_img(base)
    d = ImageDraw.Draw(img)
    hl = Image.new("L", (S, S), 0)   # realce (luz de cima/esquerda)
    dh = ImageDraw.Draw(hl)
    rows = 8
    rh = S / rows
    palette = [(0.55, 0.53, 0.5), (0.6, 0.57, 0.52), (0.5, 0.49, 0.48), (0.58, 0.52, 0.45), (0.47, 0.46, 0.45), (0.63, 0.6, 0.55)]
    for r in range(rows):
        x = -rng.uniform(0, rh)
        y0 = r * rh
        while x < S + rh:
            w = rh * rng.uniform(0.85, 1.35)
            if rng.random() < 0.05:   # pedra que falta
                x += w
                continue
            m = rh * 0.07
            jit = lambda: rng.uniform(-m * 0.6, m * 0.6)
            pts = [(x + m + jit(), y0 + m + jit()), (x + w * 0.5 + jit(), y0 + m * 0.6 + jit()), (x + w - m + jit(), y0 + m + jit()),
                   (x + w - m * 0.6 + jit(), y0 + rh * 0.5 + jit()), (x + w - m + jit(), y0 + rh - m + jit()),
                   (x + w * 0.5 + jit(), y0 + rh - m * 0.6 + jit()), (x + m + jit(), y0 + rh - m + jit()), (x + m * 0.6 + jit(), y0 + rh * 0.5 + jit())]
            c = np.array(palette[rng.integers(len(palette))]) * rng.uniform(0.88, 1.08)
            hi = tuple(int(min(1.0, v * 1.18) * 255) for v in c)
            lo = tuple(int(v * 0.72 * 255) for v in c)
            for ox in (-S, 0, S):   # repete nas bordas para não ter emenda
                p2 = [(px + ox, py) for px, py in pts]
                d.polygon(p2, fill=tuple(int(v * 255) for v in c))
                d.line([p2[7], p2[0], p2[1], p2[2]], fill=hi, width=max(2, int(m * 0.5)))   # aresta iluminada
                d.line([p2[3], p2[4], p2[5], p2[6]], fill=lo, width=max(2, int(m * 0.5)))   # aresta em sombra
            x += w
    a = np.asarray(img).astype(float) / 255
    grain = fbm(S, 0.9, 5)[..., None]
    a *= 0.86 + 0.24 * grain                       # granito granulado
    a *= (0.8 + 0.3 * fbm(S, 2.2, 6))[..., None]   # manchas grandes de sujeira
    stain = np.clip((fbm(S, 1.9, 7) - 0.62) * 3, 0, 1)[..., None]
    a = a * (1 - stain * 0.35) + np.array([0.28, 0.24, 0.17]) * stain * 0.35
    return to_img(a).resize((512, 512), Image.LANCZOS)


# ------------------------------------------------------------ pintura velha corroída
def ferrugem():
    paint = np.array([0.78, 0.72, 0.58])
    rust_d = np.array([0.36, 0.17, 0.08])
    rust_l = np.array([0.72, 0.36, 0.14])
    n1 = fbm(S, 1.5, 21)
    n2 = fbm(S, 0.7, 22)                   # grão fino
    yy = np.linspace(0, 1, S)[:, None]
    streak = fbm(S, 1.2, 23)
    streak = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).resize((S, 48)).resize((S, S))).astype(float) / 255
    corr = np.clip((n1 * 0.7 + n2 * 0.3 - 0.4) * 3.6, 0, 1)
    corr = np.maximum(corr, np.clip((streak - 0.55) * 3.0, 0, 1) * 0.7)   # escorridos
    a = paint * (0.85 + 0.2 * fbm(S, 2.0, 24))[..., None]
    rust = rust_d + (rust_l - rust_d) * n2[..., None]
    a = a * (1 - corr[..., None]) + rust * corr[..., None]
    pits = np.clip((n2 - 0.82) * 8, 0, 1) * corr
    a *= (1 - 0.6 * pits)[..., None]
    a *= (0.92 + 0.08 * (1 - yy))[..., None]
    return to_img(a).resize((512, 512), Image.LANCZOS)


if __name__ == "__main__":
    calcada().save(OUT + "rua_colonial_calcada.png")
    ferrugem().save(OUT + "rua_colonial_ferrugem.png")
    print("ok")
