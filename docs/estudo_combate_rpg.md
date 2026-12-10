# Estudo — combate dos RPGs de ação mais famosos → o que entra no MDW (2026-12-10)

Pesquisa feita na web (artigos de design, guias e entrevistas). Resumo em palavras próprias; fontes no fim.

## O que cada referência faz de melhor

| Jogo | Ideia central | Lição para o MDW |
|---|---|---|
| **Dark Souls 3 / Elden Ring** | Ataque inimigo em fases: pose de aviso → sinal → golpe (hitbox ativa por poucos quadros) → pose final → **retorno** (a janela para o jogador bater). Postura/“stance” oculta: cada golpe enche; cheia = inimigo cai e leva **golpe crítico**. Golpes carregados/pesados quebram postura mais rápido. Fila de comandos (input buffering). | Barra de **postura** visível; pesado, chute e aparo enchem mais; quebrou → **golpe de misericórdia**. Fila de toque no ataque. |
| **Sekiro** | Postura é o centro: defender na hora certa (aparo) não custa nada e pesa na postura do inimigo. | Aparo perfeito agora também enche muito a postura. |
| **God of War** | **Cancelamentos**: terminar uma animação mais cedo começando outra (antes do quadro do golpe ou depois dele). Pausa/lentidão no impacto bem longa em 3D. | Esquiva cancela o golpe em andamento (antes ou depois do acerto). |
| **Hades** | Quatro ações fixas e claras (ataque, especial, investida/dash, arremesso). **Ataque logo depois do dash** vira golpe de investida. Círculo vermelho no chão avisa área de perigo. | **Golpe de investida** (atacar logo após esquivar). A faixa vermelha da investida do casca-grossa já segue a ideia do aviso no chão. |
| **Batman Arkham (FreeFlow)** | Ritmo: golpes seguidos sem apanhar mantêm a **sequência** (fica mais forte e rápido); aviso acima da cabeça do inimigo antes do golpe; contra-ataque. Inimigos atacam um de cada vez. | **Contador de sequência** com bônus de dano que zera ao levar golpe; “vez de atacar” (já feito); contra-ataque pela esquiva perfeita. |
| **Genshin Impact** | Habilidade com **recarga** + **supremo** carregado por energia ganha lutando. | **CHUTE** (recarga) + **ADRENALINA** (supremo carregado por acertos, esquivas perfeitas e quebras de postura). |
| **Diablo IV / Diablo Immortal** | Controle de multidão (empurrão, atordoar) e “stagger” de chefe por barra; no celular: analógico à esquerda, botão grande de ataque à direita com habilidades em leque e mira automática no mais perto. | Chute empurra e atordoa grupos; botões em leque em volta do ATACAR; mira automática mantida. |
| **Pesquisa acadêmica de “impact feel”** | Pausa no impacto, som coerente e câmera são os três fatores que mais pesam na sensação de golpe. | Mantém pausa no impacto e tremor; lentidão maior no contra-ataque e na quebra de postura. |

## Comparação com o que o MDW já tinha (antes desta sessão)
Já tinha: golpe em 3 tempos, combo de 3, pesado, bloqueio/aparo, esquiva com invencibilidade, aviso "!" no inimigo,
pausa no impacto, tremor, números de dano, atordoamento, vez de atacar (cercar), bote/investida, crosta, anel de alvo.

Faltava (e entra agora):
1. **Fila de toque** (0,3 s) — o toque durante o golpe não se perde.
2. **Esquiva cancela o golpe** (God of War).
3. **Esquiva perfeita** (esquivar até 0,25 s antes do golpe chegar) → câmera lenta curta + **contra-ataque** (próximo golpe ×2, enche muita postura, atordoa).
4. **Golpe de investida** (Hades): atacar até 0,4 s depois de esquivar → avanço longo, ×1,5.
5. **Postura** (Sekiro/Elden Ring): barra amarela sob a vida; cheia → inimigo **quebrado** 2,5 s → **golpe de misericórdia** ×3.
6. **Sequência** (Arkham): +4% de dano por acerto seguido (até +40%); zera ao apanhar ou depois de 2,5 s sem acertar.
7. **CHUTE** (habilidade com recarga de 6 s): cone na frente, empurra longe, enche postura, interrompe golpes em preparação.
8. **ADRENALINA** (supremo, energia 0–100): 8 s de dano ×1,5, golpes mais rápidos, postura ×2, sem gasto de fôlego, 30% menos dano recebido; ao ativar, onda que empurra e atordoa em volta.
9. Correção: o avanço do golpe tocava a animação de Esquiva por cima do Soco (o Caio agachava em vez de bater).

Fica para o bloco 2 (com ordem): QWER completo por personagem, níveis/talentos que mudam essas habilidades, armas com golpe especial próprio.

## Fontes
- Game Developer — *Combat Canceled: God of War & Action Game Design* (Eric Williams).
- Game Developer — *Anatomy of an Enemy Attack in Dark Souls 3*.
- Game Developer — *7 combat systems that every game designer should study* (pausa no impacto de God of War).
- Lin et al., estudo sobre “impact feel” (hit stop, som e câmera).
- Bandai Namco — *ELDEN RING Introduction Part 4 – Combat Guide*; wikis de Elden Ring (stance/poise).
- PC Gamer / GamesRadar — Sekiro e postura; entrevistas de Miyazaki.
- Game Design Skills / StrategyWiki / Prima — Batman Arkham FreeFlow.
- PC Gamer, Tom's Guide, Game8 — Hades e Hades 2 (ataque, especial, dash, cast, dash-strike).
- GameSpot / Gamewith — Genshin (habilidade elemental com recarga, supremo com energia).
- PC Gamer / Game8 — Diablo IV (controle de multidão, stagger de chefe); TechRadar / Wikipedia — controles de Diablo Immortal.
