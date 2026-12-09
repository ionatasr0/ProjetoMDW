# RELATÓRIO — Mundo semiaberto · Bloco 1 (mundo em setores) + câmera + combate em grupo + correção das animações (2026-12-09)

Pedido do proprietário: continuar o MDW melhorando a **expansão do mapa**, a **visão da câmera** e a **forma de combate**
(inimigos e batalhas). Sem APK (commit com `[skip ci]`).

## Implementado (integrado no jogo)

### 1. Mapa: Bairro do Trapiche em setores (bloco 1 da `docs/direcao_mundo_semiaberto.md`)
- `data/world/bairro_trapiche.json`: 11 × 11 setores de 64 m (704 m × 704 m ≈ 0,5 km²), 10 ruas leste-oeste e 10 norte-sul
  (nomes fictícios), calçadas, orla com praia e mar ao sul, 7 pontos de interesse (Praça da Matriz, Igreja Matriz, Posto,
  Escola, Acampamento dos Saqueadores, Galpões do Porto, Campinho), paleta de fachadas e regras de inimigos.
- `BairroLayout` (`scripts/world/bairro_layout.gd`, sem cena): planta determinística — plano particionado SEM sobreposição
  (ruas, anel de calçada de cada quarteirão, miolo), ~1.790 lotes de casario/sobrado/ruína/galpão, ~520 objetos,
  hordas por setor (mais e piores longe do centro), feições do minimapa, nome da rua/lugar sob o Caio.
  A Vila do Trapiche (cena feita à mão) fica no setor (0,0) e é recortada: a avenida e a calçada continuam na mesma altura (0 / 0,15 m).
- `SectorBuilder` (`scripts/world/sector_builder.gd`): monta o setor com as **texturas pintadas da cena original** no shader
  `baked_lit` (novo modo `vertex_lit`: luz do sol "assada" no vértice, cor da fachada pela paleta). Malhas combinadas por
  material (≤ 12 superfícies por setor), colisão só com caixas. Casario com rodapé, cornija, platibanda ou telhado de quatro
  águas, portas/janelas com moldura (algumas arrombadas/tapadas), ruínas sem teto com entulho, igreja com torre, coreto,
  posto, barracas, barcos, carros largados, árvores e coqueiros. **TEMPORÁRIO** até os GLBs do bairro.
- `WorldStreamer` (`scripts/world/world_streamer.gd`): carrega 5×5 setores em volta do Caio (o 3×3 de perto na hora, o resto
  **um por quadro**, sem tela de carregamento), descarrega com folga de 1 setor, inimigos só no 3×3 ativo com teto de 16 vivos,
  chão de mata fora do bairro, mar, paredes invisíveis na borda, registro de setores visitados (`Game.world["setores_vistos"]`).
- HUD: o painel do topo mostra a rua/lugar atual; o minimapa desenha as ruas e quadras do bairro (recortadas no círculo) e
  pontos de inimigos (vermelho = já viu o Caio). A cidade de fundo antiga (`horizonte.glb`) fica escondida: agora a cidade é real.
- `EnemySpawner.respawn_days`: as hordas dos setores voltam no dia seguinte (a cena feita à mão continua "morto fica morto").

### 2. Câmera (`scripts/player/camera_rig.gd`) — mesma referência (FOV 52°, 21°, giro −45°, 12 m)
- **Olhar à frente**: o foco adianta até 2,2 m na direção da corrida.
- **Prédio tapando o Caio**: raio do peito do Caio até a câmera; se bater em cenário, a câmera sobe +17° (olha por cima dos
  telhados) e a janela de visão cresce (`mdw_see_boost`, novo global de shader); volta sozinha.
- **Quina/tronco colado na câmera** some em pontilhado (`cam_fade` no `baked_lit`, cena original e bairro).
- **Briga**: com inimigos em alerta a até 13 m, afasta +3 m e puxa o enquadramento 30% para o meio da briga.
- Alcance de desenho 220 m (antes 140) — o bairro continua até a névoa.

