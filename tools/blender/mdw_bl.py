"""MDW — utilitários de autoria em Blender (bpy 5.x, modo background).

Construtor de malhas com materiais pintados (texturas de mdw_paint), projeção de UV
por face (tileável, em metros), segunda UV para lightmap, bake de iluminação no Cycles
e exportação GLB.
"""
from __future__ import annotations

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ------------------------------------------------------------------ materiais
_MATS: dict[str, bpy.types.Material] = {}


def mat(name: str, tex: str | None = None, color=(1, 1, 1), rough: float = 0.9,
        alpha_clip: bool = False, emission=None, scale: float = 1.0) -> bpy.types.Material:
    """Material Principled; `scale` = metros por repetição da textura (guardado no material)."""
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m["mdw_scale"] = scale
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    if tex:
        src = os.path.join(TEX, tex + ".png")
        if not alpha_clip:   # opaca vai como JPEG no GLB (4x menor)
            from PIL import Image
            os.makedirs("/tmp/mdw_tex", exist_ok=True)
            jpg = "/tmp/mdw_tex/%s.jpg" % tex
            Image.open(src).convert("RGB").save(jpg, quality=90, subsampling=0)
            src = jpg
        img = bpy.data.images.load(src, check_existing=True)
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = img
        tn.name = "albedo"
        uvn = nt.nodes.new("ShaderNodeUVMap")
        uvn.uv_map = "UVMap"
        nt.links.new(uvn.outputs["UV"], tn.inputs["Vector"])
        if color != (1, 1, 1):
            mul = nt.nodes.new("ShaderNodeMix")
            mul.data_type = "RGBA"
            mul.blend_type = "MULTIPLY"
            mul.inputs["Factor"].default_value = 1.0
            nt.links.new(tn.outputs["Color"], mul.inputs[6])
            mul.inputs[7].default_value = (*color, 1)
            nt.links.new(mul.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_clip:
            nt.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
            m.blend_method = "CLIP" if hasattr(m, "blend_method") else m.blend_method
            m.use_backface_culling = False
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission[:3], 1)
        bsdf.inputs["Emission Strength"].default_value = emission[3] if len(emission) > 3 else 2.0
    _MATS[name] = m
    return m


