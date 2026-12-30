# RELATÓRIO — Crash em combate no Galaxy A14 (2026-12-30)

O proprietário relatou: o jogo fecha ao lutar (APK `0.2.0-abertura`, motor release). **Causa do fechamento NÃO confirmada**: não se
reproduz no computador, nem no motor release (`tests/briga.tscn` empacotado).

## Corrigido (confirmado por teste)
- **Morte do Caio quebrava a mochila**: a penalidade deixava espaços `{}` na lista e todo acesso a `["id"]` falhava (milhares de erros
  por minuto; coleta, peso e telas paravam). Agora os itens saem da lista.
- **Peças da missão se perdiam na morte** e não voltavam ao mapa: `PlayerCombat._mission_items()` protege.
- Recarga dos botões e minimapa desenhavam polígonos inválidos.
- Memória de vídeo: 335 MB → 105 MB (texturas dos modelos com `compress/mode=2`, ETC2 no Android). Medido no computador.

## Desligado no celular por precaução (suspeitos)
- Vibração no golpe e MSAA.

## Novo
- `CaixaPreta` (autoload): registro em `user://caixa_preta.txt` gravado na hora; se a sessão cair, o menu mostra o fim, com botão de
  copiar, e liga o modo seguro (sem número de dano, pausa no impacto e brilho). Nada sai do aparelho.
- `tests/briga.tscn`: briga real, com morte garantida. Usar sempre que mexer em combate.

## Testado: 690/0, história OK, 5 brigas no editor + 3 no motor release sem erro. APK 0.2.1 (debug, assinado v2) gerado.
## NÃO testado: o APK no Galaxy A14.
## Próxima ação: proprietário testa; se fechar, mandar o relatório da caixa-preta.

---

# RELATÓRIO — Abertura realista e completa (2026-12-30)

Pedido do proprietário: "melhore ao máximo o jogo… bem realista e bem mais completa a parte inicial". Branch `abertura-realista`
(criada de `ccr-8cc94732-wp5bxw`). Commit com `[skip ci]`.

## Implementado
- **Personagens**: Caio, Silente, Corredor, Casca-grossa e Saqueador com corpo humano (base MakeHuman, CC0), roupa, cabelo, pele,
  mapa de normais e sujeira originais: `tools/blender/build_humanos.py` + `mdw_human.py`. Mesmo esqueleto de antes.
- **Animações**: Universal Animation Library (CC0) refeita (`tools/blender/build_animacoes.py` → `assets/animations/ual.glb`).
  Substitui a `ual_anims.res`, que estava parada em pose T. Infectados têm versões próprias (`Inf*`).
- **Texturas** semi-realistas (`tools/blender/mdw_real.py`), usadas também pelos setores gerados do bairro.
- **Rua**: fachadas com cercadura, venezianas, sacadas, beiral, fiação, carro novo; lightmaps refeitos.
- **Mercado por dentro** (`tools/blender/build_interior.py`): reconstruído, com DUAS luzes pré-calculadas (apagado/aceso), feixes de sol e poeira.
- **História** (`scripts/story/`): `Abertura` (cena inicial, dá para pular), `TutorialGuide`, `PaperPanel` (3 papéis),
  `DefesaMercado` (3 ondas, barricada, soleira eletrificada), `Cinema` (barras, legenda, títulos).
- **Missão**: porta com tábuas arrancadas e folhas que abrem, lanterna no escuro (`mdw_lantern`), emboscada ao pegar a vela,
  lâmpadas piscando, objetivo novo "Defender o Mercado", mapa de caminhos (NavigationMesh) dentro do Mercado.
- **HUD**: botões do Orion e de combate não se sobrepõem mais (aparecem conforme a situação); no começo a tela tem poucos botões.

## Bugs encontrados e corrigidos
- Infectado ferido fugia pela porta do interior e caía fora do mapa (a onda nunca terminava).
- Infectados presos atrás da viga caída; letreiro "QUEBRADO" ficava sobre inimigo morto.

## Testado de verdade
- `test_runner` → **690 passaram, 0 falharam** (ajustes: animação "Golpe" com arma, 7 inimigos na rua, tempo da porta e das luzes).
- `tests/historia.tscn` → joga do jogo novo ao assentamento, com verificação de cada etapa. OK.
  `godot --headless --fixed-fps 60 --path . res://tests/historia.tscn` (com `-- --out=/pasta/nome` e Xvfb, tira fotos).
- APK release assinado (v2) gerado localmente; assinatura e conteúdo conferidos no computador.

## NÃO testado / não medido
- **Nada foi medido no celular**: FPS, memória, aquecimento e instalação do APK. MSAA 2x ligado por padrão na cena.
- Dificuldade das 3 ondas com um jogador de verdade (o teste automático é invulnerável).
- Som ouvido por uma pessoa.

## Limites
- Bairro gerado fora da rua inicial ganhou só as texturas; continua mais simples que a rua feita à mão.
- O trabalho dos patches de 9/12 (talentos, loot com raridade, `mundo-setores`) nunca foi enviado ao GitHub e NÃO está nesta branch.

## Próxima ação (só com ordem)
- Testar o APK no Galaxy A14 e anotar o FPS do topo da tela.

---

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
