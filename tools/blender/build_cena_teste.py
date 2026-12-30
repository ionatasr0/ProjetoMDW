"""MDW — autoria da CENA DE TESTE (rua colonial fictícia abandonada).

Gera assets/models/cena_teste/rua_colonial.glb + lightmaps assados no Cycles.
Objetos:
  BK_*  estáticos com lightmap (sombra de tarde pré-calculada) → shader baked_lit no Godot
  VG_*  vegetação (folhas, mato, trepadeira) → shader foliage no Godot (balanço ao vento)
  *-colonly  colisões (o importador do Godot cria StaticBody3D)
  SPAWN_* marcadores (Empty) para jogador/Orion

Executar (com bpy 5.x):  python tools/blender/build_cena_teste.py [--fast]
Convenção: Blender Z-up; no Godot (x, y, z)_blender → (x, z, -y).
"""
from __future__ import annotations

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import mdw_bl as B  # noqa: E402
import mdw_real  # noqa: E402

OUT_DIR = os.path.join(B.ROOT, "assets", "models", "cena_teste")
FAST = "--fast" in sys.argv
rnd = random.Random(42)

# ------------------------------------------------------------------ materiais
M = {}


def materials():
    M["asfalto"] = B.mat("asfalto", "asfalto", scale=6.0)
    M["faixa"] = B.mat("faixa_amarela", None, color=(0.86, 0.66, 0.12))
    M["calcada"] = B.mat("calcada", "calcada", scale=2.0)
    M["meiofio"] = B.mat("meio_fio", "concreto", scale=2.0)
    M["chao"] = B.mat("chao_mato", "chao_mato", scale=8.0)
    M["reb_am"] = B.mat("reboco_amarelo", "reboco_amarelo", scale=4.0)
    M["reb_vd"] = B.mat("reboco_verde", "reboco_verde", scale=4.0)
    M["reb_br"] = B.mat("reboco_branco", "reboco_branco", scale=3.0)
    M["azul"] = B.mat("tinta_azul", "tinta_azul", scale=2.5)
    M["telha"] = B.mat("telhado_barro", "telhado_barro", scale=3.0)
    M["janela"] = B.mat("madeira_verde", "madeira_verde", scale=1.6)
    M["porta"] = B.mat("madeira_azul", "madeira_azul", scale=2.4)
    M["escuro"] = B.mat("vao_escuro", None, color=(0.05, 0.045, 0.04))
    M["ferrugem"] = B.mat("ferrugem", "ferrugem", scale=1.8)
    M["pneu"] = B.mat("pneu", None, color=(0.06, 0.06, 0.06))
    M["vidro"] = B.mat("vidro_sujo", None, color=(0.12, 0.15, 0.15), rough=0.4)
    M["concreto"] = B.mat("concreto", "concreto", scale=2.0)
    M["alerta"] = B.mat("listras_alerta", "listras_alerta", scale=1.2)
    M["cone"] = B.mat("cone_laranja", None, color=(0.95, 0.38, 0.08), rough=0.6)
    M["tronco"] = B.mat("tronco_coqueiro", "tronco_coqueiro", scale=1.5)
    M["coco"] = B.mat("coco", None, color=(0.35, 0.42, 0.12))
    M["folha"] = B.mat("folha_coqueiro", "folha_coqueiro", alpha_clip=True)
    M["capim"] = B.mat("capim", "capim", alpha_clip=True)
    M["trepadeira"] = B.mat("trepadeira", "trepadeira", alpha_clip=True)
    M["col"] = B.mat("colisao", None, color=(1, 0, 1))
    M["terra"] = B.mat("terra_seca", "terra_seca", scale=3.0)
    M["placa"] = B.mat("placa_mercado", "placa_mercado")
    M["ferro"] = B.mat("ferro_verde", "ferro_verde", scale=1.0)
    M["mad"] = B.mat("madeira_velha", "madeira_velha", scale=1.2)
    M["fio"] = B.mat("fio", None, color=(0.025, 0.025, 0.028))
    M["cinza"] = B.mat("plastico_velho", None, color=(0.5, 0.48, 0.42))
    M["cromo"] = B.mat("cromo_velho", None, color=(0.17, 0.155, 0.14))
    M["luz"] = B.mat("luz_quente", None, color=(1.0, 0.78, 0.45), emission=(1.0, 0.7, 0.35, 3.0))


