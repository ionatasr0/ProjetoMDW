# CLAUDE.md — Guia para sessões do Claude no projeto MDW

Projeto: **My Days After World (MDW)** — IN LABS. RPG de sobrevivência, conhecimento e reconstrução para Android.
Proprietário trabalha principalmente pelo celular: builds devem sair do GitHub Actions.

## Regras do proprietário (obrigatórias)

- Trabalhar **um LAB por vez**. Ao concluir o LAB pedido, **PARAR** e não avançar sem ordem explícita.
- Antes de parar: atualizar `DEVELOPMENT_STATUS.md`, `CLAUDE.md` e gerar `RELATORIO_LAB.md`
  (implementado / testado de verdade / não testado / erros / compilação-APK / próxima ação), commit + push.
- Se o contexto estiver perto do limite, parar imediatamente e fazer o item acima.
- Encerrar a mensagem com **"PARADA ATINGIDA"**.
- Nunca declarar testes ou metas de desempenho que não foram medidos.
- Trate o usuário como "jooj"; ele chama o Claude de "Cláudio".

## Estado atual

Ver `DEVELOPMENT_STATUS.md` (fonte da verdade) e `RELATORIO_LAB.md`.
Resumo: LAB 00 concluído; LAB 01 com **cena de teste jogável** (`scenes/test/cena_teste.tscn`, cena principal),
GLBs originais, sombras assadas, joystick, Orion seguindo, painel de FPS; workflow de APK (2 renderers).
LAB 01b: câmera da referência + janela de visão, HUD (`scripts/ui/hud.gd`), missão `lab_mercado`
(`scripts/test_scene/missao_mercado.gd`) com salvar/carregar. M34 rodou o LAB 01 a 30 FPS (dado do proprietário).
LAB 03 (Orion) concluído: análise (`scripts/orion/`), tablet e enigmas (`scripts/ui/orion_tablet.gd`, `puzzle_panel.gd`),
controle direto. Numeração do proprietário: LAB 00 Auditoria, 01 Fundação, 02 Exploração, 03 Orion, 04 Combate,
05 Fabricação, 06 Expansão, 07 Reconstrução, 08 Campanha, 09 Polimento, 10 Distribuição. Próximo: LAB 04 (só com ordem).
Pós-LAB 03: estilo abandonado (desgaste no `baked_lit`, entulho, poças), Caio v2 (`tools/godot/build_caio.gd`), missão
"Entrar no Mercado Público" com interior (`MissaoMercado.INTERIOR` em y = -50) e escolha de assentamento.
LAB 05 (Fabricação) concluído: `ResearchSystem` (`Game.research`, anda com `advance_minutes`), projetos (`Game.has_blueprint`),
`CraftingPanel` (`hud.open_crafting(estação)`), bancadas no mercado (`MissaoMercado.build_station`), desmanche (`salvage`),
missão `lab_oficina`.
LAB 04 (Combate) concluído: `scripts/combat/` (CombatLogic, Enemy com IA de estados, EnemySpawner, PlayerCombat),
inimigos `assets/models/inimigos/`. Testes que não são de combate rodam com `EnemySpawner.enabled = false`.
Próximo combinado: gerar APK depois que o proprietário conectar o Google Drive.
Menu inicial com lobby (`scenes/menus/menu_inicial.tscn`, cena principal; jogo em `cena_teste.tscn`) e inventário clicável
(`scripts/ui/inventory_panel.gd`). Visual v1 da referência: câmera baixa, céu, `tools/godot/build_horizonte.gd` → `assets/models/cena_teste/horizonte.glb`,
ícones `scripts/ui/item_icons.gd` (TEMPORÁRIO), botões com ícone e CURAR (`hud.quick_heal`).
Visual v2: inimigos por tipo (`build_caio.gd --variant=silente|corredor|brutamontes|saqueador`, olhos emissivos em
`Enemy._add_glowing_eyes`), peças de rua `tools/godot/build_props_rua.gd` → `props/rua.glb` (`cena_teste.STREET_PROPS`).
Revisão de inimigos: `tools/godot/preview_inimigos.tscn`.
Caio v3 pela ficha `assets/concept/ficha_caio.png` (moletom marrom de zíper, calça cargo, bota). Animações **CC0** da
Universal Animation Library (Quaternius): `tools/godot/retarget_ual.gd` (biblioteca baixada à parte, fora do repo) →
`assets/animations/ual_anims.res`, aplicadas em jogo por `CharAnims.apply(model)` (Run/Walk/Idle/Sprint/Esquiva/Soco/Dano/Morte).
NÃO regravar `tools/godot/base/caio_base.glb` pelo GLTFDocument: o esqueleto vira nós vazios.
**WORLD EXPERIENCE 2.0** (ordem em `docs/ordem_world_experience_2.txt`; Fases A→D, uma por vez). Fase A (combate) feita:
`PlayerCombat` com golpe em 3 tempos (`swing`, `finish_swing()` nos testes), combo de 3, pesado, bloqueio/aparo
(`set_block`), paredes bloqueiam golpe/tiro; `Enemy.stagger`, reação `Dano`, aviso a aliados (`_call_allies`),
antenas de desvio (`_steer`), cobertura (`find_cover`, estado `cobertura`); `CameraRig.shake`; `DamageNumber`;
configs `aim_assist`, `vibration`, `damage_numbers`. Complemento: `Enemy._show_telegraph` (aviso "!"), `CombatLogic.CLASSES` (leve/medio/pesado, campo `class`), hit-stop.
Estudo de combate/mapa/base: `docs/estudo_referencias.md` (setores 64 m, 5×5 carregados, 3×3 ativos).
**Direção nova (2026-12-08): mundo semiaberto estilo Genshin/Diablo/Dota** — ver `docs/direcao_mundo_semiaberto.md`
(1 bairro de Maceió ~0,5 km² em setores; QWER, níveis/talentos, loot com raridade, masmorras, facções).
**Bloco 1 "Mundo em setores" FEITO (2026-12-09)**: `data/world/bairro_trapiche.json` → `BairroLayout` (planta, sem cena) →
`SectorBuilder` (malha por setor, `baked_lit` com `vertex_lit`, TEMPORÁRIO) → `WorldStreamer` (nó "Bairro" na cena de teste;
5×5 carregados, 3×3 com inimigos, teto 16; `WorldStreamer.enabled`). `EnemySpawner.respawn_days`. HUD: `set_region`, `map_provider`.
Câmera: `look_ahead`, `occluded` (+17° e global `mdw_see_boost`), `in_combat` (+3 m), `cam_fade` no `baked_lit`.
Combate: `Enemy._tokens`/`max_attackers()` (dificuldade `attackers`) e estado "cercar"; especiais `lunge`/`charge` (`_try_special`,
faixa `_lane`); `armor_front`; `PlayerCombat.focus_target` (anel). **Animações**: `ual_anims.res` está QUEBRADA (chaves todas iguais);
`CharAnims` descarta animação parada e monta Soco/Esquiva/Dano/Morte/Sprint por chaves sobre o Idle do GLB.
Capturador: `--horda`, `--anim=Nome@t`, `--combate`.
**Combate dos RPGs (2026-12-10)**, estudo `docs/estudo_combate_rpg.md`, ajustes `data/config/combat.json` (`CombatLogic.tuning/tune/tune_in`):
`PlayerCombat` com `_buffer` (fila), esquiva cancela `swing`, `attack_incoming` → esquiva perfeita (`counter_t`), golpe de
investida (`_dodge_age`), `chain`/`chain_bonus()`, `kick()`/`kick_cd`, `fury`/`activate_fury()`/`fury_t`, `_slowmo`,
sinais `chain_changed`/`fury_changed`/`special_event`. `Enemy`: `posture`/`max_posture`/`add_posture`/`is_broken()`
(sinal `posture_broken`), `take_hit(…, posture_dmg)`. `PlayerController.dash(…, anim_roll)`. HUD: `_kick_btn`, `_fury_btn`
(`RoundButton.fill/glow`), `show_combat_event`; teclas Q/R. Próximo: bloco 2 (níveis/talentos + QWER) — só com ordem.
A ordem confirma Ilhéus e Maceió como cidades reais do mapa (Fase C).
**Proprietário pediu: sem APK por enquanto → commits com `[skip ci]`.** Assets por script no Godot: `tools/godot/*.gd`.

