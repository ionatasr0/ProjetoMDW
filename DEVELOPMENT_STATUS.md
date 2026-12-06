# DEVELOPMENT_STATUS — My Days After World (MDW)

_Atualizado em 2026-12-06 — sessão interrompida por ordem de parada do proprietário._

## Etapa atual

**LAB 01 — Fundação: INICIADO, NÃO CONCLUÍDO.**
O LAB 00 está concluído e a camada lógica de vários sistemas (planejada para LAB 02–08) foi adiantada e testada.
**O jogo ainda NÃO abre**: não existe cena principal, mundo 3D, jogador nem interface.

## Engine e ambiente

- Godot **4.6.2-stable**, GDScript tipado, renderer **GL Compatibility**, orientação paisagem.
- Projeto na raiz do repositório (`project.godot`).
- Validação local: Godot 4.6.2 headless (Linux). Xvfb + Mesa disponíveis para screenshots (ainda não usados).
- Android SDK **indisponível localmente** (`dl.google.com` bloqueado pelo proxy) → APK só via GitHub Actions (ainda não configurado).

## Sistemas concluídos (lógica + testes automatizados)

| Sistema | Arquivo | Testado |
|---|---|---|
| Barramento de eventos | `scripts/core/events.gd` | indiretamente |
| Banco de dados JSON + validação referencial | `scripts/core/database.gd` | sim |
| Configurações persistentes | `scripts/core/settings.gd` | não (sem UI) |
| Mapa de entrada (teclado/controle) | `scripts/core/input_setup.gd` | não |
| Troca de cenas com fade | `scripts/core/scene_router.gd` | não |
| Áudio sintetizado por categorias + pools | `scripts/audio/*.gd` | só carrega sem erro |
| Sessão de jogo (estado da campanha) | `scripts/core/game.gd` | sim |
| Inventário (peso, pilhas, durabilidade, transferência) | `scripts/inventory/inventory.gd` | sim |
| Sobrevivência (fome, sede, energia, temperatura, sangramento, infecção, contaminação, dificuldade) | `scripts/survival/survival.gd` | sim |
| Conhecimento (11 áreas, fragmentos, descobertas) | `scripts/knowledge/knowledge_system.gd` | sim |
| Fabricação, desmontagem, reparo de equipamento | `scripts/crafting/crafting.gd` | sim |
| Restauração de máquinas | `scripts/crafting/machine_repair.gd` | sim |
| Missões orientadas a dados | `scripts/quests/quest_system.gd` | sim |
| Lógica do enigma de circuito | `scripts/quests/circuit_logic.gd` | sim |
| Assentamentos (indicadores, simulação diária) | `scripts/reconstruction/settlement_system.gd` | sim |
| Grupo (nível, XP, atributos, troca de personagem) | `scripts/player/party_system.gd` | sim |
| Diálogos ramificados (condições/efeitos) | `scripts/npc/dialogue_runner.gd` | sim |
| Salvamento (slots, checksum, escrita atômica, backup, migração) | `scripts/save/save_manager.gd` | sim |

## Conteúdo em dados (`data/`) — validado por teste de integridade

~80 itens, 41 receitas, 32 nós de conhecimento, 17 estruturas, 9 máquinas, 2 veículos,
5 personagens, 8 NPCs, 5 tipos de inimigo, 27 documentos, 6 enigmas, 7 capítulos / 24 missões,
8 diálogos, falas do Orion e 4 regiões (Pontal da Lagoa, Passagem do Trapiche, Cais Velho, Cabrança).

## Parcialmente implementado (escrito, NÃO testado, NÃO integrado)

- `scripts/core/mesh_kit.gd` — construtor de malhas combinadas com cor por vértice.
- `shaders/world.gdshader`, `shaders/water.gdshader`, `shaders/orion_face.gdshader` (rosto do Orion com 8 expressões).
  Nenhum foi renderizado ainda; a ordem de vértices (winding) do MeshKit não foi verificada visualmente.

## Pendente (LAB 01 em diante)

- Cena principal (`scenes/menus/boot.tscn` é referenciada em `project.godot` mas **não existe**).
- Rig humano procedural, controlador do jogador, câmera isométrica, controles de toque.
- Construtor de regiões (`RegionBuilder`), mundo (`game_world.tscn`), colisões, interações.
- Orion 3D, inimigos/IA, combate, veículos, ambiente (dia/noite, clima).
- Toda a interface (menus, HUD, tablet do Orion, inventário, fabricação...).
- GitHub Actions, `export_presets.cfg`, APK/AAB.
- Documentos: GAME_DESIGN.md, ARCHITECTURE.md, ROADMAP.md, ASSET_MANIFEST.md, TEST_REPORT.md, KNOWN_ISSUES.md, CHANGELOG.md.

## Decisões técnicas

- Conteúdo 100% em JSON; lógica nunca duplica definições.
- Sistemas como `RefCounted` comunicando via `Events` → testáveis sem cena.
- Arte provisória **original** procedural (malhas combinadas, 1 draw call por peça) até existirem GLB definitivos.
- Áudio provisório sintetizado em tempo de execução (sem arquivos de terceiros).
- Artes conceituais do proprietário em `assets/concept/` (com `.gdignore`, fora do APK); derivados em `assets/ui/`.
- Personagens: Caio (protagonista), Orion, Lívia (combate), Ravi (inventor), "Seu Aurélio" (tecnologia/mecânica — **nome provisório**; Isabela virou NPC radialista). Aguarda confirmação do proprietário.

## Bugs / riscos conhecidos

- Projeto não executa como jogo (falta cena principal).
- `test_world_smoke` existe no executor mas depende de `game_world.tscn` (inexistente) → rodar sempre com `-- --no-smoke` por enquanto.
- Aviso "ObjectDB instances leaked at exit" ao fim dos testes (inofensivo, não investigado).

## Testes realizados

`godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` → **328 passaram, 0 falharam** (Godot 4.6.2, Linux).

## Arquivos modificados nesta sessão

Todo o repositório (estava vazio): `project.godot`, `icon.png`, `.gitignore`, `.gitattributes`,
`scripts/**`, `data/**`, `shaders/**`, `tests/**`, `assets/concept/**`, `assets/ui/**`, documentos na raiz.

## Próxima ação concreta

1. Escrever `scripts/characters/human_rig.gd` (rig procedural) e `scripts/player/player_controller.gd` + `camera_rig.gd`.
2. Escrever `scripts/world/region_builder.gd` e `scenes/world/game_world.tscn` carregando `pontal`.
3. Criar `scenes/menus/boot.tscn` mínimo → abrir direto no mundo.
4. Renderizar com Xvfb e conferir visual (winding do MeshKit, shaders).
5. Habilitar `test_world_smoke` e então fechar o LAB 01.