### 3. Combate
- **Vez de atacar** (hordas justas): no Sobrevivente só 2 inimigos corpo a corpo batem ao mesmo tempo (Explorador 1,
  Implacável 3 — `attackers` em `difficulty.json`); os outros entram no estado novo **"cercar"**: rodam em volta a 3,4 m,
  olhando para o Caio, e pegam a vez quando um atacante cai/sai.
- **Bote do corredor** (`lunge` em `enemies.json`): salto curto de média distância com aviso "!".
- **Investida do casca-grossa** (`charge`, já previsto nos dados e nunca usado): faixa vermelha no chão mostra o caminho por
  0,8 s; corre em linha reta (dá para esquivar); se bater numa parede fica **tonto 1,6 s de costas expostas**.
- **Crosta frontal** (`armor_front`, também nunca usado): 60% menos dano pela frente — contornar e bater pelas costas.
- **Alvo marcado**: anel laranja no chão sob quem o próximo golpe/tiro vai pegar + barra de vida dele à mostra.
- **Brilho no acerto** do inimigo (lê o golpe no meio da horda).

### 4. Correção das animações (apontada pelo proprietário)
- Diagnóstico: o `assets/animations/ual_anims.res` gravado no Caio v3 tem **todas as chaves iguais** (pose T parada):
  Idle, Walk, Run, Soco, Esquiva, Dano e Morte não mexiam — por isso Caio e inimigos ficavam de braços abertos.
- `CharAnims` agora descarta animação parada, usa Idle/Walk/Run do próprio GLB (funcionam) e monta por chaves (originais)
  Soco (prepara → golpe → volta), Esquiva (agacha e projeta), Dano (tranco), Morte (cai de costas e fica) e Sprint.
  Eixos medidos no esqueleto. Vale para o Caio, os inimigos humanos e o lobby. Captura: `docs/screenshots/animacoes_corrigidas.png`.

## Testado de verdade
- `godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` → **656 passaram, 0 falharam**
  (564 anteriores + `test_mundo_setores`, `test_camera_visao`, `test_combate3`, `test_animacoes`).
- Capturas reais em Xvfb (GL Compatibility/llvmpipe): `docs/screenshots/bairro_avenida.png`, `bairro_praca.png`,
  `bairro_combate_horda.png`, `animacoes_corrigidas.png`. Nova opção do capturador: `--horda` e `--anim=Nome@tempo`.

## NÃO testado / não medido
- **Nenhum número de desempenho no Galaxy M34** (o FPS das capturas é renderização por CPU e não vale).
  Riscos: 5×5 setores ≈ até 25 malhas de ~10 superfícies; se pesar, baixar `WorldStreamer.load_radius` para 1 (3×3).
- Montar um setor leva alguns ms no PC; no celular pode dar um engasgo curto ao cruzar setores — não medido.
- Animações por chaves são simples (sem captura); a Esquiva é agachar-e-projetar, não um rolamento completo.
- Salvar/carregar com o Caio fora da Vila do Trapiche: os sistemas salvam a posição, mas não há teste específico.

## Erros conhecidos
- Casario procedural é provisório (TEMPORÁRIO na direção de arte): sem ornamentos curvos, janelas planas.
- `ual_anims.res` continua no repositório (inútil enquanto não for refeito o retarget); pode ser apagado.
- Carros/objetos muito perto da câmera ainda aparecem grandes (somem em pontilhado só nos últimos 6,5 m).

## Compilação / APK
- Sem APK, a pedido do proprietário (commit `[skip ci]`).

## Próxima ação (só com ordem)
- Bloco 2 da direção: níveis/XP/talentos + habilidades QWER com recarga.
- Ou: medir no M34 (FPS andando pelo bairro) e ajustar o raio de carga.
