# RELATÓRIO — World Experience 2.0 · Fase A: Combat Experience 2.0 (2026-12-07)

**Branch experimental Astra.** A expedição costeira, as travessas abandonadas e o depósito explorável estão documentados no [relatório Astra](ASTRA_REPORT.md). O histórico abaixo descreve o desenvolvimento oficial usado como base.

Ordem do proprietário: `docs/ordem_world_experience_2.txt` (Fases A→D). Executada a **Fase A**; B, C e D aguardam ordem.

## Implementado (integrado no jogo, não só interface)
Combate corpo a corpo (`scripts/combat/player_combat.gd`):
- Golpe em 3 tempos (preparação → janela de acerto → recuperação). Só acerta quem está em **contato válido durante a janela**:
  alcance da arma + 0,45 m, arco de 75° à frente, e linha livre (raio de física) — **parede/objeto bloqueia o golpe**.
- Combo leve de 3 golpes (janela de 0,55 s); o 3º dá ×1,4 de dano, mais empurrão e atordoa.
- Golpe pesado (botão PESADO): preparação longa com recuo do corpo, ×1,8 de dano, gasta o dobro de fôlego, atordoa.
- Alcance e velocidade vêm da arma (dados); pequeno avanço do corpo no golpe; arma gira na mão; animação de soco CC0.
- Esquiva direcional (já existia, agora com animação de rolamento).
- Bloqueio (botão DEFENDER, segurar): Caio fica lento, bloqueia 75% de frente (70°), gasta fôlego; sem fôlego a guarda quebra.
  **Aparo perfeito** nos primeiros 0,25 s: nenhum dano e o inimigo fica atordoado 1,2 s.
- Reação ao impacto no Caio (animação Dano + tremor de câmera).
Distância: mira assistida opcional (`aim_assist`); sem alvo, atira para a frente; **tiro bate na parede** (raio).
Sensação de impacto: tremor curto de câmera (`CameraRig.shake`), vibração opcional (`vibration`), números de dano
opcionais (`DamageNumber`, `damage_numbers`), reação Dano no inimigo.
Inimigos (`scripts/combat/enemy.gd`):
- Atordoamento (`stagger`): não anda, não pensa, não ataca. Golpe do inimigo também é bloqueado por parede.
- Comunicação: saqueador que vê o Caio avisa aliados humanos a até 16 m com a **última posição vista** (não a atual);
  infectado guincha (ruído) e quem ouve vem investigar.
- Navegação: antenas à frente desviam de paredes, carros, árvores (±35°/70°/100°), além do destravamento que já existia.
- Cobertura: saqueador atirador ferido (<60%) procura ponto a até 6 m onde algo sólido bloqueia a linha até o Caio,
  espera ~2,5 s e volta a atirar.
HUD: botões PESADO (ícone de impacto) e DEFENDER (escudo); CURAR subiu.

## Complemento da Fase A (lições do estudo — `docs/estudo_referencias.md`)
- Aviso do golpe inimigo: "!" laranja + recuo do corpo por 0,5 s (0,4 s à distância) antes do golpe — dá para esquivar/aparar.
- Classes de arma (dados `class` em `items.json`): leve (faca, punhos), média (cano, facão, lança, bastão, pé de cabra),
  pesada (martelo, remo) — velocidade, fôlego, arco e nº de alvos por golpe diferentes.
- Congelamento de impacto (hit-stop) de 0,04–0,07 s; botão ATACAR maior (150 px).

## Testado de verdade (suíte headless: **564 passaram, 0 falharam**; `test_combate2`)
- Complemento: faca acerta só 1 alvo; martelo pesado acerta 2; hit-stop volta ao normal; inimigo mostra o aviso e ele some.
- Sem dano antes da janela; acerto na janela; fora do alcance não acerta; **parede bloqueia o golpe**;
  combo chega ao 3º e o 3º é mais forte e atordoa; pesado gasta mais, dá mais dano e atordoa;
  **um golpe acerta dois inimigos à frente**; bloqueio reduz dano; aparo zera o dano e atordoa; soltar a guarda;
  inimigo detecta a parede entre ele e o Caio; saqueador avisa aliado com a última posição; infectado guincha;
  antena desvia do obstáculo; atirador acha cobertura. Testes antigos de combate seguem passando.
- Captura real: `docs/screenshots/fase_a_combate.png`.

## Não testado / não feito nesta fase
- **Combate em equipe e comandos aos companheiros** (seção 4): ainda não há companheiros jogáveis na cena — fica para depois.
- Animações próprias de disparo/recarga, identidade de cada arma de fogo, plasma/radiação, equipamentos defensivos: não feitos.
- Sons por superfície e partículas de impacto: não feitos (só som de golpe genérico).
- Navmesh real (o desvio é por antenas); animais com comportamento de espécie: não feitos.
- Nada medido no celular (FPS, vibração real no M34).

## Erros / limitações conhecidas
- O botão DEFENDER encosta no balão de fala do Orion em 1280×720 (ajustar layout).
- Os ícones PESADO/DEFENDER são desenhos simples em código.

## Compilação / APK
- Sem APK nesta fase (`[skip ci]`); a ordem pede build no fim da Fase D.

## Próxima ação (aguarda ordem)
- Fase B — Physical Items 2.0 (modelos dos itens no chão, física simples, coleta, distribuição, escaneamento).
