# DEVELOPMENT_STATUS — My Days After World (MDW)

_Atualizado em 2026-12-06 — LAB 03 (Orion) concluído; ver RELATORIO_LAB.md._

## Etapa atual

**LAB 04 — Combate: CONCLUÍDO (2026-12-07)**. Inimigos com IA de estados, armas, dano, esquiva, morte/abrigo, saque e XP.
Testes **515/0**. Sem APK (próximo passo, depois do Google Drive). LABs feitos: 00, 01, 01b, 03, 04, 05. Detalhes: RELATORIO_LAB.md.


**LAB 05 — Fabricação: CONCLUÍDO (2026-12-07)**. Pesquisa, projetos, bancadas no assentamento, tela de fabricação,
desmanche e a missão "Montar a oficina". Testes **494/0**. Sem APK (pedido). LAB 04 (Combate) pendente. Detalhes: RELATORIO_LAB.md.


**Pós-LAB 03 (2026-12-06)**: estilo de cidade abandonada, Caio v2 humanizado e nova primeira missão
"Entrar no Mercado Público" (robô sem bateria, pé de cabra, interior, tomada, assentamento). Testes **457/0**. Sem APK (pedido).
Detalhes em RELATORIO_LAB.md. Anterior:


**LAB 03 — Orion: CONCLUÍDO** (o proprietário indicou que o projeto está no LAB 03; o LAB 01b cobriu
interações, coleta, inventário e salvamento da exploração na cena de teste — regiões reais ainda não existem).
Testes: **442/0**. APK: gerado pelo GitHub Actions no push (resultado a conferir). FPS do M34 desta versão **não medido**.

| LAB 03 — item | Implementação | Estado |
|---|---|---|
| Representação funcional | `orion.glb` + `OrionFollower` (já existia) — expressões da tela seguem o humor | testado ✅ |
| Voo | segue o jogador; voa até o alvo durante a análise; voo livre no controle direto | testado ✅ |
| Interface (modo tablet) | `scripts/ui/orion_tablet.gd`: Missões, Conhecimento, Descobertas, Documentos, Receitas, Mapa, Orion; pausa o jogo | testado ✅ + captura |
| Análise | `scripts/orion/orion_brain.gd` + `scannable.gd` + `orion_controller.gd`; botão ANALISAR, tecla Q; 13 alvos na cena | testado ✅ + captura |
| Conhecimento | análise nova → descoberta + fragmentos; árvore navegável com Estudar no tablet | testado ✅ |
| Enigmas | `scripts/ui/puzzle_panel.gd` (circuito, material, teclado) + dicas progressivas do Orion sem entregar a resposta | testado ✅ + captura |
| Controle direto | botão PILOTAR / tecla G; SUBIR/DESCER; colisão por raio; limite de sinal 20 m; gasta bateria | testado (lógica) ✅, sem captura |

## Histórico

**LAB 01b concluído**: câmera da referência (FOV 40°, 40°, giro 45°, pinça, janela de visão), polimento visual,
HUD completo, missão jogável "Reativar o Mercado Público" (`lab_mercado`) com salvar/carregar. Testes: **370/0**.
APK: artefato `mdw-dev-apks-3`. FPS do M34 desta versão **não medido**. (Histórico do LAB 01 abaixo.)

**LAB 01 — Fundação: cena de teste jogável entregue.** O jogo agora abre direto na cena de teste
(`scenes/test/cena_teste.tscn` é a `run/main_scene`). Ainda não há menus, HUD de jogo nem regiões reais.

## Direção de arte oficial (nova)

3D estilizado pintado à mão, cores quentes, sol tropical, cidade colonial nordestina **fictícia** abandonada,
vegetação tomando os prédios, câmera isométrica média. Visual final por **GLB** (CC0 ou original, no
`ASSET_MANIFEST.md`); malha por código só como placeholder temporário. Orion = caixa retrô voadora com tela
de rosto laranja, sem rodas/braços/pernas. Detalhes em `CLAUDE.md`.

## Engine e ambiente

- Godot **4.6.2-stable**, GDScript tipado. Renderer padrão **GL Compatibility**; segundo APK com **Mobile (Vulkan)**.
- Assets autorados com **Blender 5.3 como módulo Python** (`bpy` do PyPI) — scripts em `tools/blender/`.
- Android SDK indisponível localmente → APK gerado no **GitHub Actions** (`.github/workflows/android-dev.yml`).
- Sites de assets CC0 (Kenney, Poly Haven, Quaternius, OpenGameArt) **bloqueados** pelo proxy → todos os assets são originais.

