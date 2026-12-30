"""MDW — personagens humanos realistas (Caio, infectados e saqueador).

Corpo: MakeHuman (CC0). Roupa, cabelo, mochila, texturas e desgaste: originais, por este script.
Mantém o esqueleto (15 ossos, mesmos nomes e eixos) e as animações do GLB antigo — só as juntas mudam de lugar.
Uso: python tools/blender/build_humanos.py [caio silente corredor brutamontes saqueador] [--ver]
"""
from __future__ import annotations

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.kdtree import KDTree  # noqa: E402
from PIL import Image  # noqa: E402

import mdw_human as MHU  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BASE = os.path.join(ROOT, "tools", "godot", "base", "caio_rig.glb")
PART = {"pele": 1, "olho": 2, "camisa": 3, "casaco": 4, "calca": 5, "bota": 6, "cabelo": 7, "faixa": 8, "mochila": 9,
        "couro": 10, "sola": 11, "crosta": 12, "cilio": 13}
MAC = "macrodetails/"


def body_mix(cau, afr, asi=0.0, age="young", sex="male"):
    return {MAC + "caucasian-%s-%s" % (sex, age): cau, MAC + "african-%s-%s" % (sex, age): afr, MAC + "asian-%s-%s" % (sex, age): asi}


def lr(name, w):
    return {name % "l": w, name % "r": w}


C = {
    "caio": dict(
        out="personagens/caio.glb", tex=2048, tris=17000, height=1.78, seed=3,
        targets={**body_mix(0.55, 0.3, 0.15), MAC + "universal-male-young-maxmuscle-averageweight": 0.35,
                 "chin/chin-width-incr": 0.25, "chin/chin-jaw-drop-incr": 0.2, "nose/nose-width2-incr": 0.15, "nose/nose-hump-incr": 0.25,
                 "eyebrows/eyebrows-trans-down": 0.45, "eyebrows/eyebrows-trans-forward": 0.35, **lr("cheek/%s-cheek-bones-incr", 0.35),
                 **lr("cheek/%s-cheek-volume-decr", 0.35), "head/head-rectangular": 0.25, "mouth/mouth-lowerlip-volume-incr": 0.2},
        skin=(0.43, 0.25, 0.155), hair=(0.032, 0.021, 0.016), shirt=(0.56, 0.43, 0.28), coat=(0.135, 0.112, 0.102), pants=(0.25, 0.205, 0.125),
        boot=(0.21, 0.115, 0.06), curls=330, stubble=0.45, band=True, pack=True, sleeve=0.74, open=0.085, dirt=0.35, eye=(0.16, 0.085, 0.04)),
    "silente": dict(
        out="inimigos/silente.glb", tex=1024, tris=9000, height=1.76, seed=11,
        targets={**body_mix(0.4, 0.5, 0.1, "old"), MAC + "universal-male-old-minmuscle-minweight": 0.9, "head/head-fat-decr": 0.7,
                 **lr("cheek/%s-cheek-volume-decr", 1.0), **lr("eyes/%s-eye-push2-in", 0.6), "mouth/mouth-angles-down": 0.7, "chin/chin-jaw-drop-incr": 0.8},
        skin=(0.36, 0.37, 0.315), hair=(0.12, 0.11, 0.1), shirt=(0.36, 0.34, 0.29), coat=None, pants=(0.155, 0.145, 0.14),
        boot=None, curls=0, stubble=0.2, dirt=0.95, infected=1.0, tear=0.52, eye=(0.75, 0.95, 0.9)),
    "corredor": dict(
        out="inimigos/corredor.glb", tex=1024, tris=9000, height=1.8, seed=23,
        targets={**body_mix(0.6, 0.3, 0.1), MAC + "universal-male-young-averagemuscle-minweight": 0.8, "head/head-fat-decr": 0.6,
                 **lr("cheek/%s-cheek-volume-decr", 0.8), **lr("eyes/%s-eye-scale-incr", 0.5), "chin/chin-jaw-drop-incr": 0.6},
        skin=(0.47, 0.4, 0.33), hair=(0.1, 0.07, 0.045), shirt=(0.36, 0.06, 0.045), coat=None, pants=(0.12, 0.15, 0.2),
        boot=(0.3, 0.28, 0.26), curls=120, stubble=0.3, dirt=0.75, infected=0.55, tear=0.6, eye=(0.75, 0.95, 0.85)),
    "brutamontes": dict(
        out="inimigos/brutamontes.glb", tex=1024, tris=10000, height=1.8, seed=37,
        targets={**body_mix(0.4, 0.6), MAC + "universal-male-young-maxmuscle-maxweight": 1.0, "head/head-fat-decr": 0.2, "neck/neck-scale-horiz-incr": 0.8,
                 "eyebrows/eyebrows-trans-forward": 1.0, "chin/chin-prominent-incr": 0.7, "head/head-scale-horiz-decr": 0.2},
        skin=(0.32, 0.29, 0.25), hair=(0.08, 0.07, 0.065), shirt=(0.22, 0.2, 0.16), coat=None, pants=(0.14, 0.13, 0.115),
        boot=(0.13, 0.1, 0.08), curls=0, stubble=0.1, dirt=1.0, infected=1.0, tear=0.54, crust=110, eye=(1.0, 0.75, 0.3)),
    "saqueador": dict(
        out="inimigos/saqueador.glb", tex=1024, tris=10000, height=1.79, seed=53,
        targets={**body_mix(0.6, 0.4), MAC + "universal-male-young-averagemuscle-averageweight": 0.5, "head/head-square": 0.5, "nose/nose-hump-incr": 0.5},
        skin=(0.45, 0.29, 0.2), hair=(0.05, 0.04, 0.035), shirt=(0.2, 0.17, 0.14), coat=(0.17, 0.165, 0.12), pants=(0.13, 0.12, 0.11),
        boot=(0.09, 0.07, 0.055), curls=70, stubble=0.8, dirt=0.7, vest=True, mask=True, sleeve=0.95, open=0.02, eye=(0.12, 0.07, 0.04)),
}


# ------------------------------------------------------------------ ruído 3D (numpy)
def _h(ix, iy, iz, s):
    n = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + s * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def vn(p, s=0):
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                r = r + w * _h(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, s)
    return r


def fb(p, sc, oct=4, s=0, st=(1, 1, 1)):
    q = p * np.asarray(st) * sc
    r, a, t = 0, 1.0, 0
    for o in range(oct):
        r = r + vn(q * 2 ** o + 17.3 * o, s + o) * a
        t += a
        a *= 0.5
    return r / t


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ malhas
def make(h, faces, name, part, keep=None, W=True):
    faces = [[i for i, _ in f] for f in faces]
    if keep is not None:
        faces = [f for f in faces if all(keep[i] for i in f)]
    used = sorted({i for f in faces for i in f})
    m = {o: n for n, o in enumerate(used)}
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(h.v[i]) for i in used], [], [[m[i] for i in f] for f in faces])
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if W:
        for g, w in h.W.items():
            vg = None
            for o, n in m.items():
                if w[o] > 0.004:
                    vg = vg or ob.vertex_groups.new(name=g)
                    vg.add([n], float(w[o]), "REPLACE")
    ob["part"] = part
    return ob, used


