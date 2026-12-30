"""MDW — animações humanas (Universal Animation Library, Quaternius, CC0) no esqueleto do jogo.

Biblioteca fora do repositório: git clone https://github.com/J-Ponzo/gltf-universal-animation-library e aponte MDW_UAL.
Saída: assets/animations/ual.glb (esqueleto + ações). Rodar depois de build_humanos.py.
As versões Inf* (infectados) são originais: mancam, curvam o tronco e levam os braços à frente.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.environ.get("MDW_UAL", "/home/claude/ext/ual/glTF/AnimationLibrary_Godot_Standard.gltf")
MAP = {"hips": "hips", "spine": "spine.001", "chest": "spine.003", "neck": "neck", "head": "head",
       **{a + "_" + s: a + "." + s for s in "LR" for a in ("upper_arm", "forearm", "thigh", "shin", "foot")}}
CHILD = {"upper_arm": "forearm", "forearm": "hand", "thigh": "shin", "shin": "foot"}
ANIMS = {"Idle": "Idle_Loop", "Walk": "Walk_Loop", "Run": "Jog_Fwd_Loop", "Sprint": "Sprint_Loop", "Esquiva": "Roll", "Soco": "Punch_Cross",
         "Golpe": "Sword_Attack", "Dano": "Hit_Chest", "Morte": "Death01", "Consertar": "Fixing_Kneeling", "Pegar": "PickUp_Table",
         "Usar": "Interact", "Empurrar": "Push_Loop", "Lanterna": "Idle_Torch_Loop", "Sentado": "Sitting_Idle_Loop", "Levantar": "Sitting_Exit",
         "Agachado": "Crouch_Idle_Loop", "Mirar": "Pistol_Idle_Loop", "Atirar": "Pistol_Shoot"}
WRIST = (0.05, -0.2, -1.0)
FPS = 24


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=SRC)
    src = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    sacts = {a.name: a for a in bpy.data.actions}
    sc.render.fps = FPS
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", "personagens", "caio.glb"))
    new = [o for o in bpy.data.objects if o not in old]
    tgt = [o for o in new if o.type == "ARMATURE"][0]
    for a in list(bpy.data.actions):
        if a.name not in sacts or sacts[a.name] != a:
            bpy.data.actions.remove(a)
    TW, SW = tgt.matrix_world.copy(), src.matrix_world.copy()
    trest = {b.name: TW @ b.matrix_local for b in tgt.data.bones}
    srest = {b.name: SW @ b.matrix_local for b in src.data.bones}
    par = {b.name: (b.parent.name if b.parent else None) for b in tgt.data.bones}
    order = [b.name for b in tgt.data.bones]
    align = {}
    for b in order:
        q = Quaternion()
        base, side = (b[:-2], b[-1]) if b[-2:] in ("_L", "_R") else (b, "")
        if base in CHILD:
            sd = srest["DEF-%s.%s" % (CHILD[base], side)].translation - srest["DEF-" + MAP[b]].translation
            if base == "forearm":
                td = Vector((WRIST[0] * (1 if side == "L" else -1), WRIST[1], WRIST[2]))
            else:
                td = trest[CHILD[base] + "_" + side].translation - trest[b].translation
            q = td.normalized().rotation_difference(sd.normalized())
        align[b] = q
    hs = trest["hips"].translation.z / srest["DEF-hips"].translation.z

    def sample(act):
        src.animation_data_create()
        src.animation_data.action = act
        if hasattr(src.animation_data, "action_slot") and act.slots:
            src.animation_data.action_slot = act.slots[0]
        f0, f1 = (int(round(x)) for x in act.frame_range)
        out = []
        for f in range(f0, f1 + 1):
            sc.frame_set(f)
            fr = {}
            for b in order:
                m = SW @ src.pose.bones["DEF-" + MAP[b]].matrix
                d = m.to_quaternion() @ srest["DEF-" + MAP[b]].to_quaternion().inverted()
                fr[b] = d @ align[b] @ trest[b].to_quaternion()
            fr["_h"] = (SW @ src.pose.bones["DEF-hips"].matrix).translation - srest["DEF-hips"].translation
            fr["_hand"] = (SW @ src.pose.bones["DEF-hand.R"].matrix).translation
            out.append(fr)
        return out

    made = []

    def write(name, frames, times=None):
        a = bpy.data.actions.new(name)
        tgt.animation_data_create()
        tgt.animation_data.action = a
        for pb in tgt.pose.bones:
            pb.rotation_mode = "QUATERNION"
        prev = {}
        for i, fr in enumerate(frames):
            t = (times[i] if times is not None else i / FPS) * FPS
            G = {}
            for b in order:
                p = par[b]
                rl = (trest[p].inverted() @ trest[b]) if p else trest[b]
                base = (G[p] @ rl) if p else rl
                loc = base.translation.copy()
                if b == "hips":
                    loc = loc + fr["_h"] * hs
                g = Matrix.Translation(loc) @ fr[b].to_matrix().to_4x4()
                G[b] = g
                bas = base.inverted() @ g
                q = bas.to_quaternion()
                if b in prev and prev[b].dot(q) < 0:
                    q.negate()
                prev[b] = q
                pb = tgt.pose.bones[b]
                pb.rotation_quaternion = q
                pb.keyframe_insert("rotation_quaternion", frame=t)
                if b == "hips":
                    pb.location = bas.translation
                    pb.keyframe_insert("location", frame=t)
        a.use_fake_user = True
        made.append(a)
        print("  ", name, len(frames), max(math.degrees(frames[0][b].rotation_difference(f[b]).angle) for f in frames for b in order))

    def hitwarp(fr, t_hit, t_end, tail):
        sp = [(fr[i + 1]["_hand"] - fr[i]["_hand"]).length for i in range(len(fr) - 1)]
        reach = [-(f["_hand"].y) for f in fr]                # impacto = mão mais à frente depois do pico de velocidade
        a = int(np.argmax(sp))
        k = max(2, max(range(a, min(len(fr), a + 9)), key=lambda i: reach[i]))
        fr = fr[:min(len(fr), k + tail)]
        print("   golpe no quadro", k, "de", len(fr))
        n = len(fr) - 1
        return fr, [i / k * t_hit if i <= k else t_hit + (i - k) / max(1, n - k) * (t_end - t_hit) for i in range(n + 1)]

    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

    def rot(ax, deg):
        return Quaternion(ax, math.radians(deg))

    def infect(fr, arms, hunch, limp=0.0):
        """X positivo inclina para a frente (frente = -Y)"""
        n = len(fr)
        out = []
        for i, f in enumerate(fr):
            ph = i / max(1, n - 1) * math.tau
            g = dict(f)
            sway = math.sin(ph) * 5
            for b, k in (("spine", 0.45), ("chest", 1.0), ("neck", 0.9), ("head", 0.35)):
                g[b] = rot(X, hunch * k) @ rot(Y, sway * k + (12 if b in ("head", "neck") else 0) * k) @ f[b]
            for s, sg in (("L", 1), ("R", -1)):
                lift = arms * (1.0 if s == "R" else 0.72) + 6 * math.sin(ph + sg)
                for b, ex in (("upper_arm_", 0), ("forearm_", 22)):
                    down = trest[b + s].to_quaternion()
                    want = rot(Z, -8 * sg) @ rot(X, -(lift + ex)) @ down
                    g[b + s] = f[b + s].slerp(want, 0.8)
            if limp:
                g["shin_R"] = f["shin_R"].slerp(f["thigh_R"], 0.55)
                g["_h"] = f["_h"] + Vector((0.02 * math.sin(ph), 0, -0.03 * limp * (1 + math.sin(ph))))
            out.append(g)
        return out

    S = {k: sample(sacts[v]) for k, v in ANIMS.items()}
    for k, fr in S.items():
        if k in ("Soco", "Golpe"):
            fr, t = hitwarp(fr, 0.36, 0.8, 9 if k == "Soco" else 12)
            write(k, fr, t)
        else:
            write(k, fr)
    write("InfIdle", infect(S["Idle"], 16, 24))
    write("InfWalk", infect(S["Walk"], 42, 24, 1.0))
    write("InfRun", infect(S["Run"], 74, 22))
    at = []
    for i in range(16):                                    # bote com os dois braços: arma, agarra, volta
        t = i / 15 * 0.8
        k = np.interp(t, [0, 0.24, 0.36, 0.5, 0.8], [30, 135, 78, 62, 20])
        h = np.interp(t, [0, 0.24, 0.36, 0.5, 0.8], [20, -4, 38, 34, 22])
        f = dict(infect([S["Idle"][0]] * 2, k, h)[0])
        for b in ("thigh_L", "shin_L"):
            f[b] = rot(X, -np.interp(t, [0, 0.24, 0.36, 0.6, 0.8], [0, 5, 26, 18, 0]) * (1 if b[0] == "t" else 0.2)) @ f[b]
        f["_h"] = Vector((0, -np.interp(t, [0, 0.24, 0.36, 0.8], [0, -0.04, 0.1, 0]), -np.interp(t, [0, 0.36, 0.8], [0, 0.06, 0])))
        at.append(f)
    write("InfSoco", at, [i / 15 * 0.8 for i in range(16)])
    tgt.animation_data.action = None
    src.animation_data_clear()
    for a in list(bpy.data.actions):
        if a not in made:
            bpy.data.actions.remove(a)
    for a, nm in [(a, a.name.split(".")[0]) for a in made]:
        a.name = nm
    # malha mínima só para o importador criar o Skeleton3D
    for o in new:
        if o.type == "MESH":
            bpy.data.objects.remove(o)
    me = bpy.data.meshes.new("vazio")
    me.from_pydata([(0, 0, 0), (0.001, 0, 0), (0, 0.001, 0)], [], [(0, 1, 2)])
    ob = bpy.data.objects.new("Caio", me)
    sc.collection.objects.link(ob)
    for b in order:
        ob.vertex_groups.new(name=b).add([0, 1, 2], 1.0 if b == "hips" else 0.0, "REPLACE")
    ob.parent = tgt
    ob.modifiers.new("A", "ARMATURE").object = tgt
    bpy.data.objects.remove(src)
    bpy.context.view_layer.update()
    for o in list(bpy.context.view_layer.objects):
        if o:
            o.select_set(o in (ob, tgt, tgt.parent))
    p = os.path.join(ROOT, "assets", "animations", "ual.glb")
    bpy.ops.export_scene.gltf(filepath=p, export_format="GLB", use_selection=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_yup=True, export_optimize_animation_size=True)
    print("GLB", os.path.getsize(p) // 1024, "KB")


main()