# ------------------------------------------------------------------ chão / rua
def build_ground():
    b = B.Builder("BK_Chao")
    b.box((0, 0, -0.05), (60, 7, 0.1), M["asfalto"], drop="b")
    for i in range(-14, 15):
        b.box((i * 2.0, 0, 0.004), (1.1, 0.14, 0.01), M["faixa"], drop="b")
    for sy in (1, -1):
        b.box((0, sy * 5.0, 0.075), (60, 3.0, 0.15), M["calcada"], drop="b")
        b.box((0, sy * 3.58, 0.08), (60, 0.16, 0.16), M["meiofio"], drop="b")
        b.box((0, sy * 13.5, -0.06), (60, 14.0, 0.1), M["chao"], drop="b")
        b.box((0, sy * 7.15, -0.03), (60, 1.3, 0.05), M["terra"], drop="b")   # terra seca na borda
    for _ in range(26):  # manchas de terra seca no capim
        sy = rnd.choice((1, -1))
        b.box((rnd.uniform(-28, 28), sy * rnd.uniform(8, 19), -0.035 + rnd.random() * 0.004),
              (rnd.uniform(1.5, 4.5), rnd.uniform(1.0, 3.0), 0.05), M["terra"], rot_z=rnd.random() * 3, drop="b")
    return b.finish()


# ------------------------------------------------------------------ prédios
def facade_window(b, x, y, z, w=1.15, h=1.75, door=False, leaf=True, seed=0):
    """vão colonial: cercadura em relevo, verga, peitoril, folhas almofadadas (porta) ou venezianas (janela)"""
    r = random.Random(int(x * 100 + z * 10) + seed)
    t = 0.17                                                            # cercadura
    for sx in (-1, 1):
        b.box((x + sx * (w / 2 + t / 2), y - 0.09, z), (t, 0.22, h), M["reb_br"])
    b.box((x, y - 0.1, z + h / 2 + 0.11), (w + 2 * t + 0.06, 0.26, 0.22), M["reb_br"])
    b.box((x, y - 0.15, z + h / 2 + 0.27), (w + 2 * t + 0.3, 0.34, 0.09), M["reb_br"])   # cornija da verga
    b.box((x, y - 0.012, z), (w, 0.03, h), M["escuro"])
    if not door:
        b.box((x, y - 0.17, z - h / 2 - 0.05), (w + 2 * t + 0.16, 0.38, 0.1), M["reb_br"])
        for sx in (-1, 1):
            b.box((x + sx * (w / 2), y - 0.1, z - h / 2 - 0.2), (0.12, 0.2, 0.2), M["reb_br"], taper=0.0)
    if not leaf:
        return
    m = M["porta" if door else "janela"]
    lw = w / 2 - 0.015
    if door:
        for sx in (-1, 1):
            cx = x + sx * (lw / 2 + 0.008)
            b.box((cx, y - 0.06, z), (lw, 0.05, h), m)
            for k, (zz, hh) in enumerate(((-0.33, 0.24), (-0.02, 0.28), (0.32, 0.26))):
                b.box((cx, y - 0.093, z + zz * h), (lw * 0.68, 0.03, hh * h), m)
        return
    for sx in (-1, 1):                                                  # venezianas: algumas abertas ou soltas
        op = r.random()
        ang = 0.0 if op < 0.5 else sx * r.uniform(0.5, 1.9)
        drop = -0.09 if op > 0.93 else 0.0
        hx, hy = x + sx * w / 2, y - 0.075
        dx, dy = -sx * math.cos(ang), -abs(math.sin(ang)) if ang else 0.0
        cx, cy = hx + dx * lw / 2, hy + dy * lw / 2
        rz = math.atan2(dy, dx)
        for q in (-1, 1):
            b.box((hx + dx * (lw / 2 + q * (lw / 2 - 0.035)), hy + dy * (lw / 2 + q * (lw / 2 - 0.035)), z + drop), (0.07, 0.045, h), m, rot_z=rz)
            b.box((cx, cy, z + drop + q * (h / 2 - 0.04)), (lw, 0.045, 0.08), m, rot_z=rz)
        n = int(h / 0.085)
        for k in range(n):
            if r.random() < 0.1:
                continue
            b.box((cx, cy, z + drop - h / 2 + 0.1 + k * (h - 0.2) / max(1, n - 1)), (lw - 0.12, 0.028, 0.06), m, rot_z=rz)


def balcony(b, x, y, z, w):
    """sacada de ferro com laje e mãos-francesas"""
    b.box((x, y - 0.42, z), (w, 0.84, 0.12), M["concreto"])
    for sx in (-1, 1):
        b.box((x + sx * (w / 2 - 0.25), y - 0.25, z - 0.17), (0.12, 0.45, 0.22), M["reb_br"], taper=0.0)
    for yy, x0, x1 in ((y - 0.8, x - w / 2 + .03, x + w / 2 - .03),):
        b.cylinder((x0, yy, z + 0.95), (x1, yy, z + 0.95), 0.028, 0.028, M["ferro"], seg=6)
        b.cylinder((x0, yy, z + 0.16), (x1, yy, z + 0.16), 0.018, 0.018, M["ferro"], seg=5)
        n = int((x1 - x0) / 0.13)
        for k in range(n + 1):
            xx = x0 + (x1 - x0) * k / n
            if rnd.random() < 0.07:
                continue
            b.cylinder((xx, yy, z + 0.05), (xx + (rnd.uniform(-.05, .05) if rnd.random() < .12 else 0), yy, z + 0.95), 0.011, 0.011, M["ferro"], seg=4, cap=False)
    for sx in (-1, 1):
        xx = x + sx * (w / 2 - .03)
        for zz, rr in ((0.95, .028), (0.16, .018)):
            b.cylinder((xx, y, z + zz), (xx, y - 0.8, z + zz), rr, rr, M["ferro"], seg=5)
        for k in range(1, 6):
            b.cylinder((xx, y - 0.8 * k / 6, z + .05), (xx, y - 0.8 * k / 6, z + .95), .011, .011, M["ferro"], seg=4, cap=False)