# ------------------------------------------------------------------ construtor
class Builder:
    """Acumula geometria em um bmesh com índices de material."""

    def __init__(self, name: str):
        self.name = name
        self.bm = bmesh.new()
        self.mats: list[bpy.types.Material] = []
        self.uvs: list = []          # (face, [(u, v), ...]) com UV própria

    def _mi(self, m) -> int:
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _tag(self, faces, m):
        mi = self._mi(m)
        for f in faces:
            f.material_index = mi

    def box(self, center, size, m, rot_z: float = 0.0, taper: float = 0.0, drop: str = ""):
        """Caixa (size = dimensões totais). taper encolhe o topo (fração).
        drop: "t" remove a face de cima, "b" a de baixo (faces escondidas não gastam lightmap)."""
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = res["verts"]
        for v in verts:
            if taper and v.co.z > 0:
                v.co.x *= 1 - taper
                v.co.y *= 1 - taper
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        mtx = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot_z, 4, "Z")
        bmesh.ops.transform(self.bm, matrix=mtx, verts=verts)
        faces = list({f for v in verts for f in v.link_faces})
        self.bm.normal_update()
        kill = [f for f in faces if ("t" in drop and f.normal.z > 0.9) or ("b" in drop and f.normal.z < -0.9)]
        if kill:
            bmesh.ops.delete(self.bm, geom=kill, context="FACES_ONLY")
            faces = [f for f in faces if f not in kill]
        self._tag(faces, m)
        return faces

    def poly(self, pts, m):
        vs = [self.bm.verts.new(Vector(p)) for p in pts]
        f = self.bm.faces.new(vs)
        self._tag([f], m)
        return f

    def cylinder(self, p0, p1, r0, r1, m, seg: int = 10, cap: bool = True):
        p0, p1 = Vector(p0), Vector(p1)
        axis = (p1 - p0)
        ln = axis.length
        q = axis.normalized().to_track_quat("Z", "Y")
        ring0, ring1 = [], []
        for i in range(seg):
            a = i / seg * math.tau
            d = Vector((math.cos(a), math.sin(a), 0))
            ring0.append(self.bm.verts.new(p0 + q @ (d * r0)))
            ring1.append(self.bm.verts.new(p0 + q @ (d * r1 + Vector((0, 0, ln)))))
        faces = []
        for i in range(seg):
            j = (i + 1) % seg
            faces.append(self.bm.faces.new((ring0[i], ring0[j], ring1[j], ring1[i])))
        if cap:
            faces.append(self.bm.faces.new(list(reversed(ring0))))
            faces.append(self.bm.faces.new(ring1))
        self._tag(faces, m)
        return faces

    def hip_roof(self, cx, cy, z, sx, sy, h, overhang, m, thick=0.12):
        """Telhado de quatro águas (colonial), com beiral."""
        x0, x1 = cx - sx / 2 - overhang, cx + sx / 2 + overhang
        y0, y1 = cy - sy / 2 - overhang, cy + sy / 2 + overhang
        ridge = max(0.0, (sx - sy) / 2)
        r0 = Vector((cx - ridge, cy, z + h))
        r1 = Vector((cx + ridge, cy, z + h))
        a, b, c, d = (Vector(p) for p in ((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)))
        bm = self.bm
        V = lambda p: bm.verts.new(p)
        va, vb, vc, vd, vr0, vr1 = V(a), V(b), V(c), V(d), V(r0), V(r1)
        faces = [bm.faces.new((va, vb, vr1, vr0)), bm.faces.new((vb, vc, vr1)),
                 bm.faces.new((vc, vd, vr0, vr1)), bm.faces.new((vd, va, vr0))]
        # espessura do beiral (faixa vertical)
        dz = Vector((0, 0, -thick))
        ea, eb, ec, ed = V(a + dz), V(b + dz), V(c + dz), V(d + dz)
        for p, q, pp, qq in ((va, vb, ea, eb), (vb, vc, eb, ec), (vc, vd, ec, ed), (vd, va, ed, ea)):
            faces.append(bm.faces.new((pp, qq, q, p)))
        faces.append(bm.faces.new((ed, ec, eb, ea)))
        self._tag(faces, m)
        return faces

    def finish(self, collection=None, smooth: bool = False) -> bpy.types.Object:
        bm = self.bm
        bm.normal_update()
        uv = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            m = self.mats[f.material_index]
            s = 1.0 / float(m.get("mdw_scale", 1.0))
            n = f.normal
            t = Vector((0, 0, 1)).cross(n)
            if t.length < 1e-3:
                t = Vector((1, 0, 0))
            t.normalize()
            b = n.cross(t)
            for loop in f.loops:
                p = loop.vert.co
                loop[uv].uv = (p.dot(t) * s, p.dot(b) * s)
        for f, cs in self.uvs:
            if f.is_valid:
                for loop, c in zip(f.loops, cs):
                    loop[uv].uv = c
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(m)
        if smooth:
            for p in me.polygons:
                p.use_smooth = True
        ob = bpy.data.objects.new(self.name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        return ob


# ------------------------------------------------------------------ cena / luz
def setup_lighting(sun_dir_deg=(58.0, 0.0, -62.0), sun_color=(1.0, 0.78, 0.55), sun_strength=5.0,
                   sky=(0.42, 0.55, 0.75), sky_strength=0.6):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 64
    sc.cycles.max_bounces = 3
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 0
    sc.cycles.transparent_max_bounces = 6
    w = bpy.data.worlds.new("Ceu")
    sc.world = w
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (*sky, 1)
    bg.inputs["Strength"].default_value = sky_strength
    ld = bpy.data.lights.new("Sol", "SUN")
    ld.energy = sun_strength
    ld.color = sun_color
    ld.angle = math.radians(2.5)
    so = bpy.data.objects.new("Sol", ld)
    so.rotation_euler = [math.radians(a) for a in sun_dir_deg]
    sc.collection.objects.link(so)
    return so


def _select_only(ob):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def add_bake_uv(ob, margin: float = 0.01, planar=None):
    """Segunda UV para lightmap. planar=(x0, y0, sx, sy): projeção de cima (chão)."""
    me = ob.data
    me.uv_layers.new(name="BakeUV")
    if planar:
        x0, y0, sx, sy = planar
        lay = me.uv_layers["BakeUV"]
        for lp in me.loops:
            co = me.vertices[lp.vertex_index].co
            lay.data[lp.index].uv = ((co.x - x0) / sx, (co.y - y0) / sy)
        return
    me.uv_layers.active = me.uv_layers["BakeUV"]
    _select_only(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=margin, area_weight=0.0, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_lightmap(ob, res: int, out_png: str, samples: int = 64):
    """Assa irradiância (direta + indireta, sem albedo) na UV BakeUV.

    Saída: PNG sRGB com valor = irradiância * 0.5 (o shader multiplica por 2),
    então a faixa útil vai até 2x (sol forte sem estourar).
    """
    sc = bpy.context.scene
    sc.cycles.samples = samples
    img = bpy.data.images.new(ob.name + "_lm", res, res, float_buffer=True, alpha=False)
    img.colorspace_settings.name = "Linear Rec.709"
    nodes = []
    for m in ob.data.materials:
        tn = m.node_tree.nodes.new("ShaderNodeTexImage")
        tn.image = img
        uvn = m.node_tree.nodes.new("ShaderNodeUVMap")
        uvn.uv_map = "BakeUV"
        m.node_tree.links.new(uvn.outputs["UV"], tn.inputs["Vector"])
        m.node_tree.nodes.active = tn
        tn.select = True
        nodes.append((m, tn, uvn))
    ob.data.uv_layers.active = ob.data.uv_layers["BakeUV"]
    _select_only(ob)
    sc.render.bake.margin = 6
    sc.render.bake.use_pass_direct = True
    sc.render.bake.use_pass_indirect = True
    sc.render.bake.use_pass_color = False
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=6, use_clear=True)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(res, res, 4)[::-1, :, :3]
    px = _denoise(px)
    v = np.clip(px * 0.5, 0, 1)
    srgb = np.where(v <= 0.0031308, v * 12.92, 1.055 * np.power(v, 1 / 2.4) - 0.055)
    from PIL import Image
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    Image.fromarray((srgb * 255 + 0.5).astype(np.uint8), "RGB").save(out_png, optimize=True)
    for m, tn, uvn in nodes:
        m.node_tree.nodes.remove(tn)
        m.node_tree.nodes.remove(uvn)
    ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    for i, l in enumerate(ob.data.uv_layers):
        l.active_render = (l.name == "UVMap")
    return out_png


def _denoise(px: np.ndarray) -> np.ndarray:
    """Desfoque leve 3x3 (lightmap é de baixa frequência; reduz ruído do Cycles)."""
    k = np.array([1, 2, 1], dtype=np.float32) / 4
    out = px.copy()
    for ax in (0, 1):
        a = np.roll(out, 1, axis=ax)
        b = np.roll(out, -1, axis=ax)
        out = a * k[0] + out * k[1] + b * k[2]
    return out


def export_glb(path: str, objects, animations: bool = False):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
              export_texcoords=True, export_normals=True, export_yup=True,
              export_image_format="AUTO")
    kw["export_animations"] = animations
    if animations:
        kw["export_animation_mode"] = "ACTIONS"
        kw["export_force_sampling"] = True
    bpy.ops.export_scene.gltf(**kw)
