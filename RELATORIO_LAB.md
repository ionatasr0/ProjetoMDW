# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-07 · **LAB 04 — Combate** · **Branch:** `ccr-8cc94732-wp5bxw`
**Parada:** LAB 04 concluído. Commit com `[skip ci]` (APK depois que o proprietário conectar o Google Drive).

## 1. O que foi implementado

| Item do LAB 04 | Implementação |
|---|---|
| Inimigos | `scripts/combat/enemy.gd` (CharacterBody3D) + `EnemySpawner`: 6 na rua (2 silentes, corredor, saqueador, drone, brutamontes); mortos não renascem (salvo em `Game.world`) |
| Inteligência artificial | Estados: repouso, patrulha, investigação, alerta, perseguição, ataque, recuo, busca. Visão (alcance, campo de visão, linha de visão, pior à noite) e audição (`Events.noise`: correr, golpes, tiros). Pensa a cada 0,2 s (1 s se longe) |
| Armas | `CombatLogic`: arma equipada, pé de cabra improvisado ou punhos; à distância com munição e **mira assistida**; durabilidade gasta e quebra |
| Dano | Ponto fraco dos dados (costas ×2, cabeça crítico, choque elétrico), dificuldade, armadura da roupa; empurrão; flash vermelho; esquiva com invulnerabilidade; morte → acorda no abrigo e perde parte da mochila (dificuldade) |
| Animações | Andar/correr/parado nos inimigos (mesmo esqueleto do Caio); golpe e investida procedurais; queda ao morrer; hélices do drone; arma na mão do Caio |
| Progressão | XP por inimigo, saque sorteado pelos drops, `enemy_killed` para missões, Orion analisa inimigos e diz o ponto fraco |

- Modelos originais: `assets/models/inimigos/silente.glb`, `saqueador.glb` (variantes de `tools/godot/build_caio.gd --variant=`),
  `drone.glb` (`tools/godot/build_drone.gd`). Corredor e brutamontes = silente em outra escala.
- HUD: botões ATACAR (J) e ESQUIVA (espaço), barra de vida sobre inimigos feridos, botões do canto direito reorganizados.

## 2. Testado de verdade
- Testes: **515 passaram, 0 falharam** (antes 494). Nova suíte `test_combate`: estados iniciais, audição → investigação,
  visão → alerta → perseguição → ataque real ao jogador, esquiva sem dano, golpe pelas costas ×2, pé de cabra como arma,
  matar com saque e evento, estilingue gastando pedra, corredor ferido recua, Orion e ponto fraco, morte e volta ao abrigo,
  inimigo morto não renasce depois de carregar. Os outros testes rodam com inimigos desligados (`EnemySpawner.enabled`).
- Capturas: `docs/screenshots/lab04_silente.png`, `lab04_hud_combate.png`.

## 3. Não testado
- No celular (sem APK). Equilíbrio de dificuldade (dano/vida) só por números, sem jogar de verdade.
- Inimigos não têm animação própria de ataque (golpe procedural).

## 4. Erros / limitações
- Sem malha de navegação: inimigos desviam de obstáculos de forma simples (podem travar em cantos).
- Triângulo preto grande à esquerda da tela (indicador antigo de objetivo) continua — rever no polimento.
- Pendências anteriores: colunas do interior claras; falas citam Lagoa Mundaú.

## 5. Compilação / APK
Sem APK (`[skip ci]`). Próximo passo combinado: gerar APK depois de conectar o Google Drive.

## 6. Próxima ação
Gerar APK (remover `[skip ci]` num commit ou disparar o workflow) e testar combate e fabricação no M34.
