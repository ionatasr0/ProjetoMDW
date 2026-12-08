# Direção: mundo semiaberto (decisão do proprietário, 2026-12-08)

Referências pedidas: Genshin, Diablo e Dota. O que vem de cada um:

| De onde | O que entra no MDW |
|---|---|
| Genshin | **Regiões grandes contínuas**: andar de um bairro ao outro sem tela de carregamento (streaming por setores). |
| Diablo | **Muito inimigo e loot** (hordas; raridade comum → raro → épico → lendário); **habilidades com recarga** em volta do ATACAR; **masmorras/interiores** com chefe no fim; **níveis e árvore de talentos**. |
| Dota | **Habilidades QWER** (4 por personagem, com recarga); **facções brigando entre si** por território. |

Fora por enquanto: trocar de personagem, escalar/planar, teleportes (Genshin); câmera mais alta e névoa de guerra (Dota).

## Primeira versão
- Tamanho: **1 bairro grande de Maceió, ~0,5 km²** (≈ 700 m × 700 m), bem denso, em setores de 64 m
  (carrega 5×5 = 320 m em volta do Caio, ativa 3×3) — ver `docs/estudo_referencias.md`.
- A cena de teste atual (Vila do Trapiche / Mercado Público) vira um dos setores.

## Ordem proposta (um bloco por vez, com parada)
1. **Mundo em setores** — `WorldStreamer` (carrega/descarrega setores por distância, sem tela de carregamento),
   formato de setor em dados, 1º bairro com ruas, quadras e pontos de interesse; salvar/carregar por setor.
2. **Níveis, XP e árvore de talentos** + **habilidades QWER com recarga** (Caio: 4 habilidades; botões em volta do ATACAR).
3. **Loot com raridade** + hordas (EnemySpawner por setor, com limite para o M34).
4. **Masmorras/interiores** com chefe (o interior do mercado é o molde).
5. **Facções** (infectados × saqueadores × outra facção humana) disputando território, com patrulhas que se enfrentam.
Depois: Fase B (itens físicos) e o resto da ordem World Experience 2.0 se encaixam nesses blocos.