def eaves(b, x0, x1, y0, y1, z, ov):
    """bocas de telha no beiral + cachorros de madeira: dão a silhueta colonial"""
    s = 0.25
    n = int((x1 - x0 + 2 * ov) / s)
    for k in range(n):
        x = x0 - ov + (k + .5) * s
        if rnd.random() < 0.06:
            continue
        b.cylinder((x, y0 - ov - 0.05, z - 0.02), (x, y0 - ov + 0.42, z + 0.16), 0.085, 0.085, M["telha"], seg=7)
    n = int((y1 - y0 + 2 * ov) / s)
    for sx, xx in ((-1, x0 - ov), (1, x1 + ov)):
        for k in range(n):
            y = y0 - ov + (k + .5) * s
            if rnd.random() < 0.06:
                continue
            b.cylinder((xx + sx * .05, y, z - 0.02), (xx - sx * .42, y, z + 0.16), 0.085, 0.085, M["telha"], seg=7)
    for k in range(int((x1 - x0) / 0.8) + 1):
        b.box((x0 + k * 0.8, y0 - ov / 2, z - 0.17), (0.09, ov + 0.1, 0.12), M["mad"])


def ridge_tiles(b, p0, p1):
    p0, p1 = Vector(p0), Vector(p1)
    n = max(1, int((p1 - p0).length / 0.42))
    for k in range(n):
        a, c = p0.lerp(p1, k / n), p0.lerp(p1, (k + 1.12) / n)
        b.cylinder(a + Vector((0, 0, .02)), c + Vector((0, 0, .035)), 0.13, 0.115, M["telha"], seg=7)


