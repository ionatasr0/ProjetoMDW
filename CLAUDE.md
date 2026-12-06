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
Resumo: LAB 00 concluído; LAB 01 iniciado (só MeshKit e shaders); camada lógica dos sistemas pronta e testada.
**O jogo ainda não abre** (falta `scenes/menus/boot.tscn`).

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
tests/              test_runner.gd/.tscn
assets/concept      artes conceituais do proprietário (.gdignore — fora do APK)
assets/ui           derivados usados no jogo (mapa costeiro, retrato do Orion)
```

## Comandos

```bash
# baixar Godot (Linux) se necessário
curl -sSL -o g.zip https://github.com/godotengine/godot/releases/download/4.6.2-stable/Godot_v4.6.2-stable_linux.x86_64.zip
# importar
godot --headless --path . --import
# testes (smoke do mundo desativado até game_world.tscn existir)
timeout 120 godot --headless --path . res://tests/test_runner.tscn -- --no-smoke
```
Sempre use `timeout`: se um script falhar ao carregar, o executor não chama `quit()` e trava.

## Convenções

- Sistemas de jogo = `RefCounted` sem dependência de cena; comunicação por `Events`.
- Nada de lógica duplicada por item: tudo vem dos dados.
- Arte e áudio provisórios devem ser originais e registrados em `ASSET_MANIFEST.md` (ainda a criar).
- Branch de desenvolvimento desta série de sessões: `ccr-7585f0b1-sgjwjh`.
- Commits terminam com as linhas de coautoria indicadas pelo ambiente; não citar ID de modelo em arquivos.

## Limitações do ambiente de nuvem

- `dl.google.com` bloqueado → sem Android SDK local; APK somente via GitHub Actions.
- Xvfb + Mesa disponíveis para screenshots do jogo renderizado.