## Cena de teste (LAB 01)

| Item | Implementação | Estado |
|---|---|---|
| Rua + 2 prédios coloniais (barrado azul, telhado de barro, pilastras, cimalha, janelas com folhas de madeira) | `rua_colonial.glb` | renderizado ✅ |
| Coqueiros (7), mato (230 tufos), trepadeiras nas fachadas | GLB + `foliage.gdshader` (vento, some perto da câmera) | renderizado ✅ |
| Carro enferrujado, barreiras de concreto, cone, postes, entulho | GLB | renderizado ✅ |
| Luz de tarde com **sombras pré-calculadas** | lightmaps Cycles (`BK_*.png`) + `baked_lit.gdshader`; sem mapa de sombras em tempo real | renderizado ✅ |
| Névoa leve | `Environment` fog exponencial (densidade 0.0075, cor quente) | renderizado ✅ |
| Protagonista (Caio) controlável | `PlayerController` + `caio.glb` (Idle/Walk/Run) + joystick virtual + botão CORRER + teclado | testado ✅ |
| Orion seguindo | `OrionFollower` + `orion.glb` + rosto `orion_face.gdshader` (piscar, olhar) | testado ✅ |
| Câmera isométrica média | `CameraRig` (zoom por roda/teclas) | renderizado ✅ |
| Painel FPS / tempo de frame | `PerfPanel`: FPS, média/pior/p99 ms, CPU ms, draw calls, triângulos, renderer, GPU, escala 3D −/+, limite FPS 30/60/livre | renderizado ✅ |
| Escala 3D ajustável, padrão 0.75 | `Viewport.scaling_3d_scale` (bilinear); `Settings.render_scale` = 0.75 | testado ✅ |

## Sistemas (lógica + testes) — inalterados nesta sessão

Eventos, DB JSON, configurações, entrada, áudio sintetizado, sessão, inventário, sobrevivência, conhecimento,
fabricação, restauração de máquinas, missões, enigmas de circuito, assentamentos, grupo, diálogos, salvamento.
Única mudança: `Settings.DEFAULTS.render_scale` 0.85 → **0.75** (pedido do proprietário).

## Testes realizados (de verdade)

- `godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` → **341 passaram, 0 falharam**
  (328 anteriores + 13 novos em `test_cena_teste`).
- Renderização real em Xvfb: GL Compatibility (Mesa llvmpipe) e Mobile/Vulkan (lavapipe) — capturas em `docs/screenshots/`.
- GitHub Actions: **sucesso** — testes 341/0 no runner e os 2 APKs gerados (artefato `mdw-dev-apks-2`); renderer de cada APK conferido dentro do arquivo.

## NÃO medido

- **Desempenho no Galaxy M34**: nenhum número real. O painel mostra ~30 FPS no container, mas é renderização por
  CPU (llvmpipe) com limite de 30 FPS — **não vale como medição de celular**.

## Bugs / riscos conhecidos

- Arte é "provisório v0": personagens sem textura pintada (só cores por material), proporções simples, animação
  feita por chaves (sem captura); prédios em caixas sem ornamentos curvos.
- Lightmaps usam smart-UV: algumas costuras/bordas podem aparecer de perto; resolução 1024–2048.
- `test_world_smoke` antigo continua desativado (depende de `game_world.tscn`, inexistente).
- Aviso "ObjectDB instances leaked at exit" ao fim dos testes (inofensivo).
- `scenes/menus/boot.tscn` não existe; a cena principal foi apontada para a cena de teste.

## Próxima ação concreta

1. Instalar os dois APKs no Galaxy M34 e anotar FPS/tempo de frame do painel em escala 0.75 e 1.0 (Compatibility × Mobile).
2. Decidir o renderer padrão com base nesses números.
3. Refinar arte v0 → v1: textura pintada nos personagens, ornamentos coloniais (frontões, arcos), mais variedade de props.
4. Construir regiões reais (`RegionBuilder` a partir de `data/regions/*.json`) com o mesmo pipeline de GLB + bake.


## 2026-12-07 — Inventário clicável + menu de início
- Inventário em grade tocável com ações (`InventoryPanel`). Menu inicial com lobby 3D é a cena principal (`scenes/menus/menu_inicial.tscn`).
- Testes: 525/0. Próximo (com ordem): visual e HUD no estilo de `assets/concept/referencia_hud_rua.png`.

