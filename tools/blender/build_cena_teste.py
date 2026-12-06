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
import mdw_paint  # noqa: E402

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
def facade_window(b, x, y, z, w=1.15, h=1.75, door=False):
    """Janela/porta colonial: moldura de reboco branco + folhas de madeira pintada."""
    b.box((x, y - 0.05, z), (w + 0.36, 0.1, h + 0.36), M["reb_br"])
    b.box((x, y - 0.07, z), (w, 0.1, h), M["porta" if door else "janela"])
    b.box((x, y - 0.03, z + h / 2 + 0.3), (w + 0.6, 0.18, 0.14), M["reb_br"])  # verga
    if not door:
        b.box((x, y - 0.12, z - h / 2 - 0.2), (w + 0.5, 0.24, 0.1), M["reb_br"])  # peitoril


def colonial(name, x0, x1, y0, depth, height, wall_mat, floors, barrado=1.15, roof_h=2.3):
    b = B.Builder(name)
    w = x1 - x0
    cx = (x0 + x1) / 2
    cy = y0 + depth / 2
    b.box((cx, cy, height / 2), (w, depth, height), wall_mat, drop="tb")
    b.box((cx, cy, barrado / 2), (w + 0.06, depth + 0.06, barrado), M["azul"], drop="tb")  # barrado azul
    b.box((cx, cy, height - 0.15), (w + 0.3, depth + 0.3, 0.3), M["reb_br"], drop="tb")    # cimalha
    if floors > 1:
        b.box((cx, cy, height / 2), (w + 0.16, depth + 0.16, 0.22), M["reb_br"], drop="tb")  # faixa entre pisos
    # pilastras azuis na fachada (y0) e nos cantos
    n_pil = max(2, int(w / 3.6) + 1)
    for i in range(n_pil):
        px = x0 + 0.25 + i * (w - 0.5) / (n_pil - 1)
        b.box((px, y0 - 0.08, height / 2), (0.5, 0.2, height), M["azul"], drop="tb")
    bays = n_pil - 1
    for fl in range(floors):
        fz = fl * (height / floors)
        for i in range(bays):
            bx = x0 + 0.25 + (i + 0.5) * (w - 0.5) / bays
            if fl == 0 and i == bays // 2:
                facade_window(b, bx, y0, 1.45, 1.9, 2.7, door=True)
            elif fl == 0 and floors == 1 and i % 2 == 0:
                facade_window(b, bx, y0, 1.4, 1.3, 2.5, door=True)
            else:
                facade_window(b, bx, y0, fz + 2.0, 1.1, 1.7)
    # janelas laterais simples
    for side in (x0, x1):
        sgn = -1 if side == x0 else 1
        for fl in range(floors):
            b.box((side + sgn * 0.04, cy, fl * height / floors + 2.0), (0.1, 1.1, 1.6), M["janela"])
    b.hip_roof(cx, cy, height, w, depth, roof_h, 0.55, M["telha"])
    # entulho na calçada em frente
    for i in range(6):
        b.box((x0 + rnd.random() * w, y0 - 0.5 - rnd.random() * 1.2, 0.2),
              (0.3 + rnd.random() * 0.4, 0.25 + rnd.random() * 0.3, 0.12 + rnd.random() * 0.1),
              wall_mat, rot_z=rnd.random() * 3)
    ob = b.finish()
    col = B.Builder(name + "_COL-colonly")
    col.box((cx, cy, height / 2), (w + 0.2, depth + 0.2, height), M["col"])
    col.finish()
    return ob, (x0, x1, y0, depth, height)