**Abertura realista (2026-12-30, branch `abertura-realista`)**: `scripts/story/` (Abertura, TutorialGuide, PaperPanel, DefesaMercado, Cinema),
ligada pela flag `abertura_pendente` (menu → jogo novo). Personagens: `tools/blender/build_humanos.py` (precisa do MakeHuman em `MDW_MH`);
animações: `build_animacoes.py` (`MDW_UAL`) → `ual.glb`; interior: `build_interior.py` (`--sem-luz` reexporta sem refazer a luz);
rua: `build_cena_teste.py` (`--so=BK_X` refaz um lightmap). NÃO usar mais `tools/godot/build_caio.gd` nem `mdw_paint.py` (sobrescrevem o visual novo).
Globais de shader: `mdw_lantern`, `mdw_lantern_dir`, `mdw_ambient`. HUD: `set_stage(0..3)`, `_apply_mode`. Teste da história: `tests/historia.tscn`.
Celular de teste atual do proprietário: Galaxy A14 (4 GB).
`CaixaPreta.marca("...")` (autoload) registra o que o jogo fazia antes de cair; `tests/briga.tscn` = briga real com morte (rodar ao mexer em combate).
Vibração e MSAA desligados no celular até a causa do crash do A14 ser confirmada.

## DIREÇÃO DE ARTE OFICIAL (obrigatória)

