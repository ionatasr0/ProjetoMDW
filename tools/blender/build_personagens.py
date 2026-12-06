"""MDW — autoria dos personagens da cena de teste (originais).

  assets/models/personagens/caio.glb   protagonista: malha com esqueleto, animações
                                        Idle, Walk, Run (skinning rígido por parte)
  assets/models/personagens/orion.glb  Orion: caixa retrô voadora com tela de rosto
                                        (sem rodas, sem braços, sem pernas). A malha
                                        "Tela" recebe shaders/orion_face.gdshader no Godot.

Executar: python tools/blender/build_personagens.py
Estilo: proporções levemente estilizadas (cabeça/mãos um pouco maiores), cores quentes.
"""
from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402  (bpy antes de bmesh)
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import mdw_bl as B  # noqa: E402

OUT = os.path.join(B.ROOT, "assets", "models", "personagens")


def pmat(name, color, rough=0.8, emission=None):
    return B.mat(name, None, color=color, rough=rough, emission=emission)


# ------------------------------------------------------------------ primitivas
def ellipsoid(bm, center, radii, seg=12, rings=8):
    res = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    for v in res["verts"]:
        v.co = Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2])) + Vector(center)
    return res["verts"]


def capsule(bm, p0, p1, r0, r1, seg=10):
    """Tronco de cone com tampas arredondadas (meia-esfera achatada)."""
    p0, p1 = Vector(p0), Vector(p1)
    ax = p1 - p0
    q = ax.normalized().to_track_quat("Z", "Y")
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=ax.length)
    for v in res["verts"]:
        v.co = p0 + q @ (v.co + Vector((0, 0, ax.length / 2)))
    vs = list(res["verts"])
    vs += ellipsoid(bm, p0, (r0, r0, r0), seg, 6)
    vs += ellipsoid(bm, p1, (r1, r1, r1), seg, 6)
    return vs


def rbox(bm, center, size, bevel=0.03):
    res = bmesh.ops.create_cube(bm, size=1.0)
    for v in res["verts"]:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + Vector(center)
    edges = list({e for v in res["verts"] for e in v.link_edges})
    if bevel > 0:
        r = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=2, affect="EDGES", profile=0.5)
        return list(set(res["verts"]) | set(r.get("verts", [])))
    return res["verts"]


# ------------------------------------------------------------------ Caio
# ossos: nome -> (cabeça, cauda, pai)  (Blender: -Y é a frente do personagem)
BONES = {
    "hips": ((0, 0, 0.95), (0, 0, 1.08), None),
    "spine": ((0, 0, 1.08), (0, 0, 1.32), "hips"),
    "chest": ((0, 0, 1.32), (0, 0, 1.5), "spine"),
    "neck": ((0, 0, 1.5), (0, 0, 1.6), "chest"),
    "head": ((0, 0, 1.6), (0, 0, 1.85), "neck"),
    "upper_arm.L": ((0.21, 0, 1.46), (0.25, 0, 1.17), "chest"),
    "forearm.L": ((0.25, 0, 1.17), (0.27, -0.02, 0.92), "upper_arm.L"),
    "upper_arm.R": ((-0.21, 0, 1.46), (-0.25, 0, 1.17), "chest"),
    "forearm.R": ((-0.25, 0, 1.17), (-0.27, -0.02, 0.92), "upper_arm.R"),
    "thigh.L": ((0.1, 0, 0.94), (0.11, 0, 0.52), "hips"),
    "shin.L": ((0.11, 0, 0.52), (0.11, 0.02, 0.1), "thigh.L"),
    "foot.L": ((0.11, 0.02, 0.1), (0.11, -0.16, 0.03), "shin.L"),
    "thigh.R": ((-0.1, 0, 0.94), (-0.11, 0, 0.52), "hips"),
    "shin.R": ((-0.11, 0, 0.52), (-0.11, 0.02, 0.1), "thigh.R"),
    "foot.R": ((-0.11, 0.02, 0.1), (-0.11, -0.16, 0.03), "shin.R"),
}