def colonial(name, x0, x1, y0, depth, height, wall_mat, floors, barrado=1.15, roof_h=2.3, market=False):
    b = B.Builder(name)
    w = x1 - x0
    cx = (x0 + x1) / 2
    cy = y0 + depth / 2
    b.box((cx, cy, height / 2), (w, depth, height), wall_mat, drop="tb")
    b.box((cx, cy, barrado / 2), (w + 0.06, depth + 0.06, barrado), M["azul"], drop="tb")
    b.box((cx, cy, barrado + 0.04), (w + 0.14, depth + 0.14, 0.09), M["reb_br"], drop="b")
    b.box((cx, cy, 0.12), (w + 0.16, depth + 0.16, 0.24), M["concreto"], drop="b")              # soco
    for k, (dz, ex, hh) in enumerate(((0.52, 0.14, 0.1), (0.36, 0.26, 0.16), (0.16, 0.42, 0.2))):   # cimalha em degraus
        b.box((cx, cy, height - dz + 0.05), (w + ex, depth + ex, hh), M["reb_br"], drop="")
    if floors > 1:
        b.box((cx, cy, height / 2), (w + 0.22, depth + 0.22, 0.2), M["reb_br"])
        b.box((cx, cy, height / 2 + 0.14), (w + 0.34, depth + 0.34, 0.08), M["reb_br"])
    n_pil = max(2, int(w / 3.6) + 1)
    for i in range(n_pil):
        px = x0 + 0.25 + i * (w - 0.5) / (n_pil - 1)
        b.box((px, y0 - 0.08, height / 2 - 0.2), (0.46, 0.2, height - 0.5), M["azul"], drop="tb")
        b.box((px, y0 - 0.1, height - 0.72), (0.6, 0.27, 0.14), M["reb_br"])
        b.box((px, y0 - 0.1, 0.42), (0.58, 0.26, 0.5), M["reb_br"])
    bays = n_pil - 1
    for fl in range(floors):
        fz = fl * (height / floors)
        for i in range(bays):
            bx = x0 + 0.25 + (i + 0.5) * (w - 0.5) / bays
            if fl == 0 and i == bays // 2:
                facade_window(b, bx, y0, 1.45, 1.9, 2.7, door=True, leaf=not market)
            elif fl == 0 and floors == 1 and i % 2 == 0:
                facade_window(b, bx, y0, 1.4, 1.3, 2.5, door=True)
            elif fl == 1 and i in (0, bays // 2, bays - 1):
                facade_window(b, bx, y0, fz + 1.45, 1.2, 2.3, door=False)
                balcony(b, bx, y0, fz + 0.24, 2.4)
            else:
                facade_window(b, bx, y0, fz + 2.0, 1.1, 1.7)
    for side in (x0, x1):
        sgn = -1 if side == x0 else 1
        for fl in range(floors):
            for yy in ((cy - depth / 4, cy + depth / 4) if depth > 7 else (cy,)):
                z = fl * height / floors + 2.0
                b.box((side + sgn * 0.07, yy, z), (0.2, 1.4, 1.95), M["reb_br"])
                b.box((side + sgn * 0.13, yy, z), (0.12, 1.08, 1.62), M["janela"])
                b.box((side + sgn * 0.16, yy, z), (0.12, 0.03, 1.62), M["escuro"])
                b.box((side + sgn * 0.16, yy, z - 1.05), (0.34, 1.5, 0.1), M["reb_br"])
    ov = 0.55
    b.hip_roof(cx, cy, height, w, depth, roof_h, ov, M["telha"])
    eaves(b, x0, x1, y0, y0 + depth, height, ov)
    rd = max(0.0, (w - depth) / 2)
    r0, r1 = (cx - rd, cy, height + roof_h), (cx + rd, cy, height + roof_h)
    ridge_tiles(b, r0, r1)
    for q, rr in (((x0 - ov, y0 - ov, height), r0), ((x0 - ov, y0 + depth + ov, height), r0), ((x1 + ov, y0 - ov, height), r1), ((x1 + ov, y0 + depth + ov, height), r1)):
        ridge_tiles(b, q, rr)
    # calha caída, ar-condicionado, medidor e fio na parede
    gx = x0 + 0.62
    b.cylinder((gx, y0 - 0.2, 0.3), (gx, y0 - 0.2, height - 0.6), 0.05, 0.05, M["ferrugem"], seg=7)
    ax = x0 + w * (0.36 if floors > 1 else 0.68)
    az = height * (0.86 if floors > 1 else 0.8)
    b.box((ax, y0 - 0.3, az - .1), (0.82, 0.5, 0.52), M["cinza"])
    b.box((ax, y0 - 0.56, az - .1), (0.7, 0.03, 0.4), M["ferro"])
    b.box((ax, y0 - 0.25, az - 0.42), (0.7, 0.42, 0.05), M["ferrugem"])
    b.box((x1 - 1.0, y0 - 0.1, 1.75), (0.34, 0.16, 0.46), M["cinza"])
    b.cylinder((x1 - 1.0, y0 - 0.06, 1.95), (x1 - 1.0, y0 - 0.06, height - 0.6), 0.02, 0.02, M["fio"], seg=5)
    if market:   # degraus e marquise de telha sobre a porta
        b.box((cx, y0 - 0.32, 0.2), (2.7, 0.6, 0.12), M["concreto"])
    # entulho na calçada em frente
    for i in range(7):
        ex = x0 + rnd.random() * w
        if market and abs(ex - cx) < 1.8:
            continue
        b.box((ex, y0 - 0.45 - rnd.random() * 0.6, 0.2),
              (0.2 + rnd.random() * 0.4, 0.2 + rnd.random() * 0.25, 0.1 + rnd.random() * 0.12),
              rnd.choice((wall_mat, M["concreto"], M["reb_br"])), rot_z=rnd.random() * 3)
    ob = b.finish()
    col = B.Builder(name + "_COL-colonly")
    col.box((cx, cy, height / 2), (w + 0.2, depth + 0.2, height), M["col"])
    col.finish()
    return ob, (x0, x1, y0, depth, height)


# ------------------------------------------------------------------ props
def car(b, x, y, rot):
    """sedã popular dos anos 80/90, sem vidros e com pneus murchos"""
    import mathutils
    R = mathutils.Matrix.Rotation(rot, 3, "Z")
    P = lambda dx, dy, dz: Vector((x, y, 0)) + R @ Vector((dx, dy, dz))
    HW = 0.83
    # perfil da lataria (x, z): seção varrida com a cintura mais larga
    up = [(2.12, .46), (2.16, .62), (2.1, .78), (1.0, .93), (.3, .95), (-1.25, .97), (-2.05, .93), (-2.14, .72), (-2.12, .46)]
    rows = []
    for sy, wz in ((-1, 0.0), (1, 0.0)):
        rows.append([b.bm.verts.new(P(px, sy * (HW if pz > .5 else HW - .05), pz)) for px, pz in up])
    mid = [[b.bm.verts.new(P(px * .985, sy * HW * .9, pz + (.035 if pz > .7 else 0))) for px, pz in up] for sy in (-1, 1)]
    F = b.bm.faces.new
    fs = []
    n = len(up)
    for k in range(n - 1):
        fs += [F((rows[0][k + 1], rows[0][k], mid[0][k], mid[0][k + 1])), F((mid[0][k + 1], mid[0][k], mid[1][k], mid[1][k + 1])), F((mid[1][k + 1], mid[1][k], rows[1][k], rows[1][k + 1]))]
    b._tag(fs, M["ferrugem"])

    def side(sy):   # lateral com caixas de roda
        pts = [(2.12, .46), (2.16, .62), (2.1, .78), (1.0, .93), (.3, .95), (-1.25, .97), (-2.05, .93), (-2.14, .72), (-2.12, .46)]
        for cx in (-1.32, 1.36):
            pts += [(cx - .43 if cx < 0 else cx - .43, .3)]
            pts += [(cx + math.cos(math.pi - k / 7 * math.pi) * .4, .34 + math.sin(math.pi - k / 7 * math.pi) * .4) for k in range(8)]
            pts += [(cx + .43, .3)]
        vs = [b.bm.verts.new(P(px, sy * HW, pz)) for px, pz in pts]
        f = F(vs if sy < 0 else vs[::-1])
        b._tag([f], M["ferrugem"])
    side(-1)
    side(1)
    # teto e colunas
    rf = [(.52, .95, .78), (-.02, 1.38, .62), (-1.0, 1.4, .62), (-1.62, .97, .76)]
    T = [[P(px, sy * wy, pz) for px, pz, wy in rf] for sy in (-1, 1)]
    q = lambda a_, b_, c_, d_, m: b._tag([F([b.bm.verts.new(v) for v in (a_, b_, c_, d_)])], m)
    q(T[0][1], T[0][2], T[1][2], T[1][1], M["ferrugem"])
    q(T[0][1] - Vector((0, 0, .03)), T[1][1] - Vector((0, 0, .03)), T[1][2] - Vector((0, 0, .03)), T[0][2] - Vector((0, 0, .03)), M["escuro"])
    for sy in (0, 1):
        for a_, c_ in ((0, 1), (2, 3), (1, 2)):
            b.cylinder(T[sy][a_], T[sy][c_], .035, .035, M["ferrugem"], seg=6)
        b.cylinder(P(-.5, (-1, 1)[sy] * .77, .95), P(-.5, (-1, 1)[sy] * .62, 1.39), .035, .035, M["ferrugem"], seg=6)
    b.box(P(-.55, 0, .74), (2.1, 1.5, .4), M["escuro"], rot_z=rot)                        # interior escuro
    for dx in (.05, -.95):
        for dy in ((-.38, .38) if dx > 0 else (0,)):
            b.box(P(dx - .15, dy, 1.02), (.16, .5 if dx > 0 else 1.3, .46), M["pneu"], rot_z=rot)
    q(P(-1.0, .6, 1.37), P(-1.0, -.6, 1.37), P(-1.6, -.72, 1.0), P(-1.6, .72, 1.0), M["vidro"])   # vidro de trás sobrou
    # frente e traseira
    b.box(P(2.2, 0, .47), (.14, 1.74, .17), M["cromo"], rot_z=rot + .02)
    b.box(P(-2.2, 0, .5), (.14, 1.72, .17), M["cromo"], rot_z=rot - .05)
    b.box(P(2.14, 0, .69), (.05, .82, .15), M["escuro"], rot_z=rot)
    for sy in (-1, 1):
        b.box(P(2.13, sy * .61, .69), (.06, .3, .17), M["cinza"] if sy > 0 else M["escuro"], rot_z=rot)
        b.box(P(-2.12, sy * .62, .76), (.06, .3, .16), B.mat("lanterna", None, color=(.12, .012, .01)), rot_z=rot)
        for dx in (.28, -.5):                                                         # frestas das portas
            b.box(P(dx, sy * (HW + .001), .66), (.014, .012, .52), M["escuro"], rot_z=rot)
        b.box(P(-.12, sy * (HW + .012), .8), (.13, .03, .03), M["cromo"], rot_z=rot)
    b.box(P(1.1, .1, 1.0), (1.05, 1.35, .03), M["ferrugem"], rot_z=rot + .1)                 # capô solto
    for sx in (1.36, -1.32):
        for sy in (.74, -.74):
            flat = .05 if (sx + sy) > 0 else .02
            c_, d_ = P(sx, sy, .3 - flat), R @ Vector((0, .1, 0))
            b.cylinder(c_ - d_, c_ + d_, .31, .31, M["pneu"], seg=16)
            b.cylinder(c_ - d_ * 1.08, c_ + d_ * 1.08, .17, .17, M["ferrugem"], seg=12)


def wire(b, p0, p1, sag, r=0.016, n=10):
    p0, p1 = Vector(p0), Vector(p1)
    pts = [p0.lerp(p1, k / n) - Vector((0, 0, sag * 4 * (k / n) * (1 - k / n))) for k in range(n + 1)]
    for a, c in zip(pts, pts[1:]):
        b.cylinder(a, c, r, r, M["fio"], seg=4, cap=False)


def barrier(b, x, y, rot):
    b.box((x, y, 0.4), (2.0, 0.6, 0.8), M["alerta"], rot_z=rot, taper=0.45)
    b.box((x, y, 0.08), (2.0, 0.62, 0.16), M["concreto"], rot_z=rot)


def palm_trunk(b, x, y, h, lean, ang):
    pts = []
    for i in range(7):
        t = i / 6
        off = lean * t * t
        pts.append(Vector((x + math.cos(ang) * off, y + math.sin(ang) * off, t * h)))
    for i in range(6):
        b.cylinder(pts[i], pts[i + 1], 0.24 - i * 0.017, 0.24 - (i + 1) * 0.017, M["tronco"], seg=9, cap=(i == 5))
    top = pts[-1]
    for k in range(4):
        a = k * math.tau / 4
        c = top + Vector((math.cos(a) * 0.18, math.sin(a) * 0.18, -0.15))
        b.box(tuple(c), (0.2, 0.2, 0.2), M["coco"])
    return top


def palm_fronds(b, top, n=10):
    for k in range(n):
        a = k * math.tau / n + rnd.random() * 0.4
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        L = 3.0 + rnd.random() * 0.8
        up = 0.6 + rnd.random() * 0.5
        segs = 6
        prev = None
        for s in range(segs + 1):
            t = s / segs
            p = top + d * (L * t) + Vector((0, 0, up * t - (L * 0.75) * t * t))
            w = 0.55 * math.sin(math.pi * min(1, t * 1.1 + 0.05)) + 0.08
            l, r = p - side * w, p + side * w
            l.z -= w * 0.35
            r.z -= w * 0.35  # perfil em V
            vl, vr = b.bm.verts.new(l), b.bm.verts.new(r)
            if prev:
                f = b.bm.faces.new((prev[0], prev[1], vr, vl))
                f.material_index = b._mi(M["folha"])
                uvs = ((0, (s - 1) / segs), (1, (s - 1) / segs), (1, t), (0, t))
                b._uvq.append((f, uvs))
            prev = (vl, vr)


def grass_clump(b, x, y, s=1.0):
    for k in range(3):
        a = k * math.pi / 3 + rnd.random()
        d = Vector((math.cos(a), math.sin(a), 0)) * 0.55 * s
        h = (0.6 + rnd.random() * 0.4) * s
        c = Vector((x, y, -0.02))
        vs = [b.bm.verts.new(p) for p in (c - d, c + d, c + d + Vector((0, 0, h)), c - d + Vector((0, 0, h)))]
        f = b.bm.faces.new(vs)
        f.material_index = b._mi(M["capim"])
        b._uvq.append((f, ((0, 0), (1, 0), (1, 1), (0, 1))))


def vine_patch(b, x, y, ztop, w, h):
    vs = [b.bm.verts.new(Vector(p)) for p in ((x - w / 2, y, ztop - h), (x + w / 2, y, ztop - h),
                                               (x + w / 2, y, ztop), (x - w / 2, y, ztop))]
    f = b.bm.faces.new(vs)
    f.material_index = b._mi(M["trepadeira"])
    b._uvq.append((f, ((0, 0), (1, 0), (1, 1), (0, 1))))


class UVBuilder(B.Builder):
    """Builder com UV explícita para faces de vegetação."""

    def __init__(self, name):
        super().__init__(name)
        self._uvq = []

    def finish(self, collection=None, smooth=False):
        bm = self.bm
        uv = bm.loops.layers.uv.new("UVMap")
        for f, uvs in self._uvq:
            for loop, c in zip(f.loops, uvs):
                loop[uv].uv = c
        me = bpy.data.meshes.new(self.name)
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    bpy.context.scene.collection.objects.link(e)
    return e


# ------------------------------------------------------------------ montagem
def main():
    mdw_real.all_textures()
    B.reset_scene()
    B._MATS.clear()
    materials()
    sun = B.setup_lighting()

    objs = []
    objs.append(build_ground())
    pa, da = colonial("BK_PredioA", -17.0, -1.0, 6.5, 8.0, 7.4, M["reb_am"], floors=2)
    pb, db = colonial("BK_PredioB", 2.5, 15.5, 6.5, 6.5, 4.4, M["reb_vd"], floors=1, barrado=1.0, roof_h=2.0, market=True)
    objs += [pa, pb]

    props = B.Builder("BK_Props")
    car(props, 7.5, -2.15, 0.12)
    barrier(props, 12.6, -2.6, -0.05)
    barrier(props, 14.7, -2.75, 0.18)
    props.cylinder((16.2, -2.9, 0), (16.2, -2.9, 0.75), 0.22, 0.04, M["cone"], seg=10)
    for px in (-8.0, 9.0):  # postes
        props.cylinder((px, 3.9, 0.15), (px, 3.9, 6.5), 0.12, 0.08, M["concreto"], seg=8)
        props.box((px, 3.3, 6.45), (0.12, 1.3, 0.1), M["concreto"])
        props.box((px, 3.9, 7.2), (0.12, 2.0, 0.12), M["mad"])
        props.cylinder((px, 3.9, 6.4), (px, 3.9, 7.7), 0.08, 0.07, M["concreto"], seg=8)
        for dy in (-.85, -.35, .4, .85):
            props.cylinder((px, 3.9 + dy, 7.26), (px, 3.9 + dy, 7.42), .035, .02, M["cinza"], seg=6)
        props.cylinder((px + .3, 3.9, 5.2), (px + .3, 3.9, 6.05), .22, .22, M["ferro"], seg=12)
        props.box((px + .12, 3.9, 5.7), (.2, .1, .1), M["ferrugem"])
    for dy in (-.85, -.35, .4, .85):                                    # fiação da rua e ramais das casas
        wire(props, (-8, 3.9 + dy, 7.4), (9, 3.9 + dy, 7.4), .55 + .12 * dy)
        wire(props, (9, 3.9 + dy, 7.4), (27, 3.9 + dy, 7.4), .6)
        wire(props, (-28, 3.9 + dy, 7.4), (-8, 3.9 + dy, 7.4), .6)
    wire(props, (-8, 4.2, 6.9), (-2.0, 6.4, 6.6), .3)
    wire(props, (9, 4.2, 6.9), (14.5, 6.4, 3.9), .35)
    wire(props, (9, 4.0, 6.5), (9.5, 4.3, 1.9), -.5, .014)              # cabo partido pendurado
    leaves = UVBuilder("VG_Folhas")
    palms = [(-10.5, -9.0, 7.5, 1.3, 2.2), (-4.0, -12.0, 8.5, 1.8, 1.4), (5.5, -8.2, 7.0, 1.1, 0.4),
             (13.0, -12.5, 9.0, 2.0, 2.9), (20.0, -8.8, 7.8, 1.5, 1.0), (17.5, 10.5, 8.0, 1.4, 4.0),
             (-20.5, 9.5, 7.2, 1.2, 5.2)]
    for x, y, h, lean, ang in palms:
        top = palm_trunk(props, x, y, h, lean, ang)
        palm_fronds(leaves, top)
    objs.append(props.finish())
    pcol = B.Builder("Props_COL-colonly")
    pcol.box((7.5, -2.15, 0.8), (4.5, 1.9, 1.6), M["col"], rot_z=0.12)
    pcol.box((13.6, -2.7, 0.5), (4.4, 0.7, 1.0), M["col"], rot_z=0.06)
    for x, y, *_ in palms:
        pcol.box((x, y, 1.5), (0.5, 0.5, 3.0), M["col"])
    for px in (-8.0, 9.0):
        pcol.box((px, 3.9, 1.5), (0.3, 0.3, 3.0), M["col"])
    pcol.finish()

    mato = UVBuilder("VG_Mato")
    for _ in range(230):
        side = rnd.choice((1, -1, -1))
        x = rnd.uniform(-28, 28)
        y = side * rnd.uniform(6.6, 18) if side < 0 else rnd.uniform(6.4, 6.9) if rnd.random() < 0.6 else rnd.uniform(13.5, 18)
        if side > 0 and -1.0 < x < 2.5:
            y = rnd.uniform(6.5, 14)  # beco entre prédios tomado pelo mato
        grass_clump(mato, x, y, rnd.uniform(0.8, 1.6))
    for _ in range(40):  # mato nas rachaduras/beira do meio-fio
        grass_clump(mato, rnd.uniform(-28, 28), rnd.choice((3.25, -3.25)) + rnd.uniform(-0.15, 0.15), rnd.uniform(0.4, 0.8))
    for _ in range(34):  # tufos no meio do asfalto
        grass_clump(mato, rnd.uniform(-28, 28), rnd.uniform(-3, 3), rnd.uniform(0.3, 0.55))
    vines = UVBuilder("VG_Trepadeira")
    for x, w, h in ((-15.2, 3.2, 6.6), (-9.6, 2.4, 4.2), (-3.2, 3.4, 7.2)):
        vine_patch(vines, x, 6.5 - 0.2, 7.5, w, h)
    for x, w, h in ((3.4, 1.9, 3.2), (14.3, 2.2, 3.9), (11.4, 1.5, 1.9)):
        vine_patch(vines, x, 6.5 - 0.2, 4.5, w, h)
    vg = [leaves.finish(), mato.finish(), vines.finish()]
    # placa do Mercado Público (prédio B) — iluminada pelo sol no Godot
    placa = UVBuilder("PLACA_Mercado")
    pv = [placa.bm.verts.new(Vector(p)) for p in ((6.95, 6.5 - 0.32, 3.24), (11.05, 6.5 - 0.32, 3.24), (11.05, 6.5 - 0.32, 4.1), (6.95, 6.5 - 0.32, 4.1))]
    f = placa.bm.faces.new(pv)
    f.material_index = placa._mi(M["placa"])
    placa._uvq.append((f, ((0, 0), (1, 0), (1, 1), (0, 1))))
    placa.finish()
    # luzes do mercado (ocultas até o gerador funcionar)
    luz = UVBuilder("LUZ_Mercado")
    for x0, x1, z0, z1, yy in ((8.12, 9.88, .3, 2.76, 6.5 - .03), (4.2, 5.46, 2.55, 2.63, 6.5 - .1), (12.54, 13.8, 2.55, 2.63, 6.5 - .1),
                               (4.81, 4.85, .3, 2.6, 6.5 - .09), (13.15, 13.19, .3, 2.6, 6.5 - .09)):
        lv = [luz.bm.verts.new(Vector(p)) for p in ((x0, yy, z0), (x1, yy, z0), (x1, yy, z1), (x0, yy, z1))]
        f = luz.bm.faces.new(lv)
        f.material_index = luz._mi(M["luz"])
        luz._uvq.append((f, ((0, 0), (1, 0), (1, 1), (0, 1))))
    luz.finish()
    lp = B.Builder("LUZ_Postes")
    for px in (-8.0, 9.0):
        lp.box((px, 2.8, 6.33), (0.26, 0.34, 0.12), M["luz"])
    lp.finish()

    # porta do mercado: folhas e tábuas soltas (o jogo anima); origem na dobradiça
    for nm, hx, sg in (("DIN_Porta_E", 8.06, 1), ("DIN_Porta_D", 9.94, -1)):
        d = B.Builder(nm)
        lw = .93
        d.box((sg * lw / 2, 0, 0), (lw, .055, 2.64), M["porta"])
        for zz, hh in ((-.86, .7), (.0, .78), (.86, .7)):
            for q in (-1, 1):
                d.box((sg * lw / 2, q * .035, zz), (lw * .7, .03, hh), M["porta"])
                d.box((sg * lw / 2, q * .05, zz), (lw * .5, .02, hh * .72), M["porta"])
        d.box((sg * (lw - .1), -.06, -.05), (.05, .05, .2), M["ferrugem"])
        for zz in (-1.0, 1.0):
            d.box((sg * .16, -.034, zz), (.32, .02, .06), M["ferrugem"])
        o = d.finish()
        o.location = (hx, 6.5 - .1, 1.47)
    for k, (zz, an) in enumerate(((.95, .13), (1.62, -.17), (2.2, .07))):
        d = B.Builder("DIN_Tabua_%d" % (k + 1))
        d.box((0, 0, 0), (2.5, .035, .19), M["mad"])
        for q in (-1, 1):
            d.box((q * 1.12, -.02, .03), (.02, .02, .02), M["ferrugem"])
        o = d.finish()
        o.location = (9.0 + rnd.uniform(-.05, .05), 6.5 - .23, zz)
        o.rotation_euler = (0, an, 0)

    # colisão do chão: plano + calçadas com rampa nas bordas (degrau de 15 cm)
    cg = B.Builder("Chao_COL-colonly")
    cg.box((0, 0, -0.25), (64, 44, 0.5), M["col"])
    for sy in (1, -1):
        y0, y1 = sy * 3.5, sy * 6.5
        ylo, yhi = min(y0, y1), max(y0, y1)
        e = 0.35
        pts = [(ylo - e, 0.0), (ylo, 0.15), (yhi, 0.15), (yhi + e, 0.0)]
        # prisma extrudado em X
        vs0 = [cg.bm.verts.new(Vector((-30, y, z))) for y, z in pts]
        vs1 = [cg.bm.verts.new(Vector((30, y, z))) for y, z in pts]
        for i in range(3):
            f = cg.bm.faces.new((vs0[i], vs1[i], vs1[i + 1], vs0[i + 1]))
            f.material_index = cg._mi(M["col"])
    # limites invisíveis
    for c, s in (((0, 19, 2), (64, 0.5, 4)), ((0, -19, 2), (64, 0.5, 4)), ((27, 0, 2), (0.5, 40, 4)), ((-27, 0, 2), (0.5, 40, 4))):
        cg.box(c, s, M["col"])
    cg.finish()

    empty("SPAWN_Jogador", (-6.0, -1.0, 0.1))
    empty("SPAWN_Orion", (-7.5, -2.2, 1.6))

    # ---- bake (apenas BK_*) — as folhas e o mato projetam sombra no bake
    res = {"BK_Chao": 2048, "BK_PredioA": 2048, "BK_PredioB": 2048, "BK_Props": 1024}
    lm_dir = os.path.join(OUT_DIR, "lightmaps")
    for ob in objs:
        B.add_bake_uv(ob, 0.003, planar=(-30.0, -20.5, 60.0, 41.0) if ob.name == "BK_Chao" else None)
    for o in bpy.data.objects:
        if o.name.endswith("-colonly") or o.name.startswith(("LUZ_", "DIN_")):
            o.hide_render = True
    only = [a[5:] for a in sys.argv if a.startswith("--so=")]   # refaz só um lightmap
    for ob in objs:
        if only and ob.name not in only:
            continue
        r = res[ob.name] // (4 if FAST else 1)
        p = B.bake_lightmap(ob, r, os.path.join(lm_dir, ob.name + ".png"), samples=8 if FAST else 64)
        print("bake ok", ob.name, r, p)

    export = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and o.name != "Sol"]
    B.export_glb(os.path.join(OUT_DIR, "rua_colonial.glb"), export)
    print("GLB ok")


if __name__ == "__main__":
    main()
