"""MDW — base humana realista (MakeHuman, malha e alvos CC0) posta na pose e no esqueleto do jogo.

A base NÃO fica no repositório: clone https://github.com/makehumancommunity/makehuman e aponte MDW_MH para
`makehuman/data` (só arquivos de dados são lidos; nenhum código do MakeHuman é executado).
"""
from __future__ import annotations

import glob
import json
import math
import os

import numpy as np
from mathutils import Matrix, Vector

MH = os.environ.get("MDW_MH", "/home/claude/ext/mh/makehuman/data")


def load_obj():
    v, vt, groups, g = [], [], {}, None
    for ln in open(os.path.join(MH, "3dobjs", "base.obj")):
        p = ln.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            g = p[1]
            groups.setdefault(g, [])
        elif p[0] == "f":
            groups[g].append([tuple(int(i) - 1 for i in c.split("/")[:2]) for c in p[1:]])
    return np.array(v), np.array(vt), groups


def target(name):
    out = []
    for ln in open(os.path.join(MH, "targets", name + ".target")):
        if ln.startswith("#") or not ln.strip():
            continue
        p = ln.split()
        out.append((int(p[0]), float(p[1]), float(p[2]), float(p[3])))
    a = np.array(out).reshape(-1, 4)
    return a[:, 0].astype(int), a[:, 1:]


def targets_like(pattern):
    r = os.path.join(MH, "targets")
    return sorted(os.path.relpath(f, r)[:-7] for f in glob.glob(os.path.join(r, pattern), recursive=True))


BONEMAP = [("hips", ("root", "pelvis", "spine05")), ("spine", ("spine04", "spine03")),
           ("chest", ("spine02", "spine01", "breast", "clavicle", "shoulder01")), ("neck", ("neck",)),
           ("upper_arm", ("upperarm",)), ("forearm", ("lowerarm", "wrist", "metacarpal", "finger")),
           ("thigh", ("upperleg",)), ("shin", ("lowerleg",)), ("foot", ("foot", "toe"))]


def game_bone(b):
    side = "_L" if b.endswith(".L") else "_R" if b.endswith(".R") else ""
    for g, pre in BONEMAP:
        if b.startswith(pre):
            return g + (side if g in ("upper_arm", "forearm", "thigh", "shin", "foot") else "")
    return "head"


def rot_between(a, b):
    a, b = Vector(a).normalized(), Vector(b).normalized()
    return a.rotation_difference(b).to_matrix()


class Human:
    """verts em metros, Z para cima, frente em -Y (igual aos GLB do jogo)."""

    def __init__(self, targets: dict, height=1.78, curl=(24, 30), arm=(0.13, 0.0, -1.0), fore=(0.05, -0.2, -1.0)):
        v, self.vt, self.groups = load_obj()
        for t, w in targets.items():
            i, d = target(t)
            v[i] += d * w
        v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)
        body = sorted({i for f in self.groups["body"] for i, _ in f})
        z0, z1 = v[body, 2].min(), v[body, 2].max()
        s = height / (z1 - z0)
        v = (v - [0, 0, z0]) * s
        self.body = body
        rig = json.load(open(os.path.join(MH, "rigs", "default.mhskel")))
        wj = json.load(open(os.path.join(MH, "rigs", "default_weights.mhw")))["weights"]
        J = {k: v[idx].mean(0) for k, idx in rig["joints"].items()}
        bones = rig["bones"]
        head = {b: J[d["head"]] for b, d in bones.items()}
        tail = {b: J[d["tail"]] for b, d in bones.items()}
        G = {}

        def world(b):
            if b in G:
                return G[b]
            p = bones[b]["parent"]
            M = world(p) if p else Matrix.Identity(4)
            R = rots(b, M)
            if R is not None:
                h = M @ Vector(head[b])
                M = Matrix.Translation(h) @ R.to_4x4() @ Matrix.Translation(-h) @ M
            G[b] = M
            return M

        def dirw(M, a, b):
            return M.to_3x3() @ (Vector(b) - Vector(a))

        def rots(b, M):
            if b[-2:] not in (".L", ".R"):
                return None
            sd = b[-2:]
            sg = 1 if sd == ".L" else -1
            if b.startswith("clavicle"):
                return Matrix.Rotation(math.radians(7 * sg), 3, "Y")
            if b.startswith("upperarm01"):
                cur = dirw(M, head[b], head["lowerarm01" + sd])
                return rot_between(cur, (arm[0] * sg, arm[1], arm[2]))
            if b.startswith("lowerarm01"):
                cur = dirw(M, head[b], head["wrist" + sd])
                return rot_between(cur, (fore[0] * sg, fore[1], fore[2]))
            if b.startswith("upperleg01"):
                cur = dirw(M, head[b], head["foot" + sd])
                return rot_between(cur, (0.018 * sg, 0.012, -1.0))
            if b.startswith("foot"):
                up = M.to_3x3() @ Vector((0, 0, 1))   # planta do pé volta a ficar no chão
                return rot_between(up, (0, 0, 1))
            if b.startswith("finger"):
                f = int(b[6])
                k = int(b[8])
                across = dirw(M, head["finger5-1" + sd], head["finger2-1" + sd]).normalized()
                along = dirw(M, head["wrist" + sd], head["finger3-1" + sd]).normalized()
                n = across.cross(along) * sg    # lado da palma
                ax = across if across.cross(along).dot(n) > 0 else -across
                ang = curl[0] if k == 1 else curl[1]
                if f == 1:
                    ang *= 0.45
                self._palm = n
                return Matrix.Rotation(math.radians(-ang * self.palm_sign), 3, ax)
            return None

        self.palm_sign = 1
        nv = len(v)
        W = {}
        tot = np.zeros(nv)
        acc = np.zeros((nv, 3))
        for b, lst in wj.items():
            M = np.array(world(b))
            a = np.array(lst)
            i, w = a[:, 0].astype(int), a[:, 1]
            acc[i] += (v[i] @ M[:3, :3].T + M[:3, 3]) * w[:, None]
            tot[i] += w
            gb = game_bone(b)
            W.setdefault(gb, np.zeros(nv))
            np.add.at(W[gb], i, w)
        ok = tot > 1e-6
        self.v = v.copy()
        self.v[ok] = acc[ok] / tot[ok][:, None]
        for g in W:
            W[g][ok] /= tot[ok]
        self.W = W
        P = lambda b: np.array(world(b) @ Vector(head[b]))
        self.j = {"hips": (P("upperleg01.L") + P("upperleg01.R")) / 2 + [0, 0, 0.02], "spine": P("spine04"), "chest": P("spine02"),
                  "neck": P("neck01"), "head": P("head")}
        for sd, gd in ((".L", "_L"), (".R", "_R")):
            self.j["upper_arm" + gd] = P("upperarm01" + sd)
            self.j["forearm" + gd] = P("lowerarm01" + sd)
            self.j["wrist" + gd] = P("wrist" + sd)
            self.j["thigh" + gd] = P("upperleg01" + sd)
            self.j["shin" + gd] = P("lowerleg01" + sd)
            self.j["foot" + gd] = P("foot" + sd)
            self.j["eye" + gd] = P("eye" + sd)
            self.j["grip" + gd] = np.array(world("finger3-1" + sd) @ Vector(tail["finger3-1" + sd]))
        z = self.v[body, 2].min()
        self.v[:, 2] -= z
        for k in self.j:
            self.j[k][2] -= z