- **Atualização 2026-12-30 (pedido do proprietário): "bem realista"** — semi-realista, texturas com relevo, luz natural. Vale sobre o "pintado à mão" abaixo.

- **3D estilizado pintado à mão (hand-painted)**, cores quentes, sol tropical, cidade colonial nordestina
  **FICTÍCIA** abandonada (nada de nomes/brasões reais), vegetação tomando os prédios. Substitui pixelado/low-poly chapado.
- **Câmera como a referência do proprietário** (`assets/concept/referencia_hud_rua.png`): FOV 52°, inclinação 21°, giro **-45°** (prédios do norte à esquerda, rua subindo à direita),
  distância 12 m (8–18 por pinça), mira a 1,8 m — `camera_rig.gd`. Céu procedural + cidade de fundo `horizonte.glb`.
  Objetos entre câmera e jogador: pontilhados via `shaders/see_through.gdshaderinc` (global `mdw_focus`).
- HUD: estética própria inspirada na referência; FPS sempre visível no topo. Cidade fictícia: "Vila do Trapiche".
- Visual final = **modelos GLB** estilizados, CC0 ou originais, sempre registrados em `ASSET_MANIFEST.md`.
  `MeshKit`/rig procedural em código **não** é visual final: só placeholder marcado como TEMPORÁRIO.
- Assets originais atuais são gerados em Blender por script (`tools/blender/*.py`, bpy 5.3) → `assets/models/**.glb`.
- Cenário estático: iluminação **pré-calculada** (lightmap do Cycles, prefixo `BK_`) + shader `baked_lit`;
  vegetação `VG_` com shader `foliage`; colisões `*-colonly`; personagens com luz direcional sem sombra + sombra-mancha.
- **Orion**: caixa retrô voadora (monitor antigo) com tela de rosto laranja (`orion_face.gdshader` na malha `Tela`).
  **Sem rodas, sem braços, sem pernas** (confirmado de novo: continua flutuante, mesmo a referência mostrando rodas).
- Nomes reais de cidade (ex.: Ilhéus) só quando a região existir no jogo; Vila do Trapiche segue fictícia.
- Celular de referência: Samsung Galaxy M34 (Exynos 1280, Mali-G68, Vulkan). Meta 30 FPS estáveis;
  escala 3D padrão 0.75. Dois APKs: Compatibility e Mobile.

## Stack

- Godot **4.6.2-stable**, GDScript tipado (inferência a partir de `Variant` é erro — declare tipos), renderer GL Compatibility.
- Autoloads (ordem importa): `Events, DB, Settings, InputSetup, AudioManager, Game, SaveManager, SceneRouter`.
- Conteúdo em `data/**/*.json`, carregado por `DB`. Use `DB.validate()` após editar dados.

## Estrutura

