# ASSET_MANIFEST — My Days After World (MDW)

Todos os assets abaixo são **originais**, criados para o MDW dentro deste repositório
(nenhum asset de terceiros). Licença: mesma do projeto (proprietário: IN LABS).
Status: **provisório v0** = aceito para testes de desempenho/estilo, a ser substituído
ou refinado por arte final pintada à mão.

## Direção de arte (oficial)
3D estilizado pintado à mão, cores quentes, sol tropical, cidade colonial nordestina
**fictícia** abandonada, vegetação tomando os prédios. Câmera isométrica média.

## Modelos (GLB)

| Arquivo | Conteúdo | Origem | Status |
|---|---|---|---|
| `assets/models/cena_teste/rua_colonial.glb` | Rua, calçadas, 2 prédios coloniais (barrado azul, telhado de barro), carro enferrujado, barreiras, cone, postes, 7 coqueiros, mato, trepadeiras, colisões, marcadores de spawn | Original — `tools/blender/build_cena_teste.py` (Blender 5.3 / bpy) | provisório v0 |
| `assets/models/cena_teste/lightmaps/BK_*.png` | Iluminação pré-calculada de fim de tarde (Cycles, direta + indireta) | Original — mesmo script | provisório v0 |
| `assets/models/personagens/caio.glb` | Protagonista com esqueleto (15 ossos) e animações Idle/Walk/Run | Original — `tools/blender/build_personagens.py` | provisório v0 (silhueta/proporção; falta textura pintada do rosto/roupa) |
| `assets/models/personagens/orion.glb` | Orion: caixa retrô voadora, tela de rosto (malha `Tela`), propulsor; sem rodas/braços/pernas | Original — `tools/blender/build_personagens.py` | provisório v0 |

## Texturas pintadas (fonte; embutidas nos GLB)

`assets/textures/*.png` (pasta com `.gdignore`, não vai no APK — as cópias usadas estão dentro dos GLB):
reboco_amarelo, reboco_verde, reboco_branco, tinta_azul, telhado_barro, asfalto, calcada, chao_mato,
ferrugem, madeira_verde, madeira_azul, concreto, listras_alerta, tronco_coqueiro, folha_coqueiro (RGBA),
capim (RGBA), trepadeira (RGBA). Origem: original — `tools/blender/mdw_paint.py` (numpy/Pillow).

## Shaders

| Arquivo | Uso |
|---|---|
| `shaders/baked_lit.gdshader` | cenário estático: albedo × lightmap (sem luz/sombra em tempo real) |
| `shaders/foliage.gdshader` | vegetação: recorte alfa, vento, some perto da câmera |
| `shaders/blob_shadow.gdshader` | sombra-mancha dos personagens |
| `shaders/orion_face.gdshader` | rosto do Orion (8 expressões, piscar, olhar) |
| `shaders/world.gdshader`, `shaders/water.gdshader` | escritos no LAB 01 inicial, **não usados** ainda |

## Código que gera malha em tempo de execução (TEMPORÁRIO)

- `scripts/core/mesh_kit.gd` — **placeholder temporário**; não é visual final e não é usado pela cena de teste.
- Caderno na marquise (`MissaoMercado._spawn_notebook`, LAB 03) — `BoxMesh` marrom, **TEMPORÁRIO** até existir um GLB.
- Interface do tablet e do enigma (LAB 03) — desenhada por código (`_draw`), original; inclui o rosto 2D do Orion.

## Estilo e abandono (originais, por script)

- `assets/materials/decay_mask.png` — máscara de desgaste sem emenda (rachaduras, buracos, sujeira, musgo): `tools/textures/make_decay_mask.py`.
- `assets/models/cena_teste/rua_colonial_calcada.png` e `rua_colonial_ferrugem.png` — **repintadas** por `tools/textures/repaint_texturas.py`
  (rodar de novo depois de reconstruir a cena no Blender).
- `assets/models/props/entulho.glb` — 17 peças de entulho (pedras, tijolos, reboco, tábua, papéis, saco de lixo, lata, garrafa,
  folhas, galho, pneu, lixeira) geradas no Godot por `tools/godot/build_entulho.gd`.