# ------------------------------------------------------------------ props
def car(b, x, y, rot):
    import mathutils
    R = mathutils.Matrix.Rotation(rot, 3, "Z")
    P = lambda dx, dy, dz: tuple(Vector((x, y, 0)) + R @ Vector((dx, dy, dz)))
    b.box(P(0, 0, 0.62), (4.4, 1.76, 0.62), M["ferrugem"], rot_z=rot)
    b.box(P(1.55, 0, 0.98), (1.3, 1.7, 0.12), M["ferrugem"], rot_z=rot)            # capô
    b.box(P(-0.25, 0, 1.2), (2.3, 1.62, 0.62), M["ferrugem"], rot_z=rot, taper=0.22)  # cabine
    b.box(P(-0.25, 0, 1.22), (2.0, 1.66, 0.36), M["vidro"], rot_z=rot, taper=0.16)
    b.box(P(2.22, 0, 0.55), (0.14, 1.8, 0.24), M["concreto"], rot_z=rot)           # para-choques
    b.box(P(-2.22, 0, 0.55), (0.14, 1.8, 0.24), M["concreto"], rot_z=rot)
    for sx in (1.4, -1.35):
        for sy in (0.82, -0.82):
            c = Vector(P(sx, sy, 0.3))
            d = R @ Vector((0, 0.12, 0))
            b.cylinder(c - d, c + d, 0.33, 0.33, M["pneu"], seg=12)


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
    mdw_paint.all_textures()
    B.reset_scene()
    B._MATS.clear()
    materials()
    sun = B.setup_lighting()

    objs = []
    objs.append(build_ground())
    pa, da = colonial("BK_PredioA", -17.0, -1.0, 6.5, 8.0, 7.4, M["reb_am"], floors=2)
    pb, db = colonial("BK_PredioB", 2.5, 15.5, 6.5, 6.5, 4.4, M["reb_vd"], floors=1, barrado=1.0, roof_h=2.0)
    objs += [pa, pb]

    props = B.Builder("BK_Props")
    car(props, 7.5, -2.15, 0.12)
    barrier(props, 12.6, -2.6, -0.05)
    barrier(props, 14.7, -2.75, 0.18)
    props.cylinder((16.2, -2.9, 0), (16.2, -2.9, 0.75), 0.22, 0.04, M["cone"], seg=10)
    for px in (-8.0, 9.0):  # postes
        props.cylinder((px, 3.9, 0.15), (px, 3.9, 6.5), 0.12, 0.08, M["concreto"], seg=8)
        props.box((px, 3.3, 6.45), (0.12, 1.3, 0.1), M["concreto"])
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
    for _ in range(170):
        side = rnd.choice((1, -1, -1))
        x = rnd.uniform(-28, 28)
        y = side * rnd.uniform(6.6, 18) if side < 0 else rnd.uniform(6.4, 6.9) if rnd.random() < 0.6 else rnd.uniform(13.5, 18)
        if side > 0 and -1.0 < x < 2.5:
            y = rnd.uniform(6.5, 14)  # beco entre prédios tomado pelo mato
        grass_clump(mato, x, y, rnd.uniform(0.8, 1.6))
    for _ in range(40):  # mato nas rachaduras/beira do meio-fio
        grass_clump(mato, rnd.uniform(-28, 28), rnd.choice((3.25, -3.25)) + rnd.uniform(-0.15, 0.15), rnd.uniform(0.4, 0.8))
    for _ in range(22):  # tufos no meio do asfalto
        grass_clump(mato, rnd.uniform(-28, 28), rnd.uniform(-3, 3), rnd.uniform(0.3, 0.55))
    vines = UVBuilder("VG_Trepadeira")
    for x, w, h in ((-15.2, 3.2, 6.6), (-9.6, 2.4, 4.2), (-3.2, 3.4, 7.2)):
        vine_patch(vines, x, 6.5 - 0.2, 7.5, w, h)
    for x, w, h in ((4.2, 2.6, 3.4), (13.8, 2.8, 4.2)):
        vine_patch(vines, x, 6.5 - 0.2, 4.5, w, h)
    vg = [leaves.finish(), mato.finish(), vines.finish()]
    # placa do Mercado Público (prédio B) — iluminada pelo sol no Godot
    placa = UVBuilder("PLACA_Mercado")
    pv = [placa.bm.verts.new(Vector(p)) for p in ((7.0, 6.5 - 0.2, 3.15), (11.0, 6.5 - 0.2, 3.15), (11.0, 6.5 - 0.2, 4.0), (7.0, 6.5 - 0.2, 4.0))]
    f = placa.bm.faces.new(pv)
    f.material_index = placa._mi(M["placa"])
    placa._uvq.append((f, ((0, 0), (1, 0), (1, 1), (0, 1))))
    placa.finish()
    # luzes do mercado (ocultas até o gerador funcionar)
    luz = UVBuilder("LUZ_Mercado")
    for x, w, h in ((4.83, 1.25, 2.4), (9.0, 1.85, 2.6), (13.17, 1.25, 2.4)):
        z0 = 1.4 - h / 2
        lv = [luz.bm.verts.new(Vector(p)) for p in ((x - w / 2, 6.5 - 0.13, z0), (x + w / 2, 6.5 - 0.13, z0), (x + w / 2, 6.5 - 0.13, z0 + h), (x - w / 2, 6.5 - 0.13, z0 + h))]
        f = luz.bm.faces.new(lv)
        f.material_index = luz._mi(M["luz"])
        luz._uvq.append((f, ((0, 0), (1, 0), (1, 1), (0, 1))))
    luz.finish()
    lp = B.Builder("LUZ_Postes")
    for px in (-8.0, 9.0):
        lp.box((px, 2.8, 6.33), (0.26, 0.34, 0.12), M["luz"])
    lp.finish()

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
    res = {"BK_Chao": 2048, "BK_PredioA": 1024, "BK_PredioB": 1024, "BK_Props": 1024}
    lm_dir = os.path.join(OUT_DIR, "lightmaps")
    for ob in objs:
        B.add_bake_uv(ob, 0.006, planar=(-30.0, -20.5, 60.0, 41.0) if ob.name == "BK_Chao" else None)
    for o in bpy.data.objects:
        if o.name.endswith("-colonly") or o.name.startswith("LUZ_"):
            o.hide_render = True
    for ob in objs:
        r = res[ob.name] // (4 if FAST else 1)
        p = B.bake_lightmap(ob, r, os.path.join(lm_dir, ob.name + ".png"), samples=8 if FAST else 48)
        print("bake ok", ob.name, r, p)

    export = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and o.name != "Sol"]
    B.export_glb(os.path.join(OUT_DIR, "rua_colonial.glb"), export)
    print("GLB ok")


if __name__ == "__main__":
    main()