def co(ob):
    a = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3).astype(np.float64)


def setco(ob, a):
    ob.data.vertices.foreach_set("co", a.astype(np.float32).ravel())
    ob.data.update()


def nrm(ob):
    ob.data.update()
    a = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("normal", a)
    return a.reshape(-1, 3).astype(np.float64)


def apply(ob, kind, **kw):
    m = ob.modifiers.new("m", kind)
    for k, v in kw.items():
        setattr(m, k, v)
    bpy.context.view_layer.objects.active = ob
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
        bpy.ops.object.modifier_apply(modifier=m.name)


def rigid(ob, bone):
    vg = ob.vertex_groups.new(name=bone)
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")


def from_bm(bm, name, part, bone):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob["part"] = part
    if bone:
        rigid(ob, bone)
    return ob


def rbox(c, s, name, part, bone, r=0.02, seg=2, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(r, min(s) * 0.45), segments=seg, affect="EDGES", profile=0.6)
    from mathutils import Euler
    R = Euler(rot).to_matrix()
    for v in bm.verts:
        v.co = R @ v.co + Vector(c)
    return from_bm(bm, name, part, bone)


def del_faces(ob, mask_v):
    """apaga faces cujos vértices estão todos marcados"""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    fs = [f for f in bm.faces if all(mask_v[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=fs, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def cut(ob, pt, no):
    """corte reto: joga fora o lado para onde `no` aponta"""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=pt, plane_no=no, clear_outer=True, dist=1e-5)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def cut_arms(h, ob, frac):
    """corta a manga perpendicular ao braço, na fração ombro→pulso"""
    for s, g in ((1, "_L"), (-1, "_R")):
        a, b = h.j["upper_arm" + g], h.j["wrist" + g]
        e = h.j["forearm" + g]
        z = a[2] + (b[2] - a[2]) * frac
        q = e + (b - e) * ((z - e[2]) / (b[2] - e[2])) if z < e[2] else a + (e - a) * ((z - a[2]) / (e[2] - a[2]))
        d = Vector((b - e) if z < e[2] else (e - a)).normalized()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        geo = [f for f in bm.faces if f.calc_center_median().x * s > 0.155 and f.calc_center_median().z < a[2] - 0.02]
        geo += list({e_ for f in geo for e_ in f.edges}) + list({v for f in geo for v in f.verts})
        r = bmesh.ops.bisect_plane(bm, geom=geo, plane_co=Vector(q), plane_no=d, dist=1e-5)
        kill = [f for f in bm.faces if f.calc_center_median().x * s > 0.155 + 0.0 and f.calc_center_median().z < a[2] - 0.02 and (f.calc_center_median() - Vector(q)).dot(d) > 0 and (abs(f.calc_center_median().x) > abs(q[0]) - 0.075)]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
    ob.data.update()


def border(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    r = [v.co.copy() for v in bm.verts if v.is_boundary]
    bm.free()
    return r


def folds(h, p, seed, amp):
    """dobras de tecido: mais fortes nas juntas e onde o pano sobra"""
    q = np.stack([p[:, 0], p[:, 1], p[:, 2] * 1.25 + np.abs(p[:, 0]) * 0.7 + p[:, 1] * 0.3], 1)
    a = fb(q, 8, 2, seed) - 0.5
    b = np.abs(fb(q, 6, 2, seed + 9) - 0.5)
    j = 0.22 * np.ones(len(p))
    for k, r in (("forearm_L", .13), ("forearm_R", .13), ("shin_L", .15), ("shin_R", .15), ("foot_L", .14), ("foot_R", .14), ("hips", .14),
                 ("upper_arm_L", .12), ("upper_arm_R", .12)):
        j += np.exp(-np.sum((p - h.j[k]) ** 2, 1) / (2 * (r * 0.6) ** 2))
    return (a * 1.1 - b * 0.9) * amp * np.clip(j, 0, 1.4)


def clothes(h, cfg, parts):
    rnd = random.Random(cfg["seed"])
    T = h.groups["helper-tights"]
    v = h.v
    hipz, neckz, footz = h.j["hips"][2], h.j["neck"][2], h.j["foot_L"][2]
    arm = h.W["upper_arm_L"] + h.W["upper_arm_R"] + h.W["forearm_L"] + h.W["forearm_R"]
    leg = h.W["thigh_L"] + h.W["thigh_R"] + h.W["shin_L"] + h.W["shin_R"]
    foot = h.W["foot_L"] + h.W["foot_R"]
    elb, wri = h.j["forearm_L"][2], h.j["wrist_L"][2]
    waist = hipz + 0.075
    sd = cfg["seed"]
    garm = []

    def armz(p):   # 0 no ombro, 1 no pulso
        return (h.j["upper_arm_L"][2] - p[:, 2]) / (h.j["upper_arm_L"][2] - wri)

    # calça
    keep = (v[:, 2] < waist + 0.03) & (arm < 0.3) & (v[:, 2] > footz - 0.05)
    ob, _ = make(h, T, "calca", "calca", keep)
    apply(ob, "SUBSURF", levels=1)
    p, n = co(ob), nrm(ob)
    low = ss(h.j["shin_L"][2] + 0.1, footz + 0.05, p[:, 2])
    off = 0.011 + 0.009 * low + 0.012 * ss(hipz - 0.05, hipz - 0.25, p[:, 2])
    p += n * (off + folds(h, p, sd, 0.02))[:, None]
    setco(ob, p)
    cut(ob, (0, 0, waist + 0.012), (0, 0, 1))
    cut(ob, (0, 0, footz + 0.018), (0, 0, -1))
    p = co(ob)
    if cfg.get("tear"):
        t = fb(p, 13, 3, sd + 4)
        del_faces(ob, (t > cfg["tear"] + 0.1) & (p[:, 2] < hipz - 0.2) | (p[:, 2] < footz + 0.05 + 0.16 * fb(p, 9, 2, sd + 5)))
    apply(ob, "SOLIDIFY", thickness=0.012, offset=-1, use_rim_only=True)
    garm.append(ob)
    parts.append(ob)
    if not cfg.get("infected"):   # bolsos cargo e cinto
        for s, g in ((1, "thigh_L"), (-1, "thigh_R")):
            j = h.j[g]
            parts.append(rbox((j[0] + s * 0.076, j[1] - 0.005, j[2] - 0.235), (0.032, 0.125, 0.15), "bolso", "calca", g, 0.012, 2, (0, s * -0.05, 0)))
            parts.append(rbox((j[0] + s * 0.081, j[1] - 0.005, j[2] - 0.165), (0.032, 0.135, 0.045), "aba", "calca", g, 0.01, 1, (0, s * -0.05, 0)))

    # camisa (ou camiseta rasgada)
    sl = 0.30
    keep = (v[:, 2] > waist - 0.09) & (v[:, 2] < neckz + 0.04) & ((arm < 0.5) | (armz(v) < sl + 0.12)) & (foot < 0.1)
    ob, _ = make(h, T, "camisa", "camisa", keep)
    apply(ob, "SUBSURF", levels=1)
    p, n = co(ob), nrm(ob)
    p += n * (0.009 + folds(h, p, sd + 20, 0.013) + 0.012 * ss(waist + 0.12, waist - 0.06, p[:, 2]))[:, None]
    setco(ob, p)
    cut(ob, (0, h.j["neck"][1], neckz + 0.0), (0, -0.36, 1))
    cut(ob, (0, 0, waist - 0.07), (0, 0, -1))
    cut_arms(h, ob, sl)
    p = co(ob)
    if cfg.get("tear"):
        t = fb(p, 10, 3, sd + 14)
        del_faces(ob, (t > cfg["tear"] + 0.03) | (p[:, 2] < waist - 0.06 + 0.12 * fb(p, 11, 2, sd + 6)))
    apply(ob, "SOLIDIFY", thickness=0.012, offset=-1, use_rim_only=True)
    garm.append(ob)
    parts.append(ob)

    # moletom / jaqueta aberta
    if cfg.get("coat"):
        sleeve = cfg["sleeve"]
        keep = (v[:, 2] > waist - 0.15) & (v[:, 2] < neckz + 0.03) & ((arm < 0.5) | (armz(v) < sleeve + 0.16))
        ob, _ = make(h, T, "casaco", "casaco", keep)
        apply(ob, "SUBSURF", levels=1)
        p, n = co(ob), nrm(ob)
        isarm = (np.abs(p[:, 0]) > 0.17) & (p[:, 2] < h.j["upper_arm_L"][2] - 0.03)
        roll = np.exp(-((armz(p) - sleeve) / 0.09) ** 2) * isarm * (1 if sleeve < 0.9 else 0.3)   # manga arregaçada
        hem = np.exp(-((p[:, 2] - (waist - 0.075)) / 0.022) ** 2) * ~isarm
        p += n * (0.021 + folds(h, p, sd + 40, 0.026) + 0.011 * roll + 0.004 * hem + 0.008 * ss(waist + 0.2, waist, p[:, 2]) * ~isarm)[:, None]
        setco(ob, p)
        cut(ob, (0, h.j["neck"][1], neckz - 0.004), (0, -0.33, 1))
        cut(ob, (0, 0, waist - 0.09), (0, 0, -1))
        cut_arms(h, ob, sleeve)
        bm = bmesh.new()                                   # abertura da frente, abrindo para baixo
        bm.from_mesh(ob.data)
        g0 = cfg["open"]
        for s_ in (1, -1):
            front = [f for f in bm.faces if f.calc_center_median().y < h.j["chest"][1] - 0.02 and f.calc_center_median().x * s_ > -0.03 and abs(f.calc_center_median().x) < 0.2]
            front += list({e_ for f in front for e_ in f.edges}) + list({v_ for f in front for v_ in f.verts})
            bmesh.ops.bisect_plane(bm, geom=front, plane_co=(s_ * g0 * 0.55, 0, neckz - 0.1), plane_no=Vector((s_, 0, g0 * 1.2)).normalized(), dist=1e-5)
        kill = [f for f in bm.faces if f.calc_center_median().y < h.j["chest"][1] - 0.02 and abs(f.calc_center_median().x) < g0 * 0.55 + (neckz - 0.1 - f.calc_center_median().z) * g0 * 1.2]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        ob.data.update()
        apply(ob, "SOLIDIFY", thickness=0.016, offset=-1, use_rim_only=True)
        garm.append(ob)
        parts.append(ob)
        # capuz caído em volta do pescoço
        nk = h.j["neck"]
        bm = bmesh.new()
        U, V_ = 28, 8
        ring = []
        for i in range(U + 1):
            a = -math.pi * 0.86 + i / U * math.pi * 1.72       # 0 = costas
            back = (math.cos(a) + 1) / 2
            r0 = 0.094 + 0.014 * back
            r = 0.027 + 0.03 * back ** 1.5
            c = Vector((math.sin(a) * r0 * 1.12, nk[1] + 0.012 + math.cos(a) * r0 * 0.95, nk[2] + 0.004 - 0.066 * (1 - back) ** 1.3 - 0.012 * back))
            out = Vector((math.sin(a), math.cos(a), 0))
            cur = []
            for k in range(V_):
                b = k / V_ * math.tau
                w = 1 + 0.18 * math.sin(a * 7 + b * 2 + sd)
                cur.append(bm.verts.new(c + out * (math.cos(b) * r * w) + Vector((0, 0, math.sin(b) * r * (0.75 + 0.3 * back)))))
            ring.append(cur)
        for i in range(U):
            for k in range(V_):
                bm.faces.new((ring[i][k], ring[i + 1][k], ring[i + 1][(k + 1) % V_], ring[i][(k + 1) % V_]))
        for r_ in (ring[0], ring[-1]):
            bm.faces.new(r_)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        hd = from_bm(bm, "capuz", "casaco", "chest")
        apply(hd, "SUBSURF", levels=1)
        parts.append(hd)

    # botas
    if cfg.get("boot"):
        keep = (foot + leg > 0.5) & (v[:, 2] < footz + 0.085)
        ob, _ = make(h, T, "bota", "bota", keep)
        apply(ob, "SUBSURF", levels=1)
        p, n = co(ob), nrm(ob)
        cuff = ss(footz + 0.03, footz + 0.09, p[:, 2])
        p += n * (0.011 + 0.008 * cuff + 0.004 * (fb(p, 20, 2, sd) - 0.5))[:, None]
        p[:, 2] = np.maximum(p[:, 2], 0.012) + 0.006
        setco(ob, p)
        apply(ob, "SOLIDIFY", thickness=0.012, offset=-1, use_rim_only=True)
        parts.append(ob)
        garm.append(ob)
        for g in ("foot_L", "foot_R"):   # sola
            s = 1 if g.endswith("L") else -1
            pts = [q for q in p if q[0] * s > 0 and q[2] < 0.05]
            pts = np.array(pts)
            bm = bmesh.new()
            from mathutils.geometry import convex_hull_2d
            hull = convex_hull_2d([Vector((a[0], a[1])) for a in pts])
            c = pts[:, :2].mean(0)
            ring0, ring1 = [], []
            for i in hull:
                d = (pts[i, :2] - c) * 1.03 + c
                ring0.append(bm.verts.new((d[0], d[1], 0.0)))
                ring1.append(bm.verts.new((d[0], d[1], 0.03)))
            bm.faces.new(ring0)
            bm.faces.new(ring1)
            for i in range(len(hull)):
                k = (i + 1) % len(hull)
                bm.faces.new((ring0[i], ring0[k], ring1[k], ring1[i]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            parts.append(from_bm(bm, "sola", "sola", g))
    return garm


def hair(h, cfg, parts):
    rnd = random.Random(cfg["seed"] + 1)
    e = h.j["eye_L"]
    body = h.groups["body"]
    pts = []
    for f in body:
        c = np.mean([h.v[i] for i, _ in f], 0)
        if h.W["head"][f[0][0]] < 0.6:
            continue
        y = c[1] - e[1]                                  # 0 na frente dos olhos, ~0.17 na nuca
        line = np.interp(y, [-0.02, 0.03, 0.055, 0.085, 0.12, 0.17], [0.062, 0.055, 0.022, 0.03, -0.03, -0.045])
        if c[2] - e[2] < line or (abs(c[0]) > 0.078 and c[2] - e[2] < 0.03):
            continue
        a, b, d = (Vector(h.v[f[i][0]]) for i in (0, 1, 2))
        n = (b - a).cross(d - a)
        pts.append((Vector(c), n.normalized(), n.length))
    if not pts or cfg["curls"] == 0:
        return
    ctr = Vector((0, e[1] + 0.095, e[2] + 0.03))
    tot = [p[2] for p in pts]
    bm = bmesh.new()
    full = cfg["curls"] >= 100
    if full:
        for c, n, a in pts:                                # base que fecha o couro cabeludo
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.0135, matrix=__import__("mathutils").Matrix.Translation(c + n * 0.006))
    for c, n, a in rnd.choices(pts, tot, k=cfg["curls"]):
        n = (c - ctr).normalized().lerp(n, 0.4)
        top = max(0.0, n.z)
        r = rnd.uniform(0.010, 0.0165) * (1.0 if full else 0.75)
        q = c + n * (rnd.uniform(0.006, 0.02) + 0.014 * top if full else 0.003)
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=__import__("mathutils").Matrix.Translation(q))
    ob = from_bm(bm, "cabelo", "cabelo", None)
    apply(ob, "REMESH", mode="VOXEL", voxel_size=0.0042)
    p, n = co(ob), nrm(ob)
    p += n * ((fb(p, 95, 2, 5) - 0.5) * 0.007)[:, None]
    setco(ob, p)
    apply(ob, "DECIMATE", ratio=min(1.0, (6400 if cfg["tex"] > 1024 else 2200) / max(1, len(ob.data.polygons) * 2)))
    rigid(ob, "head")
    parts.append(ob)


def extras(h, cfg, parts):
    e, nk, ch = h.j["eye_L"], h.j["neck"], h.j["chest"]
    bv = h.v[h.body]
    hd = h.W["head"][h.body] > 0.7
    if cfg.get("band") or cfg.get("mask"):
        def ring(z, z2, off, part, name, seg=36):
            bm = bmesh.new()
            cols = []
            H = bv[hd]
            c = np.array([0, e[1] + 0.09])
            for i in range(seg):
                a = i / seg * math.tau
                d = np.array([math.sin(a), -math.cos(a)])
                col = []
                for zz in z2:
                    S = H[(np.abs(H[:, 2] - z - zz) < 0.012) & (np.abs(H[:, 0]) < 0.081)]
                    r = max(((S[:, :2] - c) @ d).max(), 0.05) + off
                    col.append(bm.verts.new((c[0] + d[0] * r, c[1] + d[1] * r, z + zz + (0.012 * (d[1] > 0) * d[1]))))
                cols.append(col)
            for i in range(seg):
                for k in range(len(z2) - 1):
                    a, b = cols[i], cols[(i + 1) % seg]
                    bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            o = from_bm(bm, name, part, "head")
            apply(o, "SOLIDIFY", thickness=0.003, offset=0)
            parts.append(o)
        if cfg.get("band"):
            ring(e[2] + 0.05, (-0.008, 0.0, 0.008), 0.007, "faixa", "faixa")
        if cfg.get("mask"):   # pano no rosto
            ring(e[2] - 0.05, (-0.055, -0.03, -0.01, 0.012, 0.026), 0.006, "faixa", "pano")
            ring(e[2] + 0.075, (-0.02, 0.0, 0.02), 0.006, "couro", "boina")
    if cfg.get("pack"):
        y = ch[1] + 0.21
        z = ch[2] + 0.075
        o = rbox((0, y, z), (0.3, 0.15, 0.42), "mochila", "mochila", "chest", 0.06, 4)
        p = co(o)
        p[:, 1] += 0.03 * ss(z + 0.1, z - 0.2, p[:, 2]) * (p[:, 1] > y)
        p += nrm(o) * ((fb(p, 14, 3, 3) - 0.5) * 0.016)[:, None]
        setco(o, p)
        parts.append(o)
        parts.append(rbox((0, y + 0.095, z - 0.085), (0.23, 0.06, 0.18), "bolsao", "mochila", "chest", 0.03, 3))
        parts.append(rbox((0, y + 0.02, z + 0.185), (0.27, 0.16, 0.07), "tampa", "mochila", "chest", 0.03, 3, (0.12, 0, 0)))
        for s in (1, -1):
            parts.append(rbox((s * 0.165, y, z - 0.1), (0.045, 0.09, 0.17), "lateral", "mochila", "chest", 0.02, 2))
            parts.append(rbox((s * 0.06, y + 0.13, z - 0.04), (0.022, 0.012, 0.3), "fivela", "couro", "chest", 0.004, 1))
    if cfg.get("pack") or cfg.get("vest"):   # alças que seguem o ombro
        from mathutils.bvhtree import BVHTree
        surf = [o for o in parts if o["part"] == ("casaco" if cfg.get("coat") else "camisa")][0]
        bmg = bmesh.new()
        bmg.from_mesh(surf.data)
        tree = BVHTree.FromBMesh(bmg)
        bmg.free()
        for s in (1, -1):
            path = []
            zc = h.j["upper_arm_L"][2] - 0.06
            for t in np.linspace(0, 1, 20):
                a = math.pi * (-0.1 + 1.36 * t)             # costas → ombro → peito
                x = s * (0.1 + 0.045 * max(0, t - 0.6) / 0.4)
                d = Vector((0, math.cos(a), math.sin(a)))
                o_ = Vector((x, ch[1], zc))
                hit = tree.ray_cast(o_ + d * 0.6, -d, 0.6)[0]
                if hit is not None:
                    path.append(hit + d * 0.012)
            for _ in range(3):
                path = [path[0]] + [(path[i - 1] + path[i] * 2 + path[i + 1]) / 4 for i in range(1, len(path) - 1)] + [path[-1]]
            bm = bmesh.new()
            prev = None
            for i, q in enumerate(path):
                l, r = bm.verts.new(q + Vector((-0.022, 0, 0))), bm.verts.new(q + Vector((0.022, 0, 0)))
                if prev:
                    bm.faces.new((prev[0], prev[1], r, l))
                prev = (l, r)
            o = from_bm(bm, "alca", "mochila" if cfg.get("pack") else "couro", "chest")
            apply(o, "SOLIDIFY", thickness=0.012, offset=0)
            parts.append(o)
    if cfg.get("vest"):
        for x, z in ((-0.095, 0.02), (0.0, 0.02), (0.095, 0.02), (-0.08, 0.13)):
            fr = [q for q in co([o for o in parts if o["part"] == "casaco"][0]) if abs(q[0] - x) < 0.05 and abs(q[2] - ch[2] - z) < 0.05]
            y = min(q[1] for q in fr) if fr else ch[1] - 0.14
            parts.append(rbox((x, y - 0.012, ch[2] + z), (0.078, 0.045, 0.1), "bolsa", "couro", "chest", 0.012, 2))
    if cfg.get("crust"):   # placas minerais na frente do corpo e nos braços
        rnd = random.Random(5)
        T = [f for f in h.groups["body"]]
        cand = []
        for f in T:
            c = np.mean([h.v[i] for i, _ in f], 0)
            a, b, d = (Vector(h.v[f[i][0]]) for i in (0, 1, 2))
            n = (b - a).cross(d - a)
            ar = n.length
            n.normalize()
            g = max(h.W, key=lambda k: h.W[k][f[0][0]])
            if (g in ("chest", "spine") and n.y < -0.25) or (g.startswith(("upper_arm", "forearm")) and c[2] > h.j["wrist_L"][2] and n.y < 0.3) or (g == "head" and c[2] > e[2] + 0.04):
                cand.append((Vector(c), n, ar, g))
        by = {}
        for c, n, a, g in rnd.choices(cand, [x[2] for x in cand], k=cfg["crust"]):
            by.setdefault(g, []).append((c, n))
        for g, L in by.items():
            bm = bmesh.new()
            for c, n in L:
                r = rnd.uniform(0.03, 0.085) * (0.5 if g == "head" else 0.75 if "arm" in g else 1)
                M = __import__("mathutils").Matrix.Translation(c) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4()
                res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=M)
                tilt = Vector((rnd.uniform(-.5, .5), rnd.uniform(-.5, .5), rnd.uniform(-.2, .9)))
                for v in res["verts"]:                     # placa achatada, borda quebrada, levemente levantada
                    d = v.co - c
                    hn = d.dot(n)
                    fl = d - n * hn
                    k = 0.65 + 0.75 * float(vn(np.array([[v.co.x, v.co.y, v.co.z]]) * 38, 3)[0])
                    v.co = c + fl * k + n * (hn * 0.3 + 0.35 * fl.dot(tilt) + 0.012)
            o = from_bm(bm, "crosta_" + g, "crosta", g)
            parts.append(o)


def build_mesh(cfg):
    h = MHU.Human(cfg["targets"], cfg["height"])
    parts = []
    garm = clothes(h, cfg, parts)
    hair(h, cfg, parts)
    extras(h, cfg, parts)
    # corpo: tira o que a roupa cobre
    ob, used = make(h, h.groups["body"], "pele", "pele")
    kd, kb = KDTree(sum(len(g.data.vertices) for g in garm)), []
    k = 0
    for g in garm:
        for q in co(g):
            kd.insert(q, k)
            k += 1
    kd.balance()
    for g in garm:
        bmg = bmesh.new()
        bmg.from_mesh(g.data)
        bmg.free()
    P, N = co(ob), nrm(ob)
    # ponto coberto = um raio para fora bate numa roupa a menos de 7 cm
    from mathutils.bvhtree import BVHTree
    trees = []
    for g in garm:
        bmg = bmesh.new()
        bmg.from_mesh(g.data)
        trees.append(BVHTree.FromBMesh(bmg))
        bmg.free()
    hid = np.zeros(len(P), bool)
    for i in range(len(P)):
        q, n = Vector(P[i]), Vector(N[i])
        hid[i] = any(t.ray_cast(q - n * 0.002, n, 0.08)[0] is not None for t in trees)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    keep = ~hid
    for _ in range(2):                                   # margem de 2 anéis para não abrir fresta
        k2 = keep.copy()
        for ed in bm.edges:
            a, b = ed.verts[0].index, ed.verts[1].index
            if keep[a] != keep[b]:
                k2[a] = k2[b] = True
        keep = k2
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not any(keep[v.index] for v in f.verts)], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    parts.append(ob)
    for s in "lr":
        o, _ = make(h, h.groups["helper-%s-eye" % s], "olho_" + s, "olho", W=False)
        rigid(o, "head")
        parts.append(o)
    # máscara de lábios vinda dos alvos do MakeHuman
    lips = np.zeros(len(h.v))
    for t in ("mouth/mouth-upperlip-volume-incr", "mouth/mouth-lowerlip-volume-incr"):
        i, d = MHU.target(t)
        m = np.linalg.norm(d, axis=1)
        lips[i] = np.maximum(lips[i], m / m.max())
    kdl = KDTree(len(h.body))
    for i in h.body:
        kdl.insert(h.v[i], i)
    kdl.balance()
    # cor por canto: R = peça, G = lábio
    for o in parts:
        me = o.data
        at = me.color_attributes.new("paint", "FLOAT_COLOR", "POINT")
        pid = PART[o["part"]] / 16.0
        for i, vt_ in enumerate(me.vertices):
            lip = 0.0
            if o["part"] == "pele":
                _, j, dist = kdl.find(vt_.co)
                lip = lips[j]
            at.data[i].color = (pid, lip, 0, 1)
        for p in me.polygons:
            p.use_smooth = True
    # orçamento de triângulos (cabeça e mãos ficam quase inteiras)
    tris = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
    fixed = sum(tris(o) for o in parts if o["part"] in ("cabelo", "olho", "sola", "cilio", "couro", "crosta", "faixa"))
    flex = [o for o in parts if o["part"] not in ("cabelo", "olho", "sola", "cilio", "couro", "crosta", "faixa")]
    ratio = max(0.08, (cfg["tris"] - fixed) / sum(tris(o) for o in flex))
    print("tris antes", fixed + sum(tris(o) for o in flex), "ratio", round(ratio, 3))
    for o in flex:
        r = min(1.0, ratio * (2.6 if o["part"] == "pele" else 0.62))
        if tris(o) > 300 and r < 1:
            apply(o, "DECIMATE", ratio=r, use_collapse_triangulate=True)
    for o in bpy.context.scene.objects:
        o.select_set(o in parts)
    bpy.context.view_layer.objects.active = parts[-1]
    with bpy.context.temp_override(active_object=parts[-1], object=parts[-1], selected_objects=parts, selected_editable_objects=parts):
        bpy.ops.object.join()
    ob = parts[-1]
    ob.name = "Caio"
    print("tris", tris(ob))
    return h, ob


# ------------------------------------------------------------------ texturas
def bake_maps(ob, res):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 1
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.light_settings.distance = 0.12
    me = ob.data
    me.materials.clear()
    m = bpy.data.materials.new("bake")
    me.materials.append(m)
    for p in me.polygons:
        p.material_index = 0
    for u in list(me.uv_layers):
        me.uv_layers.remove(u)
    me.uv_layers.new(name="UVMap")
    for o in bpy.context.view_layer.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0, area_weight=0.2, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    # rosto e mãos ganham mais textura
    uv = me.uv_layers["UVMap"].data
    at = me.color_attributes["paint"].data
    hg = ob.vertex_groups["head"].index
    for p in me.polygons:
        pid = round(at[p.vertices[0]].color[0] * 16)
        isface = pid in (1, 2, 13) and any(g.group == hg and g.weight > 0.5 for g in me.vertices[p.vertices[0]].groups)
        k = 2.3 if isface else 1.35 if pid == 1 else 1.0
        for l in p.loop_indices:
            uv[l].uv = (uv[l].uv[0] * k, uv[l].uv[1] * k)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=3.0 / res, rotate=True, scale=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs[0])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "paint"
    tn = nt.nodes.new("ShaderNodeTexImage")
    nt.nodes.active = tn
    R = {}

    def go(name, sock, typ="EMIT", samples=1):
        img = bpy.data.images.new(name, res, res, float_buffer=True, alpha=True)
        img.colorspace_settings.name = "Non-Color"
        tn.image = img
        for l in list(em.inputs[0].links):
            nt.links.remove(l)
        if sock:
            nt.links.new(sock, em.inputs[0])
        sc.cycles.samples = samples
        bpy.ops.object.bake(type=typ, margin=0, use_clear=True)
        R[name] = np.array(img.pixels[:], np.float32).reshape(res, res, 4)
    go("pos", geo.outputs["Position"])
    go("nor", geo.outputs["Normal"])
    go("paint", col.outputs["Color"])
    d = nt.nodes.new("ShaderNodeBsdfDiffuse")
    nt.links.new(d.outputs[0], out.inputs[0])
    go("ao", None, "AO", 48)
    return R