## 2026-12-07 — Visual da referência v1
- Câmera baixa (FOV 52°, 21°, 12 m) com céu tropical; cidade de fundo + mar (`horizonte.glb`, ~38 mil vértices, 2 malhas, sem sombra).
- Ícones vetoriais para todos os itens (hotbar e mochila); botões redondos com ícone; botão CURAR com contador.
- Testes 527/0. Não medido no celular.
- Câmera corrigida para giro -45° (igual à referência); horizonte estendido para leste. Testes 527/0.

## 2026-12-07 — Visual da referência v2
- Inimigos com visual próprio: silente (crostas, rasgos, veias, sangue seco), corredor (camisa vermelha rasgada),
  casca-grossa (crostas minerais), saqueador (colete com bolsos, pano no rosto, joelheiras, coturno); olhos brilhando nos infectados.
- Rua: barreiras de concreto listradas (com colisão), cones e placa verde (Centro / Porto / Mercado Público).
- Testes 527/0.

## 2026-12-07 — Caio v3 + animações CC0
- Caio pela ficha do proprietário; animações da Universal Animation Library (Quaternius, CC0) adaptadas ao esqueleto
  (corrida, caminhada, parado, sprint, rolamento, soco, dano, morte) — Caio, inimigos humanos e lobby.
- Esquiva toca o rolamento; golpe toca o soco; inimigos socam e caem com animação. Testes 534/0.

## 2026-12-07 — World Experience 2.0 · Fase A (Combat Experience 2.0)
- Golpe em 3 tempos com janela de acerto; combo leve de 3; golpe pesado; bloqueio com aparo perfeito; avanço do corpo;
  paredes bloqueiam golpes e tiros (jogador e inimigo); reação/atordoamento do inimigo; tremor de câmera, vibração e
  números de dano (configuráveis); IA: aviso entre saqueadores, guincho dos infectados, desvio de obstáculos, cobertura.
- Testes 556/0. Fases B, C e D pendentes.
- Complemento Fase A: aviso do golpe inimigo, classes de arma leve/média/pesada, hit-stop, ATACAR maior. Estudo em `docs/estudo_referencias.md`. Testes 564/0.

## 2026-12-08 — Direção: mundo semiaberto
- Decisões do proprietário registradas em `docs/direcao_mundo_semiaberto.md` (nada implementado ainda).

## 2026-12-09 — Mundo em setores (bloco 1) + câmera + combate em grupo + animações corrigidas
- Bairro do Trapiche (~0,5 km², 11×11 setores de 64 m) gerado dos dados e carregado por setor sem tela de carregamento
  (`BairroLayout`, `SectorBuilder`, `WorldStreamer`); minimapa e nome da rua no HUD; hordas por setor que voltam no dia seguinte.
- Câmera: olhar à frente, sobe quando um prédio tapa o Caio, pontilhado perto da câmera, enquadramento de briga.
- Combate: vez de atacar (2 por vez; os outros cercam), bote do corredor, investida do casca-grossa com aviso no chão,
  crosta frontal, anel de alvo, brilho no acerto.
- Animações: a biblioteca UAL gravada estava parada em pose T; agora Idle/Walk/Run do GLB + ações por chaves originais.
- Testes 656/0. Não medido no celular. Detalhes em `RELATORIO_LAB.md`.

## 2026-12-10 — Combate inspirado nos RPGs famosos
- Estudo: `docs/estudo_combate_rpg.md`. Ajustes: `data/config/combat.json`.
- Fila de toque, esquiva cancela golpe, esquiva perfeita + contra-ataque, golpe de investida, postura com golpe de
  misericórdia, sequência (+dano), CHUTE (recarga), ADRENALINA (supremo), animação de chute, correção do avanço que trocava
  o Soco pela Esquiva. Testes 690/0. Sensação no celular não testada. Detalhes em `RELATORIO_LAB.md`.

## 2026-12-30 — Abertura realista e completa (branch `abertura-realista`)
- Personagens humanos (MakeHuman CC0), animações CC0 refeitas, texturas semi-realistas, rua e Mercado reconstruídos com luz pré-calculada.
- Cena inicial, tutorial, papéis, porta, lanterna, emboscada, defesa em 3 ondas. Testes 690/0 + história completa. Não medido no celular.

## 2026-12-30 — Crash em combate (0.2.1)
- Mochila corrompida na morte corrigida; peças da missão protegidas; vídeo 335→105 MB; `CaixaPreta` e modo seguro. Causa do fechamento no A14 ainda não confirmada.