- `assets/models/personagens/caio.glb` — **Caio v2**: corpo humano novo gerado por `tools/godot/build_caio.gd` sobre o esqueleto
  e as animações do Caio v1 (`tools/godot/base/caio_base.glb`, do Blender). Ossos renomeados no GLB (`upper_arm_L` etc.).
- `assets/models/props/bancadas.glb` — mesa quebrada, oficina e bancada de eletrônica (LAB 05), `tools/godot/build_bancadas.gd`.
- `assets/models/interiores/mercado_interior.glb` — interior do Mercado Público, `tools/godot/build_mercado_interior.gd`.
- `assets/models/inimigos/silente.glb`, `saqueador.glb` — variantes do corpo do Caio v2 (`build_caio.gd --variant=silente|saqueador`);
  `drone.glb` — `tools/godot/build_drone.gd`. Arma na mão do Caio: caixa simples TEMPORÁRIA (`PlayerCombat._update_hand`).
- Shaders: `baked_lit` (desgaste + luz pintada), `stylized_lit` (personagens/objetos), `puddle` (poças).

## Interface / conceito

- `assets/concept/*` — artes conceituais do proprietário (referência; fora do APK).
- `assets/ui/mapa_costeiro.jpg`, `assets/ui/orion_retrato.png`, `assets/ui/icon_432.png`, `icon.png` — derivados das artes do proprietário.

## Como regenerar

```bash
pip install bpy==5.3.0 numpy pillow     # Python 3.13
python tools/blender/build_cena_teste.py   # ~5 min (bake Cycles CPU, 4 núcleos)
python tools/blender/build_personagens.py
godot --headless --path . --import
```

| assets/models/cena_teste/horizonte.glb | Cidade de fundo (casarões, igreja fictícia, coqueiros, postes, mar) | Original, gerado por `tools/godot/build_horizonte.gd` | IN LABS |
| scripts/ui/item_icons.gd | Ícones vetoriais dos itens (desenhados em código, TEMPORÁRIO) | Original | IN LABS |
| assets/models/inimigos/corredor.glb, brutamontes.glb (novos) e silente.glb, saqueador.glb (refeitos) | Inimigos por tipo | Original, `tools/godot/build_caio.gd --variant=` | IN LABS |
| assets/models/props/rua.glb | Barreira de concreto, cone, placa verde de direção | Original, `tools/godot/build_props_rua.gd` | IN LABS |
| assets/animations/ual_anims.res | Animações Run, Sprint, Walk, Idle, Esquiva (Roll), Soco (Punch_Jab), Dano (Hit_Chest), Morte (Death01), adaptadas ao esqueleto do Caio | Universal Animation Library — Quaternius, **CC0 1.0** (espelho github.com/J-Ponzo/gltf-universal-animation-library); adaptação `tools/godot/retarget_ual.gd` | Quaternius (CC0) |
| assets/models/personagens/caio.glb (v3) | Caio pela ficha do proprietário | Original, `tools/godot/build_caio.gd` | IN LABS |

## Expedição Astra

Os distritos, a perua, o acumulador, o cantil e as ferragens em `assets/models/astra` são GLBs originais da IN LABS. A fonte reproduzível é `tools/astra/build_coast.py` (Python, NumPy e trimesh). As fachadas e o mobiliário são agrupados separadamente para revelar o interior durante a exploração. A máscara de desgaste é a do projeto.

A expansão inclui os pátios da estrada cacaueira e do campus, o couraçado de estuário fictício, os aeródromos, o avião e os modelos de suprimentos, todos originais em `assets/models/astra/`. Para regenerar os GLBs e colisores, executar `python tools/astra/build_coast.py` na raiz com NumPy, SciPy e trimesh. As travessas reutilizam o entulho, as barreiras, os cones, o desgaste e as texturas pintadas do acervo oficial. As capturas em `docs/screenshots/astra_*.png` são quadros da aplicação renderizada em Godot 4.6.2.