def paint(h, cfg, R, res):
    ok = R["pos"][..., 3] > 0.5
    P = R["pos"][ok][:, :3].astype(np.float64)
    N = R["nor"][ok][:, :3]
    pid = np.round(R["paint"][ok][:, 0] * 16).astype(int)
    lip = R["paint"][ok][:, 1]
    ao = np.clip(R["ao"][ok][:, 0], 0, 1)
    sd = cfg["seed"]
    n = len(P)
    A = np.ones((n, 3)) * 0.5
    H = np.zeros(n)          # altura (metros) para o mapa de normais
    inf = cfg.get("infected", 0)
    e = h.j["eye_L"]
    big, mid, fine = fb(P, 7, 4, sd), fb(P, 28, 4, sd + 5), fb(P, 160, 3, sd + 9)

    def setc(m, c):
        A[m] = c[m] if np.ndim(c) == 2 else c

    def mixc(m, c, t):
        A[m] = A[m] * (1 - t[m, None]) + np.asarray(c)[None] * t[m, None]

    # ---- pele
    m = pid == 1
    sk = np.array(cfg["skin"])
    base = sk[None] * (0.86 + 0.28 * mid)[:, None]
    base *= 1 + (big - 0.5)[:, None] * np.array([0.12, 0.2, 0.25])
    setc(m, base)
    ax = np.abs(P[:, 0])
    dz = P[:, 2] - e[2]
    dy = P[:, 1] - e[1]
    face = m & (dz > -0.16) & (dy < 0.09)
    g3 = lambda cx, cz, sx, sz: np.exp(-(((ax - cx) / sx) ** 2 + ((dz - cz) / sz) ** 2))
    if not inf:
        mixc(face, sk * [1.18, 0.72, 0.66], 0.4 * g3(0.045, -0.035, 0.022, 0.02) + 0.45 * g3(0, -0.045, 0.016, 0.014))      # bochecha e nariz corados
    mixc(face, sk * ([0.6, 0.5, 0.5] if not inf else [0.42, 0.3, 0.36]), (0.42 if not inf else 0.85) * g3(e[0], -0.001, 0.021, 0.014) * (dy < 0.03))   # olheira
    mixc(m, sk * ([0.88, 0.58, 0.55] if not inf else [0.5, 0.42, 0.45]), ss(0.18, 0.55, lip) * 0.85)
    H += m * ((fine - 0.5) * 0.0006 + (mid - 0.5) * 0.0008)
    # sobrancelha
    u = (ax - e[0] + 0.0165) / 0.041
    arch = 0.0185 + 0.0065 * np.sin(np.clip(u, 0, 1) * 2.5) - 0.004 * u
    th = 0.0052 * np.clip(1.15 - u * 0.8, 0.25, 1)
    hs = fb(P, 240, 2, sd + 1, (1.0, 0.3, 0.35))
    eb = ss(1.15, 0.55, np.abs(dz - arch) / th + (hs - 0.5) * 0.9) * (u > -0.03) * (u < 1.05) * (dy < 0.03)
    mixc(face, np.array(cfg["hair"]) * 1.1, eb * (0.92 if not inf else 0.5))
    # barba por fazer
    jaw = ss(-0.03, -0.055, dz) * ss(-0.15, -0.125, dz) * ss(0.075, 0.045, dy) * (1 - ss(0.2, 0.5, lip))
    chk = np.exp(-(((ax - 0.045) / 0.02) ** 2 + ((dz + 0.045) / 0.018) ** 2))
    st = np.clip(jaw - chk, 0, 1) * cfg["stubble"] * (0.55 + 0.9 * fb(P, 1100, 1, sd))
    mixc(face, np.array(cfg["hair"]) * 1.4, np.clip(st, 0, 0.75))
    # couro cabeludo escurecido
    line = np.interp(dy, [-0.02, 0.03, 0.055, 0.085, 0.12, 0.17], [0.06, 0.053, 0.02, 0.028, -0.035, -0.05])
    mixc(m, np.array(cfg["hair"]), ss(-0.004, 0.012, dz - line + (hs - .5) * .01) * (0.9 if cfg["curls"] >= 70 else 0.35) * (P[:, 2] > h.j["neck"][2]))
    # dobras dos dedos / unhas ficam por conta do AO
    if inf:   # veias, manchas, feridas
        vein = 1 - np.clip(np.abs(fb(P, 17, 3, sd + 60) - 0.5) / 0.022, 0, 1)
        mixc(m, [0.09, 0.1, 0.12], vein * 0.55 * inf)
        wound = ss(0.62, 0.68, fb(P, 15, 4, sd + 71))
        mixc(m, [0.16, 0.03, 0.022], wound * 0.9)
        H -= m * wound * 0.003
        mixc(m, [0.12, 0.035, 0.025], 0.8 * np.exp(-((dz + 0.085) / 0.028) ** 2 - (ax / 0.03) ** 2) * (dy < 0.03) * ss(.35, .6, mid))
    # ---- olho
    m = pid == 2
    c = np.where(P[:, :1] > 0, e[0], -e[0])[:, 0]
    r = np.hypot(P[:, 0] - c, P[:, 2] - e[2])
    front = dy < 0.004
    setc(m, np.array([0.62, 0.56, 0.5]) if not inf else np.array([0.45, 0.42, 0.33]))
    rr = 0.0062
    ir = np.array(cfg["eye"])
    iris = ir[None] * (0.6 + 0.9 * ss(0.3, 1.0, r / rr) * (0.6 + 0.8 * fb(P, 900, 1, 3)))[:, None]
    sel = m & front & (r < rr)
    A[sel] = iris[sel]
    A[m & front & (np.abs(r - rr) < 0.0006)] = 0.03
    if inf < 0.9:
        A[m & front & (r < 0.0026)] = 0.004
    hl = np.hypot(P[:, 0] - c + 0.0022, P[:, 2] - e[2] - 0.0026)
    A[m & front & (hl < 0.0011)] = 0.95
    setc(pid == 13, np.array([0.02, 0.015, 0.012]))
    # ---- tecidos
    weave = 0.5 + 0.25 * np.sin(P[:, 0] * 2600) * np.sin(P[:, 2] * 2600)
    for i, key, wear in ((3, "shirt", 0.5), (4, "coat", 0.6), (5, "pants", 0.9)):
        if cfg.get(key) is None:
            continue
        m = pid == i
        cc = np.array(cfg[key])
        setc(m, cc[None] * (0.72 + 0.4 * mid + 0.3 * big)[:, None] * (0.9 + 0.2 * weave)[:, None])
        conv = ss(0.55, 0.95, mid) * wear                                 # desbotado nas saliências
        mixc(m, cc * 1.55 + 0.03, conv * 0.4)
        cr = np.abs(fb(np.stack([P[:, 0], P[:, 1], P[:, 2] * 1.2 + ax * 0.7], 1), 13, 3, sd + i) - 0.5)           # vincos finos
        H += m * (np.clip(cr / 0.14, 0, 1) * 0.0022 + (weave - 0.5) * 0.0005 + (fine - 0.5) * 0.0008)
        A[m] *= (0.86 + 0.14 * np.clip(cr / 0.06, 0, 1))[m, None]
    # costuras da calça, zíper e barra do moletom
    m = pid == 5
    s = np.abs(ax - np.interp(P[:, 2], [h.j["foot_L"][2], h.j["hips"][2]], [h.j["foot_L"][0], h.j["thigh_L"][0] + 0.02]))
    seam = (s < 0.0016) & (np.abs(N[:, 1]) > 0.4)
    A[m & seam] *= 0.55
    belt = m & (np.abs(P[:, 2] - h.j["hips"][2] - 0.066) < 0.018)
    A[belt] = np.array([0.07, 0.045, 0.03])
    # ---- cabelo
    m = pid == 7
    curl = np.abs(np.sin(fb(P, 75, 2, 7) * 30))
    setc(m, np.array(cfg["hair"])[None] * (0.45 + 1.25 * curl * (0.5 + big))[:, None])
    H += m * curl * 0.0035
    # ---- faixa, mochila, couro, bota, sola, crosta
    setc(pid == 8, np.array([0.03, 0.03, 0.033] if not cfg.get("mask") else [0.26, 0.09, 0.06])[None] * (0.7 + 0.7 * mid)[:, None])
    H += (pid == 8) * np.abs(fb(P, 30, 2, 8, (1, 1, 3)) - 0.5) * 0.008
    m = pid == 9
    setc(m, np.array([0.36, 0.215, 0.085])[None] * (0.6 + 0.8 * mid)[:, None] * (0.88 + 0.24 * weave)[:, None])
    mixc(m, [0.5, 0.36, 0.2], ss(0.6, 0.9, big) * 0.35)
    H += m * (np.abs(fb(P, 22, 3, 4) - 0.5) * 0.008 + weave * 0.0006)
    setc(pid == 10, np.array([0.1, 0.06, 0.035])[None] * (0.6 + 0.9 * mid)[:, None])
    if cfg.get("boot"):
        m = pid == 6
        setc(m, np.array(cfg["boot"])[None] * (0.55 + 0.9 * mid)[:, None])
        mixc(m, np.array(cfg["boot"]) * 1.9 + 0.03, ss(0.62, 0.85, fb(P, 40, 3, 2)) * 0.6)
        lace = m & (N[:, 1] < -0.1) & (N[:, 2] > 0.15) & (np.abs(ax - h.j["foot_L"][0]) < 0.02) & (np.sin(P[:, 1] * 420 + P[:, 2] * 300) > 0.35)
        A[lace] = [0.3, 0.25, 0.17]
        H += m * (np.abs(fb(P, 45, 2, 6) - 0.5) * 0.004) + lace * 0.003
    setc(pid == 11, np.array([0.035, 0.03, 0.026]))
    m = pid == 12
    cr = np.abs(fb(P, 32, 3, 9) - 0.5)
    setc(m, np.array([0.33, 0.29, 0.22])[None] * (0.5 + 0.9 * mid)[:, None])
    mixc(m, [0.06, 0.04, 0.03], 1 - np.clip(cr / 0.05, 0, 1))
    H += m * (np.clip(cr / 0.06, 0, 1) * 0.007 + mid * 0.006)
    # ---- sujeira: poeira nas pernas, manchas, sangue seco nos infectados
    d = cfg["dirt"]
    ex = ~np.isin(pid, (2, 13, 7))
    low = ss(0.55, 0.0, P[:, 2]) * (0.35 + 0.9 * mid)
    mixc(ex, [0.23, 0.17, 0.105], np.clip(low * d, 0, 0.8))
    mixc(ex & (pid != 1), [0.1, 0.075, 0.05], ss(0.52, 0.75, fb(P, 8, 4, sd + 33)) * d * 0.7)
    mixc(ex & (pid == 1), sk * 0.45, ss(0.58, 0.8, fb(P, 16, 4, sd + 35)) * d * 0.55)
    if inf:
        mixc(ex & (pid != 1), [0.085, 0.018, 0.012], ss(0.6, 0.72, fb(P, 11, 5, sd + 44)) * 0.8)
    # AO embutido (sombra de contato entre as peças)
    k = 0.38 + 0.62 * ao ** 1.1
    k = np.where(pid == 2, 0.55 + 0.45 * ao, k)
    A *= k[:, None]
    A = np.clip(A, 0, 1)
    srgb = np.where(A <= 0.0031308, A * 12.92, 1.055 * np.power(A, 1 / 2.4) - 0.055)
    alb = np.zeros((res, res, 3))
    alb[ok] = srgb
    # normais: gradiente da altura por texel, na escala real de cada ilha
    HH = np.zeros((res, res))
    HH[ok] = H
    PP = np.zeros((res, res, 3))
    PP[ok] = P
    nm = np.zeros((res, res, 3))
    nm[..., 2] = 1
    for axis, comp in ((1, 0), (0, 1)):
        a, b = np.roll(HH, -1, axis), np.roll(HH, 1, axis)
        pa, pb = np.roll(PP, -1, axis), np.roll(PP, 1, axis)
        good = ok & np.roll(ok, -1, axis) & np.roll(ok, 1, axis)
        L = np.linalg.norm(pa - pb, axis=2)
        good &= (L > 1e-6) & (L < 0.02)
        nm[..., comp][good] = -np.clip((a - b)[good] / L[good], -1.2, 1.2)
    nm /= np.linalg.norm(nm, axis=2, keepdims=True)
    nm = nm * 0.5 + 0.5
    # borda: espalha a cor para fora das ilhas
    fill = ok.copy()
    for _ in range(8):
        for ax_, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
            f2 = np.roll(fill, s_, ax_) & ~fill
            alb[f2] = np.roll(alb, s_, ax_)[f2]
            nm[f2] = np.roll(nm, s_, ax_)[f2]
            fill |= f2
    alb[~fill] = alb[ok].mean(0)
    return (alb * 255 + .5).astype(np.uint8), (nm * 255 + .5).astype(np.uint8)


