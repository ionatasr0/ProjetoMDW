# RELATÓRIO — Combate inspirado nos RPGs famosos (2026-12-10)

Pedido do proprietário: pesquisar o combate dos RPGs mais famosos e fazer um combate bom no MDW. Sem APK (`[skip ci]`).
Estudo completo, com fontes: `docs/estudo_combate_rpg.md` (Dark Souls 3/Elden Ring, Sekiro, God of War, Hades, Batman Arkham,
Genshin Impact, Diablo IV/Immortal e pesquisa acadêmica sobre "sensação de impacto").

## Implementado (integrado no jogo)
Ajustes todos em `data/config/combat.json` (`CombatLogic.tuning()`).
- **Fila de toque** (Elden Ring): tocar ATACAR durante um golpe guarda o comando (até 1 s) e ele sai assim que o golpe termina.
- **Esquiva cancela o golpe** (God of War): a esquiva corta o golpe em andamento, antes ou depois do acerto.
- **Esquiva perfeita** (estilo Bayonetta/Arkham): esquivar até 0,25 s antes do golpe chegar → câmera lenta curta, inimigo
  tonto, letreiro "ESQUIVA PERFEITA!" e **contra-ataque** liberado por 1,4 s (golpe rápido, ×2 de dano, enche muita postura).
  O inimigo avisa o instante do golpe (`Enemy._attack` → `attack_incoming`).
- **Golpe de investida** (Hades): atacar até 0,4 s depois de esquivar → avanço longo, ×1,5.
- **Postura** (Sekiro/Elden Ring): barra amarela sob a vida de cada inimigo (silente 40, corredor 30, casca-grossa 130,
  saqueador 50, drone 25). Leve enche 1×, 3º do combo 1,6×, pesado 2,4×, contra-ataque 3×; aparo perfeito enche 50%;
  baixa sozinha depois de 2,5 s sem apanhar. Cheia → **QUEBRADO** 2,6 s (cambaleia, letreiro) → próximo golpe é
  **golpe de misericórdia** ×3 (o Caio vira sozinho para quem está quebrado).
- **Sequência** (Batman Arkham FreeFlow): acertos seguidos dão +4% de dano cada (até +40%), contador "×N SEQUÊNCIA" na
  tela; zera ao apanhar (sem bloquear) ou depois de 2,5 s sem acertar.
- **CHUTE** (habilidade com recarga, botão novo; tecla Q): cone de 60° na frente, empurra longe, enche 40% da postura,
  atordoa e **interrompe golpe em preparação**. Recarga 6 s mostrada no botão (pizza escura que vai enchendo).
- **ADRENALINA** (supremo, botão novo; tecla R; estilo Genshin/Diablo): energia ganha acertando (+6), com esquiva/aparo
  perfeitos (+20), apanhando (+3). Cheia (botão pulsando) → onda que empurra e atordoa em volta + 8 s de dano ×1,5,
  golpes 35% mais rápidos, postura ×2, sem gastar fôlego, 30% menos dano recebido; o Caio brilha laranja.
- **Animação de chute** nova (por chaves, original) em `CharAnims`.
- **Correção**: o avanço de cada golpe chamava a animação de Esquiva por cima do Soco (o Caio agachava em vez de bater).
  `PlayerController.dash(..., anim_roll=false)` para avanço de golpe e empurrão.
- HUD: botões CHUTE e ADRENALINA à esquerda do grupo de ação, contador de sequência à esquerda, letreiro central de
  eventos (esquiva perfeita, contra-ataque, golpe de misericórdia, adrenalina).

## Testado de verdade
- `godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` → **690 passaram, 0 falharam**
  (novo `test_combate4`: animação de soco no golpe, fila de toque vira 2º golpe, esquiva cancela, investida, sequência
  sobe/zera e aparece no HUD, postura parcial/quebra/golpe de misericórdia, **esquiva perfeita contra um golpe real de
  inimigo**, câmera lenta termina, chute com recarga/interrupção/animação, adrenalina carrega/ativa/onda/sem fôlego/acaba).
- Captura real (Xvfb): `docs/screenshots/combate_rpg.png` (opção nova do capturador: `--combate`, junto com `--horda`).

## NÃO testado / não medido
- **Sensação no celular** (tempo das janelas, tamanho/posição dos botões novos) — precisa de teste do proprietário no M34.
- Desempenho no M34 não medido (nada pesado foi adicionado: barras são 2 quads por inimigo).
- Câmera lenta e pausa no impacto juntas em situações extremas (muitos inimigos) — só testado em cenário controlado.

## Erros conhecidos / limites
- Animações são por chaves simples (sem captura de movimento).
- Contra-ataque não tem animação própria (usa o Soco, mais rápido).
- Esquiva perfeita só vale para golpes corpo a corpo (tiro não avisa).

## Compilação / APK
- Sem APK, a pedido do proprietário (commit `[skip ci]`).

## Próxima ação (só com ordem)
- Bloco 2 da direção: níveis/talentos + QWER completo (o CHUTE e a ADRENALINA já seguem o formato: recarga e energia).
- Ou: chefe com barra de postura grande e golpes em fases (Elden Ring/Diablo) para testar tudo junto.
