"""MDW — interior do Mercado Público (14 x 10 m), semi-realista, com DUAS luzes pré-calculadas.

BK_Int*: malhas com lightmap apagado (sol entrando pelo telhado furado e pela porta) e aceso (lâmpadas do gerador).
Paredes altas ao fundo (-z) e à direita (+x); frente (+z) e esquerda (-x) baixas, do lado da câmera (giro -45°).
Coordenadas do jogo (Godot): x, y para cima, z. Aqui P(x, y, z) converte para o Blender.
Uso: python tools/blender/build_interior.py [--fast]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402

import mdw_bl as B  # noqa: E402

OUT = os.path.join(B.ROOT, "assets", "models", "interiores")
FAST = "--fast" in sys.argv
W, D, H, LOW = 7.0, 5.0, 4.4, 0.95
rnd = random.Random(1931)
M = {}


def P(x, y, z):
    return (x, -z, y)


def mats():
    m = B.mat
    M.update(piso=m("ladrilho", "ladrilho", scale=1.6), reb=m("reboco_amarelo", "reboco_amarelo", scale=4.5), azul=m("tinta_azul", "tinta_azul", scale=2.5),
             br=m("reboco_branco", "reboco_branco", scale=3.0), az=m("azulejo", "azulejo", scale=1.2), mad=m("madeira_velha", "madeira_velha", scale=1.1),
             madv=m("madeira_verde", "madeira_verde", scale=1.4), mada=m("madeira_azul", "madeira_azul", scale=1.4), fer=m("ferrugem", "ferrugem", scale=1.4),
             ferro=m("ferro_verde", "ferro_verde", scale=1.0), con=m("concreto", "concreto", scale=2.0), lv=m("lona_vermelha", "lona_vermelha", scale=1.5),
             la=m("lona_azul", "lona_azul", scale=1.5), terra=m("terra_seca", "terra_seca", scale=1.6), esc=m("vao_escuro", None, color=(0.025, 0.022, 0.02)),
             tij=m("tijolo", None, color=(0.36, 0.16, 0.1)), pap=m("papelao", None, color=(0.36, 0.25, 0.14)), saco=m("juta", None, color=(0.38, 0.3, 0.19)),
             lata=m("lata", None, color=(0.42, 0.42, 0.4)), verm=m("plastico_vermelho", None, color=(0.38, 0.055, 0.04)), ver=m("vidro_verde", None, color=(0.05, 0.13, 0.07)),
             branco=m("louca", None, color=(0.6, 0.58, 0.52)), corda=m("corda", None, color=(0.33, 0.25, 0.14)), col=m("colisao", None, color=(1, 0, 1)),
             lamp=m("vidro_lampada", None, color=(0.62, 0.6, 0.5)))


class Bld(B.Builder):
    def bx(self, c, s, mt, yaw=0.0, tilt=(0, 0), bev=0.0, taper=0.0):
        """caixa em coordenadas do jogo: c = centro (x,y,z), s = (x,y,z)"""
        n0 = len(self.bm.verts)
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            k = 1 - taper if v.co.z > 0 else 1
            v.co = Vector((v.co.x * s[0] * k, v.co.y * s[2] * k, v.co.z * s[1]))
        fs = list({f for v in vs for f in v.link_faces})
        if bev:
            es = list({e for f in fs for e in f.edges})
            r2 = bmesh.ops.bevel(self.bm, geom=es, offset=bev, segments=1, affect="EDGES")
            self.bm.verts.ensure_lookup_table()
            fs = list({f for v in self.bm.verts[n0:] for f in v.link_faces}) if True else r2["faces"]
            vs = list({v for f in fs for v in f.verts})
        mx = Matrix.Translation(P(*c)) @ Euler((tilt[0], tilt[1], yaw)).to_matrix().to_4x4()
        for v in vs:
            v.co = mx @ v.co
        self._tag(fs, mt)

    def cy(self, a, b, r0, r1, mt, seg=10, cap=True):
        self.cylinder(P(*a), P(*b), r0, r1, mt, seg, cap)

    def lathe(self, c, prof, mt, seg=12, tilt=(0, 0)):
        R = Euler((tilt[0], tilt[1], rnd.random() * 6)).to_matrix()
        rings = []
        for r, y in prof:
            rings.append([self.bm.verts.new(Vector(P(*c)) + R @ Vector((math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, y))) for i in range(seg)])
        fs = []
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                fs.append(self.bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i])))
        fs.append(self.bm.faces.new(rings[-1]))
        self._tag(fs, mt)

    def tube(self, pts, r, mt, seg=5):
        for a, b in zip(pts, pts[1:]):
            self.cy(a, b, r, r, mt, seg, False)


def cloth(b, corners, mt, sag=0.25, nx=14, ny=8, holes=0.0, seed=1):
    """toldo com caimento, ondas e rasgos; corners = 4 cantos (jogo), sentido a→b (x), d→c"""
    r = random.Random(seed)
    A, B_, C_, D_ = (Vector(P(*c)) for c in corners)
    g = []
    for j in range(ny + 1):
        v = j / ny
        row = []
        for i in range(nx + 1):
            u = i / nx
            p = (A * (1 - u) + B_ * u) * (1 - v) + (D_ * (1 - u) + C_ * u) * v
            p.z -= sag * 4 * u * (1 - u) * (0.35 + 0.65 * v) + 0.025 * math.sin(u * 17 + v * 5) + 0.02 * r.random()
            row.append(b.bm.verts.new(p))
        g.append(row)
    fs = []
    for j in range(ny):
        for i in range(nx):
            edge = j >= ny - 2
            if r.random() < holes * (2.4 if edge else 0.6):
                continue
            fc = b.bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
            fs.append(fc)
            k = (B_ - A).length / 1.5
            b.uvs.append((fc, [(a / nx * k, c / ny) for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]))
    b._tag(fs, mt)


def crate(b, x, y, z, yaw=0.0, s=(0.6, 0.36, 0.42), fill=None, tilt=(0, 0)):
    """caixote de feira com ripas"""
    R = Euler((tilt[0], tilt[1], yaw)).to_matrix()

    def pc(dx, dy, dz, sx, sy, sz):
        o = R @ Vector((dx, -dz, dy))
        b.bx((x + o.x, y + o.z, z - o.y), (sx, sy, sz), M["mad"], yaw, tilt)
    n = 3
    for i in range(n):
        yy = s[1] * (i + 0.5) / n
        for sg in (1, -1):
            pc(0, yy, sg * s[2] / 2, s[0], s[1] / n * 0.74, 0.016)
            pc(sg * s[0] / 2, yy, 0, 0.016, s[1] / n * 0.74, s[2])
    pc(0, 0.02, 0, s[0], 0.02, s[2])
    for sx in (1, -1):
        for sz in (1, -1):
            pc(sx * (s[0] / 2 - 0.03), s[1] / 2, sz * (s[2] / 2 - 0.03), 0.045, s[1], 0.045)
    if fill:
        for _ in range(9):
            r = rnd.uniform(0.045, 0.07)
            b.lathe((x + rnd.uniform(-.2, .2), y + s[1] * 0.55, z + rnd.uniform(-.12, .12)), [(r * .5, -r * .8), (r, 0), (r * .55, r * .8), (0.004, r)], fill, 7)


def sack(b, x, z, h=0.55, r=0.24, tilt=(0, 0), y=0.0):
    b.lathe((x, y, z), [(r * 0.85, 0), (r * 1.08, h * 0.16), (r * 1.02, h * 0.5), (r * 0.78, h * 0.78), (r * 0.36, h * 0.88), (r * 0.52, h), (0.02, h * 0.96)], M["saco"], 12, tilt)


def bottle(b, x, y, z, mt=None, tilt=(0, 0)):
    b.lathe((x, y, z), [(0.034, 0), (0.036, 0.02), (0.036, 0.15), (0.013, 0.21), (0.014, 0.27), (0.002, 0.272)], mt or M["ver"], 8, tilt)


def shell():
    f = Bld("BK_IntPiso")
    # piso em blocos de 2 m (alguns afundados) e buracos de terra
    for i in range(7):
        for j in range(5):
            x, z = -6 + i * 2, -4 + j * 2
            f.bx((x, -0.05 + rnd.uniform(-0.004, 0.0), z), (2.0, 0.1, 2.0), M["piso"], 0, (rnd.uniform(-.002, .002), rnd.uniform(-.002, .002)))
    for x, z, r in ((-1.9, 1.6, 0.55), (5.6, 2.9, 0.4), (-4.4, -0.7, 0.42), (1.9, -1.5, 0.3), (-5.6, 2.2, .35)):
        n = 11
        vs = [f.bm.verts.new(P(x + math.cos(k / n * math.tau) * r * rnd.uniform(.7, 1.2), 0.006, z + math.sin(k / n * math.tau) * r * rnd.uniform(.7, 1.2))) for k in range(n)]
        fc = f.bm.faces.new(vs)
        fc.normal_update()
        if fc.normal.z < 0:
            fc.normal_flip()
        f._tag([fc], M["terra"])
        for _ in range(9):
            a = rnd.random() * 6.28
            f.bx((x + math.cos(a) * r * 1.15, 0.015, z + math.sin(a) * r * 1.15), (rnd.uniform(.06, .14), 0.025, rnd.uniform(.05, .12)), rnd.choice((M["con"], M["tij"], M["br"])), rnd.random() * 3, (rnd.uniform(-.2, .2), rnd.uniform(-.2, .2)))
    f.bx((0, -0.03, D + 0.55), (2.1, 0.06, 1.3), M["con"])       # soleira

    w = Bld("BK_IntParedes")
    t = 0.32

    def wall_z(z, x0, x1, h, dirn):   # parede paralela a x; dirn = lado de dentro (+1 = +z)
        cz = z - dirn * t / 2
        cx, L = (x0 + x1) / 2, x1 - x0
        w.bx((cx, h / 2, cz), (L, h, t), M["reb"])
        w.bx((cx, 0.55 if h > 2 else h * .45, cz), (L + 0.0, 1.1 if h > 2 else h * .9, t + 0.05), M["azul"])
        if h > 2:
            w.bx((cx, 1.13, cz), (L, 0.07, t + 0.1), M["br"], bev=0.015)

    def wall_x(x, z0, z1, h, dirn):
        cx = x - dirn * t / 2
        cz, L = (z0 + z1) / 2, z1 - z0
        w.bx((cx, h / 2, cz), (t, h, L), M["reb"])
        w.bx((cx, 0.55 if h > 2 else h * .45, cz), (t + 0.05, 1.1 if h > 2 else h * .9, L), M["azul"])
        if h > 2:
            w.bx((cx, 1.13, cz), (t + 0.1, 0.07, L), M["br"], bev=0.015)
    wall_z(-D, -W - t, W + t, H, 1)
    wall_x(W, -D, D, H, -1)
    # paredes baixas do lado da câmera (corte): topo de alvenaria quebrada
    for x0, x1 in ((-W - t, -1.05), (1.05, W + t)):
        wall_z(D, x0, x1, LOW, -1)
    wall_x(-W, -D, D, LOW, 1)
    for k in range(46):
        if k < 26:
            x, z = -W - t / 2, -D + rnd.random() * 2 * D
        else:
            x, z = rnd.choice((-1, 1)) * rnd.uniform(1.2, W), D + t / 2
        w.bx((x, LOW + 0.03, z), (0.22, rnd.uniform(.05, .13), 0.11), M["tij"] if rnd.random() < .75 else M["reb"], rnd.choice((0, 1.57)) + rnd.uniform(-.1, .1))
    for sx in (-1.15, 1.15):                                        # ombreiras da porta
        w.bx((sx, 0.62, D + t / 2), (0.24, 1.24, t + 0.12), M["br"], bev=0.02)
    # janelas altas com arco e grade no fundo; uma fechada com tábuas
    for i, x in enumerate((-5.2, -2.2, 4.6)):
        w.bx((x, 2.75, -D + 0.02), (1.42, 1.62, 0.12), M["br"], bev=0.02)
        w.bx((x, 2.75, -D + 0.05), (1.16, 1.36, 0.1), M["esc"] if i == 1 else M["lamp"])
        w.bx((x, 1.93, -D + 0.1), (1.6, 0.09, 0.26), M["br"], bev=0.015)
        w.bx((x, 3.6, -D + 0.08), (1.62, 0.12, 0.2), M["br"], bev=0.02)
        for k in range(4):
            w.bx((x - 0.42 + k * 0.28, 2.75, -D + 0.11), (0.03, 1.36, 0.03), M["ferro"])
        for k in range(3):
            w.bx((x, 2.3 + k * 0.45, -D + 0.11), (1.16, 0.03, 0.03), M["ferro"])
        if i == 1:
            for k in range(4):
                w.bx((x + rnd.uniform(-.05, .05), 2.25 + k * 0.33, -D + 0.16), (1.5, 0.19, 0.03), M["mad"], 0, (0, rnd.uniform(-.09, .09)))
    for z in (-2.9, 0.3, 3.3):                                    # pilastras e nichos na parede direita
        w.bx((W - 0.06, H / 2, z), (0.2, H, 0.42), M["br"], bev=0.02)
    for z in (-1.3, 1.8):
        w.bx((W - 0.02, 2.75, z), (0.12, 1.5, 1.3), M["br"], bev=0.02)
        w.bx((W - 0.05, 2.75, z), (0.1, 1.26, 1.06), M["lamp"])
        for k in range(4):
            w.bx((W - 0.11, 2.75, z - 0.39 + k * 0.26), (0.03, 1.26, 0.03), M["ferro"])
        w.bx((W - 0.11, 2.75, z), (0.03, 0.03, 1.06), M["ferro"])
    w.bx((0, H + 0.03, -D - t / 2), (2 * W + 2 * t, 0.1, t + 0.06), M["con"])
    w.bx((W + t / 2, H + 0.03, 0), (t + 0.06, 0.1, 2 * D + t), M["con"])
    # azulejos atrás das bancas do fundo
    w.bx((-3.0, 1.45, -D + 0.012), (7.6, 0.62, 0.05), M["az"])
    # colunas de ferro fundido
    for x, z in ((-3.5, -1.6), (3.5, -1.6), (-3.5, 2.0), (3.5, 2.0)):
        hh = H if z < 0 or x > 0 else 1.9                          # a da frente-esquerda caiu
        w.bx((x, 0.12, z), (0.4, 0.24, 0.4), M["con"], bev=0.025)
        prof = [(0.15, 0.24), (0.15, 0.3), (0.105, 0.38), (0.1, 0.9), (0.125, 0.94), (0.1, 0.99), (0.088, min(hh, 3.6))]
        w.lathe((x, 0, z), prof + ([(0.14, 3.68), (0.19, 3.8), (0.19, 3.86)] if hh > 3 else []), M["ferro"], 14)
        if hh > 3:
            w.bx((x, 3.93, z), (0.44, 0.13, 0.44), M["ferro"], bev=0.02)
    # tesouras do telhado só no fundo e à direita (não tapam a câmera)
    w.bx((0, 4.08, -1.6), (2 * W, 0.2, 0.16), M["mad"])
    for x in (-5.2, -1.7, 1.7, 5.2):
        w.bx((x, 4.24, -3.3), (0.12, 0.17, 3.5), M["mad"], rnd.uniform(-.02, .02))
    for z in (-4.5, -3.7, -2.9, -2.2):
        w.bx((rnd.uniform(-.3, .3), 4.37, z), (2 * W - 0.4, 0.07, 0.06), M["mad"])

    o = Bld("BK_IntMoveis")
    furniture(o)
    return [f.finish(), w.finish(), o.finish()]


def stall(o, x, z, L=2.0, dep=0.8, awn="lv", broken=False, goods=True, seed=0):
    tilt = (0.0, 0.07 if broken else 0.0)
    o.bx((x, 0.42, z), (L, 0.84, dep), M["az"], 0, tilt)
    o.bx((x, 0.06, z), (L - 0.1, 0.12, dep + 0.02), M["con"], 0)
    o.bx((x, 0.88, z), (L + 0.12, 0.07, dep + 0.12), M["con"], 0, tilt, bev=0.018)
    for sx in (-1, 1):
        o.cy((x + sx * (L / 2 - .02), 0.9, z - dep / 2 + .05), (x + sx * (L / 2 - .02), 2.55, z - dep / 2 + .05), 0.024, 0.024, M["fer"], 6)
        if not (broken and sx > 0):
            o.cy((x + sx * (L / 2 - .02), 0.9, z + dep / 2 + .02), (x + sx * (L / 2 - .02), 2.1, z + dep / 2 + .02), 0.022, 0.022, M["fer"], 6)
    y1 = 2.55
    if broken:
        cloth(o, [(x - L / 2 - .1, y1, z - dep / 2), (x + L / 2 + .1, y1 - .25, z - dep / 2), (x + L / 2 + .15, 0.95, z + dep / 2 + .15), (x - L / 2 - .1, 2.05, z + dep / 2 + .35)], M[awn], 0.14, holes=0.12, seed=seed)
    else:
        cloth(o, [(x - L / 2 - .12, y1, z - dep / 2), (x + L / 2 + .12, y1, z - dep / 2), (x + L / 2 + .12, 2.06, z + dep / 2 + .4), (x - L / 2 - .12, 2.08, z + dep / 2 + .4)], M[awn], 0.13, holes=0.05, seed=seed)
    if goods:
        for k in range(3):
            bx = x - L / 2 + .36 + k * (L - .7) / 2
            if rnd.random() < 0.8:
                o.bx((bx, 0.95, z + rnd.uniform(-.06, .06)), (0.42, 0.07, 0.32), M["mad"], rnd.uniform(-.2, .2))
                mt = rnd.choice((M["terra"], M["saco"], M["pap"]))
                for _ in range(7):
                    r = rnd.uniform(.035, .055)
                    o.lathe((bx + rnd.uniform(-.14, .14), 1.0, z + rnd.uniform(-.1, .1)), [(r * .6, -r * .5), (r, 0), (r * .6, r * .7), (.003, r * .8)], mt, 6)
        # balança de prato
        o.bx((x + L / 2 - .3, 0.98, z - .12), (0.2, 0.12, 0.14), M["fer"], .2, bev=.01)
        o.cy((x + L / 2 - .3, 1.04, z - .12), (x + L / 2 - .3, 1.28, z - .12), .012, .012, M["ferro"], 6)
        o.lathe((x + L / 2 - .3, 1.26, z - .12), [(.03, 0), (.14, .035), (.15, .05), (.13, .045)], M["lata"], 12)


def furniture(o):
    stall(o, -5.2, -3.0, awn="lv", seed=1)
    stall(o, -0.8, -3.0, awn="la", seed=2)
    stall(o, -5.2, 0.6, awn="la", broken=True, goods=False, seed=3)
    # estante baixa junto à parede da esquerda
    for y in (0.08, 0.5, 0.92):
        o.bx((-6.62, y, -1.2), (0.46, 0.035, 2.4), M["mad"])
    for z in (-2.38, -1.2, -0.02):
        o.bx((-6.62, 0.5, z), (0.44, 0.96, 0.04), M["mad"])
    for y in (0.1, 0.52, 0.94):
        for k in range(9):
            if rnd.random() < 0.62:
                z = -2.25 + k * 0.26 + rnd.uniform(-.05, .05)
                c = rnd.random()
                if c < .4:
                    o.lathe((-6.62 + rnd.uniform(-.1, .1), y, z), [(.045, 0), (.045, .11), (.002, .111)], rnd.choice((M["lata"], M["fer"], M["verm"])), 9)
                elif c < .7:
                    bottle(o, -6.62 + rnd.uniform(-.1, .1), y, z, rnd.choice((M["ver"], M["lamp"])))
                else:
                    o.bx((-6.62, y + .09, z), (.24, .17, .18), M["pap"], rnd.uniform(-.3, .3))
    # escritório: mesa com gavetas, papéis, máquina de somar, cadeira caída
    o.bx((-2.6, 0.74, -4.42), (1.3, 0.05, 0.62), M["mad"], bev=.008)
    for sx in (-.45, .45):
        o.bx((-2.6 + sx, 0.36, -4.42), (0.36, 0.72, 0.56), M["mad"])
        for k in range(3):
            o.bx((-2.6 + sx, 0.16 + k * .22, -4.13), (0.31, 0.18, 0.03), M["madv"], 0)
            o.bx((-2.6 + sx, 0.16 + k * .22, -4.1), (0.08, 0.02, 0.03), M["lata"])
    for _ in range(8):
        o.bx((-2.6 + rnd.uniform(-.5, .5), 0.77 + rnd.random() * .01, -4.42 + rnd.uniform(-.2, .2)), (.21, .004, .29), M["branco"], rnd.random() * 3)
    o.bx((-2.95, 0.85, -4.5), (.24, .15, .28), M["ferro"], .3, bev=.02, taper=.25)
    # cadeira de madeira tombada
    for a, b_ in (((-1.5, .05, -3.95), (-1.05, .05, -3.9)), ((-1.5, .42, -4.0), (-1.05, .42, -3.95)), ((-1.5, .05, -3.6), (-1.05, .05, -3.55)), ((-1.5, .42, -3.65), (-.62, .42, -3.6)), ((-1.05, .05, -3.55), (-.62, .05, -3.5))):
        o.cy(a, b_, .018, .018, M["mad"], 6)
    o.bx((-1.05, .23, -3.75), (.03, .42, .42), M["mad"], .05)
    # caixotes (os que dão desmanche ficam em -6.2,2.9 e -5.2,3.3)
    crate(o, -6.2, 0, 2.9, .2, fill=M["terra"])
    crate(o, -5.2, 0, 3.3, 1.0)
    crate(o, -6.15, .37, 2.95, -.25, fill=M["saco"])
    crate(o, -5.9, 0, 3.95, .5)
    crate(o, 2.4, 0, 3.6, .2, fill=M["terra"])
    crate(o, 5.9, 0, .1, .15)
    crate(o, 5.95, .37, .1, -.2)
    crate(o, -2.2, 0, -.2, .9, tilt=(0, 1.2))
    for x, z, h, t in ((1.0, -4.45, .6, 0), (.55, -4.55, .52, .05), (.8, -4.05, .5, -.1), (6.4, 3.9, .6, 0), (6.45, 4.4, .55, .08), (5.95, 4.45, .5, -.1)):
        sack(o, x, z, h, .23, (t, t))
    o.lathe((2.0, .2, -4.3), [(.2, -.1), (.24, 0), (.24, .1), (.14, .22), (.12, .5), (.02, .52)], M["saco"], 10, (1.35, .3))
    # barril, tambor, botijão, engradado de garrafas
    o.lathe((6.35, 0, -1.25), [(.28, 0), (.33, .2), (.35, .42), (.33, .64), (.28, .84), (.26, .84), (.02, .82)], M["mad"], 16)
    for y in (.16, .42, .68):
        o.lathe((6.35, y, -1.25), [(.342, 0), (.352, .02), (.342, .04)], M["fer"], 16)
    o.lathe((3.05, 0, -4.35), [(.29, 0), (.29, .28), (.305, .3), (.29, .32), (.29, .58), (.305, .6), (.29, .62), (.29, .88), (.27, .9), (.02, .87)], M["fer"], 18)
    for k in range(2):
        o.bx((5.4 + k * .0, .16 + k * .3, 4.4), (.44, .26, .32), M["verm"], .1 + k * .25, bev=.01)
        for i in range(3):
            for j in range(2):
                bottle(o, 5.27 + i * .13, .1 + k * .3, 4.32 + j * .14)
    # carrinho de mão enferrujado
    o.bx((3.2, .42, .4), (.85, .26, .55), M["fer"], .5, (.05, .1), taper=-.35)
    o.lathe((3.72, .16, .1), [(.16, -.03), (.17, 0), (.16, .03), (.02, .03)], M["esc"], 14, (1.57, 0))
    for s in (-1, 1):
        o.cy((3.5, .26, .2 + s * .16), (2.35, .52, .8 + s * .24), .017, .017, M["fer"], 6)
    # viga caída com telhas quebradas
    o.bx((-1.6, .34, 2.75), (4.2, .19, .17), M["mad"], -.3, (0.08, .13))
    for _ in range(60):
        a, r = rnd.random() * 6.28, abs(rnd.gauss(0, .9))
        o.bx((-1.9 + math.cos(a) * r * 1.5, .02 + max(0, .12 - r * .1) * rnd.random(), 2.4 + math.sin(a) * r), (rnd.uniform(.08, .24), .02, rnd.uniform(.08, .16)), rnd.choice((M["tij"], M["tij"], M["con"], M["br"])), rnd.random() * 6, (rnd.uniform(-.35, .35), rnd.uniform(-.35, .35)))
    for _ in range(9):
        o.bx((-1.9 + rnd.uniform(-1.4, 1.4), .06, 2.5 + rnd.uniform(-.9, .9)), (rnd.uniform(.5, 1.3), .03, .1), M["mad"], rnd.random() * 3, (0, rnd.uniform(-.1, .1)))
    # quadro de força: conduítes; tomada do Orion
    o.bx((1.2, .45, -D + .045), (.13, .17, .04), M["branco"], bev=.008)
    for s in (-1, 1):
        o.bx((1.2 + s * .025, .45, -D + .068), (.016, .03, .01), M["esc"])
    o.tube([(1.2, .53, -D + .05), (1.2, 1.9, -D + .05), (2.6, 1.9, -D + .05)], .016, M["lata"], 6)
    o.tube([(2.6, 1.9, -D + .05), (2.6, 3.9, -D + .05), (2.6, 4.0, -1.62)], .016, M["lata"], 6)
    o.tube([(2.6, 1.2, -D + .06), (2.9, .35, -D + .08), (4.0, .06, -4.3), (4.6, .05, -3.9)], .02, M["esc"], 6)
    # lâmpadas penduradas (as que acendem) e fios
    for x, y, z in LAMPS:
        o.tube([(x, 4.0, z), (x + .02, y + .24, z)], .007, M["esc"], 4)
        o.lathe((x, y, z), [(.03, .24), (.05, .22), (.2, .1), (.22, .07), (.2, .085), (.02, .16)], M["ferro"], 14)
    # placas de preço, calendário e cartaz nas paredes
    for x, y, s_ in ((-4.1, 1.95, (.5, .34)), (.35, 2.2, (.42, .6)), (3.7, 1.75, (.36, .5))):
        o.bx((x, y, -D + .03), (s_[0], s_[1], .012), rnd.choice((M["branco"], M["madv"])), 0, (0, rnd.uniform(-.08, .08)))
    # prateleira de parede à direita
    for y in (1.35, 1.8):
        o.bx((W - .2, y, 2.9 - .6), (.3, .035, 1.3), M["mad"])
        for k in range(6):
            if rnd.random() < .7:
                bottle(o, W - .2, y + .02, 1.75 + k * .2, rnd.choice((M["ver"], M["lamp"], M["lata"])))
    # redes e cordas penduradas na viga do fundo
    for x in (-6.2, -3.9, .9):
        o.tube([(x, 4.0, -1.7), (x + .05, 3.3, -1.72), (x - .03, 2.7 + rnd.random() * .4, -1.7)], .014, M["corda"], 5)


LAMPS = [(-4.0, 2.75, -1.4), (0.6, 2.75, -1.4), (4.6, 2.75, -2.6), (4.9, 2.75, 1.4), (-3.6, 2.75, 2.6)]


def collisions():
    c = Bld("Interior_COL-colonly")
    t = .32
    c.bx((0, -.1, 0), (2 * W + 1, .2, 2 * D + 2.4), M["col"])
    c.bx((0, H / 2, -D - t / 2), (2 * W + 1, H, t), M["col"])
    c.bx((W + t / 2, H / 2, 0), (t, H, 2 * D), M["col"])
    c.bx((-W - t / 2, 1.5, 0), (t, 3.0, 2 * D), M["col"])
    for s in (-1, 1):
        c.bx((s * (W + 1.05) / 2, 1.5, D + t / 2), (W - 1.05, 3.0, t), M["col"])
    c.bx((0, 1.5, D + 1.35), (3.4, 3, .5), M["col"])
    for s in (-1, 1):                       # corredor da porta fechado dos lados
        c.bx((s * 1.3, 1.5, D + .7), (.5, 3, 1.4), M["col"])
    for x, z in ((-3.5, -1.6), (3.5, -1.6), (-3.5, 2.0), (3.5, 2.0)):
        c.bx((x, 1.5, z), (.34, 3, .34), M["col"])
    for x, z in ((-5.2, -3.0), (-.8, -3.0), (-5.2, .6)):
        c.bx((x, .5, z), (2.1, 1.0, .9), M["col"])
    c.bx((-6.62, .5, -1.2), (.5, 1, 2.4), M["col"])
    c.bx((-2.6, .4, -4.42), (1.3, .8, .62), M["col"])
    c.bx((-5.95, .35, 3.4), (.9, .7, 1.4), M["col"])
    c.bx((-5.2, .2, 3.3), (.5, .4, .6), M["col"], 1.0)
    c.bx((2.4, .2, 3.6), (.6, .4, .45), M["col"])
    c.bx((5.92, .35, .1), (.62, .7, .45), M["col"])
    c.bx((.8, .3, -4.4), (.8, .6, .8), M["col"])
    c.bx((6.3, .3, 4.3), (1.1, .6, 1.0), M["col"])
    c.bx((5.4, .3, 4.4), (.45, .6, .34), M["col"])
    c.bx((6.35, .4, -1.25), (.65, .85, .65), M["col"])
    c.bx((3.05, .45, -4.35), (.6, .9, .6), M["col"])
    c.bx((3.2, .3, .4), (.8, .6, .5), M["col"], .5)
    c.bx((-1.6, .2, 2.75), (4.0, .4, .22), M["col"], -.3)
    c.finish()


def shafts():
    """feixes de sol visíveis (malha com cor de vértice; o jogo anima e soma na tela)"""
    b = B.Builder("FX_Feixes")
    for x, z, r in HOLES:
        d = Vector(P(*SUN)).normalized()
        a = Vector(P(x, H + .4, z))
        k = a.z / -d.z
        e = a + d * k
        for ang in (0, 1.05, 2.1):
            s = d.cross(Vector((math.cos(ang), math.sin(ang), 0))).normalized() * r
            f = b.bm.faces.new([b.bm.verts.new(p) for p in (a - s, a + s, e + s * 1.5, e - s * 1.5)])
            b._tag([f], M["lamp"])
    ob = b.finish()
    uv = ob.data.uv_layers["UVMap"].data
    for p in ob.data.polygons:
        for l, c in zip(p.loop_indices, ((0, 0), (1, 0), (1, 1), (0, 1))):
            uv[l].uv = c
    return ob


HOLES = [(-2.6, .3, .5), (2.1, 1.2, .36), (-5.2, -1.3, .3), (4.4, -1.0, .24)]     # rombos no telhado
SUN = (0.42, -0.86, 0.16)


def main():
    os.makedirs(OUT, exist_ok=True)
    B.reset_scene()
    B._MATS.clear()
    mats()
    objs = shell()
    collisions()
    fx = shafts()
    sc = bpy.context.scene
    B.setup_lighting()
    for l in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(l)
    sc.cycles.diffuse_bounces = 4
    sc.cycles.max_bounces = 5
    sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.55
    # teto só para o bake: laje com rombos; paredes da câmera fechadas até em cima
    lid = B.Builder("TETO_bake")
    n = 56
    for i in range(n):
        for j in range(40):
            x, z = -W - .4 + (i + .5) * (2 * W + .8) / n, -D - .4 + (j + .5) * (2 * D + .8) / 40
            if any(math.hypot(x - hx, z - hz) < hr * (1 + .3 * math.sin(math.atan2(z - hz, x - hx) * 5)) for hx, hz, hr in HOLES):
                continue
            lid.box(P(x, H + .35, z), ((2 * W + .8) / n, (2 * D + .8) / 40, .05), M["mad"])
    lo = lid.finish()
    wl = B.Builder("PAREDE_bake")
    wl.box(P(-W - .5, 2.8, 0), (.1, 2 * D + 1, 3.6), M["reb"])
    for s in (-1, 1):
        wl.box(P(s * 4.2, 2.8, D + .45), (6.2, .1, 3.6), M["reb"])
    wl.box(P(0, 3.7, D + .45), (2.2, .1, 1.7), M["reb"])
    wo = wl.finish()
    for o in bpy.data.objects:
        if o.name.endswith("-colonly") or o.name.startswith("FX_"):
            o.hide_render = True
    lm = os.path.join(OUT, "lightmaps")
    res = {"BK_IntPiso": 1024, "BK_IntParedes": 2048, "BK_IntMoveis": 2048}
    for ob in objs:
        B.add_bake_uv(ob, 0.002, planar=(-7.2, -6.4, 14.4, 11.8) if ob.name == "BK_IntPiso" else None)
    sm = 12 if FAST else 90
    # 1) apagado: sol pelos rombos + claridade da porta e das janelas
    ld = bpy.data.lights.new("Sol", "SUN")
    ld.energy, ld.color, ld.angle = 13.0, (1.0, .82, .58), math.radians(1.2)
    so = bpy.data.objects.new("Sol", ld)
    so.rotation_euler = Vector(P(*SUN)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(so)
    ports = [((0, 1.4, D + .4), (1.9, 2.4), Vector((0, 1, 0)), 48, (1, .88, .72))]
    ports += [((x, 2.75, -D + .25), (1.1, 1.3), Vector((0, -1, 0)), 10, (.62, .76, 1)) for x in (-5.2, 4.6)]
    ports += [((W - .25, 2.75, z), (1.0, 1.2), Vector((-1, 0, 0)), 10, (.62, .76, 1)) for z in (-1.3, 1.8)]
    dl = []
    for c, s, d, e, col in ports:
        a = bpy.data.lights.new("porta", "AREA")
        a.shape, a.size, a.size_y, a.energy, a.color = "RECTANGLE", s[0], s[1], e, col
        o = bpy.data.objects.new("porta", a)
        o.location = P(*c)
        o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(o)
        dl.append(o)
    for ob in objs if "--sem-luz" not in sys.argv else []:
        r = res[ob.name] // (4 if FAST else 1)
        B.bake_lightmap(ob, r, os.path.join(lm, ob.name + "_apagado.png"), sm)
        print("bake apagado", ob.name)
    # 2) aceso: lâmpadas quentes + um resto da luz do dia
    ld.energy *= .8
    for o in dl:
        o.data.energy *= .6
    for x, y, z in LAMPS:
        a = bpy.data.lights.new("lamp", "SPOT")
        a.energy, a.color, a.shadow_soft_size, a.spot_size, a.spot_blend = 330, (1, .66, .34), .07, math.radians(150), .9
        o = bpy.data.objects.new("lamp", a)
        o.location = P(x, y + .04, z)
        sc.collection.objects.link(o)
    for ob in objs if "--sem-luz" not in sys.argv else []:
        r = res[ob.name] // (4 if FAST else 1)
        B.bake_lightmap(ob, r, os.path.join(lm, ob.name + "_aceso.png"), sm)
        print("bake aceso", ob.name)
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}
    print("tris", tris)
    ex = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("_bake")]
    B.export_glb(os.path.join(OUT, "mercado_interior.glb"), ex)
    print("GLB", os.path.getsize(os.path.join(OUT, "mercado_interior.glb")) // 1024)
    if "--ver" in sys.argv:
        lo.hide_render = wo.hide_render = True
        c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
        sc.collection.objects.link(c)
        sc.camera = c
        c.location = P(-8, 7.2, 9)
        c.rotation_euler = (Vector(P(0.3, .6, -.6)) - Vector(P(-8, 7.2, 9))).to_track_quat("-Z", "Y").to_euler()
        c.data.angle = math.radians(65)
        sc.view_settings.view_transform = "Standard"
        sc.cycles.samples = 24
        sc.render.resolution_x, sc.render.resolution_y = 1400, 800
        sc.render.filepath = "/tmp/s/int.png"
        bpy.ops.render.render(write_still=True)


main()