```
scripts/core        eventos, DB, configurações, entrada, sessão (Game), MeshKit, roteador de cenas
scripts/inventory   Inventory (RefCounted)
scripts/survival    Survival
scripts/knowledge   KnowledgeSystem
scripts/crafting    Crafting, MachineRepair
scripts/quests      QuestSystem, CircuitLogic
scripts/reconstruction SettlementSystem
scripts/player      PartySystem
scripts/npc         DialogueRunner
scripts/save        SaveManager
scripts/audio       Synth, AudioManager
shaders/            world, water, orion_face
data/               items, recipes, knowledge, quests, characters, dialogues, regions, config
scripts/player      PartySystem, PlayerController, CameraRig
scripts/npc         DialogueRunner, OrionFollower
scripts/orion       OrionBrain (lógica local, gancho de IA opcional), Scannable, OrionController (análise/controle)
scripts/ui          + OrionTablet, PuzzlePanel (LAB 03), CraftingPanel (LAB 05)
scripts/combat      CombatLogic, Enemy, EnemySpawner, PlayerCombat (LAB 04)
scripts/world       BlobShadow, DebrisScatter, Stylize, CharAnims, BairroLayout, SectorBuilder, WorldStreamer
data/world          planta do bairro (ruas, pontos de interesse, hordas)
scripts/ui          VirtualJoystick, PerfPanel, InventoryPanel
scripts/menus       MenuInicial (lobby)
scenes/menus        menu_inicial.tscn (cena principal)
scripts/test_scene  cena_teste.gd (raiz da cena de teste)
scenes/test         cena_teste.tscn (cena principal atual)
assets/models       GLBs originais (cena_teste/, personagens/) + lightmaps
assets/textures     texturas pintadas fonte (.gdignore; embutidas nos GLB)
tools/blender       autoria dos assets (mdw_paint, mdw_bl, build_cena_teste, build_personagens)
.github/workflows   android-dev.yml (APKs Compatibility + Mobile)
docs/screenshots    capturas reais (Xvfb) — .gdignore
tests/              test_runner.gd/.tscn, screenshot.gd/.tscn
assets/concept      artes conceituais do proprietário (.gdignore — fora do APK)
assets/ui           derivados usados no jogo (mapa costeiro, retrato do Orion)
```

## Comandos

```bash
# baixar Godot (Linux) se necessário
curl -sSL -o g.zip https://github.com/godotengine/godot/releases/download/4.6.2-stable/Godot_v4.6.2-stable_linux.x86_64.zip
# importar
godot --headless --path . --import
# testes (smoke do mundo antigo desativado até game_world.tscn existir; a cena de teste é testada sempre)
timeout 180 godot --headless --path . res://tests/test_runner.tscn -- --no-smoke
# screenshot real (GL Compatibility via Mesa) / renderer Mobile via lavapipe
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 res://tests/screenshot.tscn -- --out=/tmp/s.png [--walk=1] [--dist=6]
#   LAB 03: [--orion] (analisa o carro) [--tablet=conhecimento|descobertas|mapa|...] [--puzzle=circuito_postes --hint]
#   [--interior] (dentro do mercado)  LAB 05: [--oficina] [--fabricar]
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-method mobile --rendering-driver vulkan res://tests/screenshot.tscn -- --out=/tmp/vk.png
# regenerar assets (Blender como módulo Python 3.13): pip install bpy==5.3.0 numpy pillow
python tools/blender/build_cena_teste.py ; python tools/blender/build_personagens.py
```
APK: GitHub Actions `APK de desenvolvimento` → artefato `mdw-dev-apks-N` (mdw-dev-compat.apk, mdw-dev-mobile.apk).
Sempre use `timeout`: se um script falhar ao carregar, o executor não chama `quit()` e trava.

## Convenções

- Sistemas de jogo = `RefCounted` sem dependência de cena; comunicação por `Events`.
- Nada de lógica duplicada por item: tudo vem dos dados.
- Arte e áudio provisórios devem ser originais (ou CC0) e registrados em `ASSET_MANIFEST.md`.
- Branch de desenvolvimento: `ccr-8cc94732-wp5bxw` (série principal; a `labs/astra-world-expansion` é do outro assistente). Anterior: `ccr-7585f0b1-sgjwjh`.
- Commits terminam com as linhas de coautoria indicadas pelo ambiente; não citar ID de modelo em arquivos.

## Limitações do ambiente de nuvem

- `dl.google.com` bloqueado → sem Android SDK local; APK somente via GitHub Actions.
- Xvfb + Mesa (GLES3) e lavapipe (Vulkan) disponíveis para screenshots — **não** medem desempenho de celular.
- Só GitHub e registros de pacotes (PyPI/npm) acessíveis: sites de assets CC0 (Kenney, Poly Haven, Quaternius) bloqueados.