# ------------------------------------------------------------------ esqueleto e exportação
def rig_and_export(h, ob, cfg, alb, nm, name):
    tmp = os.path.join("/tmp", "mdw_tex")
    os.makedirs(tmp, exist_ok=True)
    fa, fn = os.path.join(tmp, name + "_cor.jpg"), os.path.join(tmp, name + "_normal.jpg")
    Image.fromarray(alb[::-1]).save(fa, quality=93, subsampling=0)
    Image.fromarray(nm[::-1]).save(fn, quality=93, subsampling=0)
    m = bpy.data.materials.new("humano")
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    bs.inputs["Roughness"].default_value = 0.8
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(fa)
    nt.links.new(t.outputs[0], bs.inputs["Base Color"])
    t2 = nt.nodes.new("ShaderNodeTexImage")
    t2.image = bpy.data.images.load(fn)
    t2.image.colorspace_settings.name = "Non-Color"
    mp = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t2.outputs[0], mp.inputs[1])
    nt.links.new(mp.outputs[0], bs.inputs["Normal"])
    ob.data.materials.clear()
    ob.data.materials.append(m)
    ob.data.color_attributes.remove(ob.data.color_attributes["paint"])
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=BASE)
    new = [o for o in bpy.data.objects if o not in before]
    arm = [o for o in new if o.type == "ARMATURE"][0]
    for o in new:
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    inv = arm.matrix_world.inverted()
    eb = arm.data.edit_bones
    for b in eb:
        b.use_connect = False
    for b in eb:
        if b.name in h.j:
            d = b.tail - b.head
            r = b.roll
            b.head = inv @ Vector(h.j[b.name])
            b.tail = b.head + d
            b.roll = r
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = arm
    ob.matrix_parent_inverse = arm.matrix_world.inverted()
    for g in list(ob.vertex_groups):
        if g.name not in arm.data.bones:
            print("grupo sem osso", g.name)
    md = ob.modifiers.new("Armature", "ARMATURE")
    md.object = arm
    sel = [ob, arm] + ([arm.parent] if arm.parent else [])
    for o in bpy.context.view_layer.objects:
        o.select_set(o in sel)
    path = os.path.join(ROOT, "assets", "models", cfg["out"])
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_yup=True, export_image_format="AUTO", export_tangents=False)
    print("GLB", path, os.path.getsize(path) // 1024, "KB")
    return arm


def preview(names):
    """folha de conferência no Cycles"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for i, n in enumerate(names):
        b = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", C[n]["out"]))
        for o in set(bpy.data.objects) - b:
            if o.name.startswith("Icosphere"):
                o.hide_render = True
            if o.type == "ARMATURE":
                o.animation_data_clear()
                for pb in o.pose.bones:
                    pb.matrix_basis.identity()
            if o.parent is None and o.type != "MESH":
                o.location.x = i * 0.95
                o.rotation_mode = "XYZ"
                o.rotation_euler = (o.rotation_euler[0], 0, math.radians(20))
    sc.view_settings.view_transform = "Standard"
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.65, 0.8, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    l = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    l.data.energy = 4
    l.data.color = (1, .85, .7)
    l.rotation_euler = (0.9, 0.2, -0.6)
    sc.collection.objects.link(l)
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    c.data.type = "ORTHO"
    sc.collection.objects.link(c)
    sc.camera = c
    c.rotation_euler = (math.pi / 2, 0, 0)
    cx = (len(names) - 1) * 0.95 / 2
    c.location = (cx, -6, 0.92)
    c.data.ortho_scale = max(2.0, 0.95 * len(names))
    sc.render.resolution_x = int(1000 * c.data.ortho_scale / 2.0) if len(names) > 1 else 800
    sc.render.resolution_y = 1000
    sc.render.filepath = "/tmp/s/hum_corpo.png"
    bpy.ops.render.render(write_still=True)
    c.location = (cx, -6, 1.62)
    sc.render.resolution_x, sc.render.resolution_y = 420 * max(2, len(names)), 700
    c.data.ortho_scale = 0.95 * len(names) if len(names) > 1 else 0.6
    sc.render.filepath = "/tmp/s/hum_rosto.png"
    if len(names) == 1:
        sc.render.resolution_x = 900
        sc.render.resolution_y = 900
    bpy.ops.render.render(write_still=True)


def main():
    names = [a for a in sys.argv[1:] if a in C] or list(C)
    if "--so-ver" not in sys.argv:
        for n in names:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            cfg = C[n]
            h, ob = build_mesh(cfg)
            R = bake_maps(ob, cfg["tex"])
            alb, nm = paint(h, cfg, R, cfg["tex"])
            rig_and_export(h, ob, cfg, alb, nm, n)
    if "--ver" in sys.argv or "--so-ver" in sys.argv:
        preview(names)


if __name__ == "__main__":
    main()