def build_caio():
    skin = pmat("pele", (0.78, 0.55, 0.4), 0.7)
    hair = pmat("cabelo", (0.12, 0.08, 0.05), 0.9)
    band = pmat("bandana", (0.42, 0.12, 0.08), 0.9)
    shirt = pmat("camisa", (0.3, 0.42, 0.2), 0.95)
    vest = pmat("colete", (0.46, 0.33, 0.16), 0.9)
    pants = pmat("calca", (0.14, 0.19, 0.28), 0.95)
    boots = pmat("botas", (0.2, 0.14, 0.09), 0.8)
    bag = pmat("mochila", (0.55, 0.4, 0.18), 0.9)
    strap = pmat("alca", (0.18, 0.15, 0.11), 0.9)
    eye = pmat("olhos", (0.05, 0.04, 0.03), 0.4)
    mats = [skin, hair, band, shirt, vest, pants, boots, bag, strap, eye]

    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    bone_names = list(BONES.keys())

    fdone = bm.faces.layers.int.new("mdw_done")  # não usar .tag: operadores (bevel) o limpam
    vdone = bm.verts.layers.int.new("mdw_done")

    def add(_verts, bone, m):
        """Marca tudo o que foi criado desde a última chamada: material + peso 1.0 no osso."""
        mi = mats.index(m)
        bi = bone_names.index(bone)
        for f in bm.faces:
            if not f[fdone]:
                f.material_index = mi
                f.smooth = True
                f[fdone] = 1
        for v in bm.verts:
            if not v[vdone]:
                v[dl].clear()
                v[dl][bi] = 1.0
                v[vdone] = 1

    # pernas
    for s in (1, -1):
        sd = "L" if s > 0 else "R"
        add(capsule(bm, (0.1 * s, 0, 0.9), (0.11 * s, 0, 0.55), 0.095, 0.075), "thigh." + sd, pants)
        add(capsule(bm, (0.11 * s, 0, 0.52), (0.11 * s, 0.01, 0.2), 0.072, 0.058), "shin." + sd, pants)
        add(rbox(bm, (0.11 * s, -0.035, 0.08), (0.12, 0.27, 0.13), 0.03), "foot." + sd, boots)
        add(capsule(bm, (0.11 * s, 0.01, 0.24), (0.11 * s, 0.01, 0.12), 0.07, 0.068), "shin." + sd, boots)
    # quadril, tronco
    add(ellipsoid(bm, (0, 0, 0.98), (0.19, 0.13, 0.12)), "hips", pants)
    add(capsule(bm, (0, 0, 1.06), (0, 0, 1.3), 0.17, 0.19), "spine", shirt)
    add(ellipsoid(bm, (0, 0, 1.4), (0.23, 0.15, 0.14)), "chest", shirt)
    add(rbox(bm, (0, -0.01, 1.28), (0.36, 0.3, 0.34), 0.06), "spine", vest)
    # mochila
    add(rbox(bm, (0, 0.21, 1.27), (0.32, 0.16, 0.42), 0.05), "chest", bag)
    add(rbox(bm, (0, 0.29, 1.18), (0.26, 0.06, 0.18), 0.03), "chest", bag)
    add(rbox(bm, (0, 0.2, 1.52), (0.34, 0.14, 0.08), 0.03), "chest", strap)  # saco de dormir/rolo
    for s in (1, -1):
        add(rbox(bm, (0.11 * s, -0.14, 1.3), (0.045, 0.03, 0.36), 0.0), "chest", strap)
    # braços
    for s in (1, -1):
        sd = "L" if s > 0 else "R"
        add(capsule(bm, (0.23 * s, 0, 1.44), (0.25 * s, 0, 1.2), 0.065, 0.055), "upper_arm." + sd, shirt)
        add(capsule(bm, (0.25 * s, 0, 1.15), (0.27 * s, -0.02, 0.97), 0.05, 0.042), "forearm." + sd, skin)
        add(ellipsoid(bm, (0.275 * s, -0.025, 0.9), (0.045, 0.04, 0.065)), "forearm." + sd, skin)
    # pescoço e cabeça
    add(capsule(bm, (0, 0, 1.5), (0, 0, 1.6), 0.055, 0.055), "neck", skin)
    add(ellipsoid(bm, (0, -0.01, 1.71), (0.118, 0.13, 0.142), 14, 10), "head", skin)
    add(ellipsoid(bm, (0, 0.02, 1.77), (0.128, 0.13, 0.11), 14, 8), "head", hair)
    add(ellipsoid(bm, (0, 0.0, 1.76), (0.126, 0.137, 0.035), 14, 4), "head", band)
    add(rbox(bm, (0.04, 0.15, 1.76), (0.04, 0.08, 0.025), 0.0), "head", band)     # pontas da bandana
    for s in (1, -1):
        add(ellipsoid(bm, (0.043 * s, -0.122, 1.71), (0.016, 0.01, 0.02), 8, 4), "head", eye)
        add(ellipsoid(bm, (0.118 * s, -0.005, 1.7), (0.02, 0.03, 0.035), 8, 4), "head", skin)  # orelhas
    add(ellipsoid(bm, (0, -0.135, 1.68), (0.02, 0.03, 0.03), 8, 4), "head", skin)               # nariz

    me = bpy.data.meshes.new("Caio")
    bm.normal_update()
    uv = bm.loops.layers.uv.new("UVMap")
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new("Caio", me)
    bpy.context.scene.collection.objects.link(ob)

    # armadura
    arm = bpy.data.armatures.new("CaioRig")
    rig = bpy.data.objects.new("CaioRig", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (h, t, parent) in BONES.items():
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = Vector(h), Vector(t)
        eb.roll = 0
        if parent:
            eb.parent = arm.edit_bones[parent]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for name in BONES:
        ob.vertex_groups.new(name=name)  # mesma ordem do layer de deformação
    ob.parent = rig
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    return rig, ob


def _key(rig, frame, pose: dict):
    for bn, rot in pose.items():
        pb = rig.pose.bones[bn]
        pb.rotation_mode = "XYZ"
        if bn == "hips" and len(rot) == 4:
            pb.location = (0, rot[3], 0)  # sobe/desce (no espaço do osso, Y = eixo do osso = vertical)
            pb.keyframe_insert("location", frame=frame)
            rot = rot[:3]
        pb.rotation_euler = [math.radians(a) for a in rot]
        pb.keyframe_insert("rotation_euler", frame=frame)


def make_action(rig, name, frames: list[tuple[int, dict]]):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for f, pose in frames:
        _key(rig, f, pose)
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    tr.strips.new(name, 1, act)
    rig.animation_data.action = None
    return act


def cycle(stride_leg, arm_sw, knee, lift, lean, n=24):
    """Ciclo de caminhada/corrida em 4 poses-chave + retorno. Eixo X do osso = flexão."""
    def pose(ph):
        s = math.sin(ph)
        c = math.cos(ph)
        return {
            "hips": (0, 0, s * 4, abs(c) * lift),
            "spine": (lean, 0, -s * 5),
            "chest": (lean * 0.5, 0, -s * 6),
            "head": (-lean * 0.8, 0, s * 4),
            "thigh.L": (s * stride_leg, 0, 0),
            "thigh.R": (-s * stride_leg, 0, 0),
            "shin.L": (-max(0, -c) * knee - 5, 0, 0),
            "shin.R": (-max(0, c) * knee - 5, 0, 0),
            "foot.L": (max(0, s) * 15, 0, 0),
            "foot.R": (max(0, -s) * 15, 0, 0),
            "upper_arm.L": (-s * arm_sw, 0, 6),
            "upper_arm.R": (s * arm_sw, 0, -6),
            "forearm.L": (-25 - max(0, s) * 20, 0, 0),
            "forearm.R": (-25 - max(0, -s) * 20, 0, 0),
        }
    keys = []
    for i in range(5):
        keys.append((1 + i * n // 4, pose(i * math.pi / 2)))
    return keys


def build_caio_anims(rig):
    idle = []
    for f, b in ((1, 0.0), (31, 1.0), (61, 0.0)):
        idle.append((f, {"hips": (0, 0, 0, -0.008 * b), "spine": (2 + b * 1.5, 0, 0), "chest": (-1 - b * 2, 0, 0),
                         "head": (-1 + b, 0, b * 2), "upper_arm.L": (0, 0, 8 + b), "upper_arm.R": (0, 0, -8 - b),
                         "forearm.L": (-12, 0, 0), "forearm.R": (-12, 0, 0), "thigh.L": (0, 0, 0), "thigh.R": (0, 0, 0),
                         "shin.L": (0, 0, 0), "shin.R": (0, 0, 0), "foot.L": (0, 0, 0), "foot.R": (0, 0, 0)}))
    make_action(rig, "Idle", idle)
    make_action(rig, "Walk", cycle(28, 22, 45, 0.025, 4, n=28))
    make_action(rig, "Run", cycle(45, 40, 80, 0.05, 12, n=18))


# ------------------------------------------------------------------ Orion
def build_orion():
    casing = pmat("carcaca", (0.88, 0.8, 0.62), 0.6)
    trim = pmat("friso", (0.45, 0.4, 0.33), 0.7)
    dark = pmat("moldura_tela", (0.08, 0.075, 0.07), 0.5)
    glow = pmat("propulsor", (1.0, 0.55, 0.15), 0.4, emission=(1.0, 0.5, 0.12, 4.0))
    screen = pmat("tela_rosto", (0.04, 0.035, 0.03), 0.3)
    led = pmat("led", (1.0, 0.45, 0.1), 0.3, emission=(1.0, 0.4, 0.1, 3.0))
    obs = []

    def part(name, fn, m, smooth=False):
        bm = bmesh.new()
        fn(bm)
        for f in bm.faces:
            f.smooth = smooth
        me = bpy.data.meshes.new(name)
        bm.normal_update()
        bm.loops.layers.uv.new("UVMap")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(m)
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        obs.append(o)
        return o

    # corpo: caixa retrô (monitor antigo) com cantos arredondados — 0.62 x 0.5 x 0.52
    part("Carcaca", lambda bm: rbox(bm, (0, 0.02, 0), (0.62, 0.52, 0.5), 0.07), casing)
    part("Traseira", lambda bm: rbox(bm, (0, 0.3, -0.01), (0.46, 0.14, 0.38), 0.05), casing)
    part("Moldura", lambda bm: rbox(bm, (0, -0.235, 0.0), (0.54, 0.04, 0.42), 0.02), dark)
    # tela: plano com UV 0..1 (o shader desenha o rosto)
    def tela(bm):
        w, h, y = 0.24, 0.18, -0.258
        vs = [bm.verts.new(Vector(p)) for p in ((-w, y, -h), (w, y, -h), (w, y, h), (-w, y, h))]
        f = bm.faces.new(vs)
        uv = bm.loops.layers.uv.new("UVMap")
        for lp, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            lp[uv].uv = c
    bmt = bmesh.new()
    tela(bmt)
    me = bpy.data.meshes.new("Tela")
    bmt.normal_update()
    bmt.to_mesh(me)
    bmt.free()
    me.materials.append(screen)
    ot = bpy.data.objects.new("Tela", me)
    bpy.context.scene.collection.objects.link(ot)
    obs.append(ot)
    # frisos, alto-falante lateral, antena curta, LED
    part("Friso", lambda bm: rbox(bm, (0, 0.02, -0.235), (0.64, 0.54, 0.05), 0.015), trim)
    for s in (1, -1):
        part("Aleta" + ("L" if s > 0 else "R"), lambda bm, s=s: rbox(bm, (0.315 * s, 0.03, 0.02), (0.03, 0.3, 0.22), 0.01), trim)
    part("Antena", lambda bm: capsule(bm, (0.16, 0.12, 0.25), (0.2, 0.16, 0.42), 0.012, 0.008, 6), trim)
    part("LED", lambda bm: ellipsoid(bm, (0.2, 0.16, 0.43), (0.025, 0.025, 0.025), 8, 6), led, smooth=True)
    # base de voo: anel propulsor brilhante (sem rodas/pernas)
    part("Base", lambda bm: rbox(bm, (0, 0.03, -0.29), (0.36, 0.3, 0.08), 0.03), trim)
    def ring(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.12, radius2=0.09, depth=0.04,
                              matrix=Matrix.Translation((0, 0.03, -0.345)))
    part("Propulsor", ring, glow)
    root = bpy.data.objects.new("Orion", None)
    bpy.context.scene.collection.objects.link(root)
    for o in obs:
        o.parent = root
    return root, obs


def main():
    B.reset_scene()
    B._MATS.clear()
    rig, body = build_caio()
    build_caio_anims(rig)
    B.export_glb(os.path.join(OUT, "caio.glb"), [rig, body], animations=True)
    B.reset_scene()
    B._MATS.clear()
    root, obs = build_orion()
    B.export_glb(os.path.join(OUT, "orion.glb"), [root] + obs)
    print("personagens ok")


if __name__ == "__main__":
    main()
