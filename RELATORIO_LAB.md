# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-06 · **Branch:** `ccr-7585f0b1-sgjwjh` · **Motivo da parada:** ordem do proprietário.

## Situação dos LABs

| LAB | Status |
|---|---|
| LAB 00 — Auditoria | ✅ Concluído |
| LAB 01 — Fundação | 🟡 Iniciado, **não concluído** |
| LAB 02–08 (camada lógica) | 🟡 Lógica e dados adiantados e testados; sem mundo/UI |
| LAB 09–10 | ⛔ Não iniciados |

## 1. O que foi implementado

**LAB 00 — Auditoria**
- Repositório estava vazio (nenhum código, engine ou asset). Decisão: Godot 4.6.2 + GDScript tipado + GL Compatibility.
- Godot 4.6.2 baixada e validada no ambiente; projeto criado na raiz com estrutura modular.
- Artes conceituais enviadas foram guardadas em `assets/concept/` (fora do APK); mapa costeiro e ícone do Orion derivados para `assets/ui/` e `icon.png`.

**Núcleo e sistemas (código real, não pseudocódigo)**
- Autoloads: eventos, banco de dados JSON com validação referencial, configurações, mapa de entrada, áudio sintetizado por barramentos, sessão de jogo, salvamento, roteador de cenas.
- Inventário, sobrevivência, conhecimento, fabricação/desmontagem/reparo, restauração de máquinas, missões, enigma de circuito, assentamentos, grupo/progressão, diálogos, salvamento com checksum + escrita atômica + backup + migração.

**Conteúdo (dados)**
- ~80 itens, 41 receitas, 11 áreas / 32 nós de conhecimento, 17 estruturas, 9 máquinas, 2 veículos,
  5 personagens, 8 NPCs, 5 inimigos, 27 documentos de lore, 6 enigmas, 7 capítulos / 24 missões, 8 diálogos,
  falas contextuais do Orion, 4 regiões baseadas no mapa enviado.

**LAB 01 (parcial)**
- `MeshKit` (malhas combinadas com cor por vértice) e 3 shaders (cenário, água, rosto do Orion). **Não renderizados.**

## 2. O que foi testado de verdade

Comando: `godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` (Godot 4.6.2, Linux)
Resultado: **328 asserções passaram, 0 falharam.**

Cobertura: integridade de todos os dados; inventário; sobrevivência e dificuldade; conhecimento; fabricação,
desmontagem e reparo; restauração do gerador; progressão de missões (inclusive sequenciais e por estado);
assentamento; grupo/recrutamento; diálogos com condições/efeitos; salvar/carregar; recuperação de save corrompido
via backup; solubilidade dos enigmas de circuito; consistência das regiões (spawns, saídas, POIs, NPCs, máquinas).

## 3. O que NÃO foi testado

- Nada visual: nenhum frame foi renderizado; MeshKit e shaders nunca rodaram.
- Áudio sintetizado: só foi verificado que carrega sem erro de script; nenhum som foi ouvido/medido.
- Configurações, mapa de entrada e troca de cenas (sem cena para exercitá-los).
- Desempenho no Android (nenhuma medição — nenhuma meta de FPS pode ser declarada).
- `test_world_smoke` (depende de `game_world.tscn`, que não existe).

## 4. Erros e limitações

- **O jogo não abre**: `project.godot` aponta para `scenes/menus/boot.tscn`, que ainda não existe.
- Sem jogador, câmera, mundo 3D, controles de toque, inimigos, veículos, ambiente ou interface.
- `dl.google.com` bloqueado no ambiente → impossível instalar Android SDK e gerar APK localmente.
- Aviso "ObjectDB instances leaked at exit" no fim dos testes (não investigado, sem impacto funcional observado).
- Nome do mecânico ("Seu Aurélio") é provisório; o conceito de Lobby mostra Caio/Lívia/Ravi/Isabela/DOT e o de Elenco mostra um homem mais velho para tecnologia — **precisa de confirmação**.

## 5. Estado da compilação / APK

- Scripts: compilam sem erros no Godot 4.6.2 (verificado pelo executor de testes).
- **Nenhum APK/AAB gerado.** Não existem ainda `export_presets.cfg` nem workflow do GitHub Actions.

## 6. Próxima ação concreta (para concluir o LAB 01)

1. `scripts/characters/human_rig.gd` — rig procedural (silhueta do Caio conforme turnaround).
2. `scripts/player/player_controller.gd` (andar, correr, agachar, esquiva, degraus, rampas) + `camera_rig.gd` (isométrica, zoom, rotação, transparência de obstáculos).
3. `scripts/world/region_builder.gd` + `scenes/world/game_world.tscn` carregando o Pontal da Lagoa com colisões.
4. Controles de toque (joystick + botões) e `scenes/menus/boot.tscn`.
5. Screenshots via Xvfb para validar visual; ativar `test_world_smoke`.
6. Só então: workflow do GitHub Actions para gerar o primeiro APK de desenvolvimento.

Aguardando ordem do proprietário para continuar.
