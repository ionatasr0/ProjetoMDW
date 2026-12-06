"""MDW — props da missão "Reativar o Mercado Público" (originais, iluminados em tempo real).

  assets/models/props/gerador.glb          gerador portátil a gasolina, enferrujado
  assets/models/props/painel_eletrico.glb  quadro de força de parede (porta + aviso)
  assets/models/props/caixa_item.glb       caixa de componentes (coletável)

Executar: python tools/blender/build_props_missao.py   (requer texturas de mdw_paint)
"""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402,F401

import mdw_bl as B  # noqa: E402

OUT = os.path.join(B.ROOT, "assets", "models", "props")


def export(ob, name):
    B.export_glb(os.path.join(OUT, name + ".glb"), [ob])


def main():
    B.reset_scene()
    B._MATS.clear()
    rust = B.mat("ferrugem", "ferrugem", scale=0.8)
    red = B.mat("tinta_vermelha", "ferrugem", color=(1.0, 0.45, 0.35), scale=0.8)
    metal = B.mat("metal_escuro", None, color=(0.18, 0.18, 0.2), rough=0.5)
    hazard = B.mat("listras_alerta", "listras_alerta", scale=0.4)
    grey = B.mat("chapa_cinza", "concreto", color=(0.7, 0.75, 0.8), scale=0.6)
    wood = B.mat("madeira_verde", "madeira_verde", scale=0.5)
    strap = B.mat("cinta_laranja", None, color=(0.95, 0.45, 0.1), rough=0.6)

    # gerador: 1.1 x 0.7 x 0.8, frente para -Y (vira +Z no Godot)
    g = B.Builder("Gerador")
    for x in (-0.5, 0.5):
        for y in (-0.3, 0.3):
            g.box((x, y, 0.4), (0.06, 0.06, 0.8), metal)
    for z in (0.03, 0.78):
        g.box((0, 0, z), (1.06, 0.66, 0.05), metal)
    g.box((0, 0, 0.62), (0.8, 0.5, 0.26), red)                 # tanque
    g.cylinder((0.25, 0, 0.75), (0.25, 0, 0.82), 0.06, 0.06, metal)  # tampa
    g.cylinder((-0.15, -0.05, 0.15), (-0.15, -0.05, 0.45), 0.2, 0.2, rust)  # motor
    g.box((0.3, -0.05, 0.3), (0.35, 0.4, 0.32), rust)          # alternador
    g.box((0.3, -0.26, 0.3), (0.25, 0.02, 0.18), hazard)       # painel de tomadas
    export(g.finish(), "gerador")

    B.reset_scene()
    B._MATS.clear()
    grey = B.mat("chapa_cinza", "concreto", color=(0.7, 0.75, 0.8), scale=0.6)
    hazard = B.mat("listras_alerta", "listras_alerta", scale=0.4)
    metal = B.mat("metal_escuro", None, color=(0.18, 0.18, 0.2), rough=0.5)
    p = B.Builder("Painel")
    p.box((0, 0, 0), (0.6, 0.18, 0.8), grey)
    p.box((0, -0.1, 0.0), (0.54, 0.03, 0.72), grey)            # porta
    p.box((0, -0.12, 0.22), (0.24, 0.01, 0.14), hazard)       # aviso
    p.box((0.2, -0.125, -0.05), (0.04, 0.02, 0.12), metal)    # trinco
    p.cylinder((0.0, 0, 0.4), (0.0, 0, 0.9), 0.03, 0.03, metal)  # eletroduto
    export(p.finish(), "painel_eletrico")

    B.reset_scene()
    B._MATS.clear()
    wood = B.mat("madeira_verde", "madeira_verde", scale=0.5)
    strap = B.mat("cinta_laranja", None, color=(0.95, 0.45, 0.1), rough=0.6)
    c = B.Builder("Caixa")
    c.box((0, 0, 0.16), (0.46, 0.34, 0.32), wood)
    c.box((0, 0, 0.16), (0.1, 0.36, 0.34), strap)
    c.box((0, 0, 0.335), (0.3, 0.1, 0.04), strap)             # alça
    export(c.finish(), "caixa_item")
    print("props ok")


if __name__ == "__main__":
    main()
