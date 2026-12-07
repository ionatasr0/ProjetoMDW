# RELATÓRIO — Visual no estilo da referência, v1 (2026-12-07)

Referência: `assets/concept/referencia_hud_rua.png`. Decisões do proprietário: Orion continua flutuante; nomes reais
(Ilhéus) só quando a região existir.

## Implementado
- Câmera como a referência: giro -45° (corrigido a pedido: estava espelhada), FOV 52°, inclinação 21°, distância 12 m, mira a 1,8 m, far 140 m (`camera_rig.gd`).
- Céu tropical procedural e névoa azulada leve (`cena_teste.gd`).
- `tools/godot/build_horizonte.gd` → `horizonte.glb`: rua continuando para leste e oeste com calçadas e faixa amarela,
  fileiras de casarões de 1–2 andares com telhado de barro, janelas, ar-condicionado, trepadeiras, quarteirões ao fundo,
  torre de igreja fictícia, postes, coqueiros, praia e mar. 2 malhas em vertex color, sem sombra, sem colisão.
- `ItemIcons`: ícone vetorial para todos os 94 itens (hotbar e inventário).
- Botões redondos com ícone (usar, correr, esquiva, ataque mostra a arma equipada) e novo botão CURAR com contador.
- (Bloco anterior, mesmo dia: inventário clicável, menu inicial com lobby.)

## Testado de verdade
- Suíte headless: **527 passaram, 0 falharam** (inclui: todo item tem ícone; CURAR usa a bandagem).
- Screenshot real Xvfb/Mesa: `docs/screenshots/visual_referencia_v1.png`.

## Não testado
- Desempenho no M34 da câmera mais aberta + horizonte (mais coisa na tela). O FPS do Xvfb (8–10) é software, não vale.
- Vulkan/Mobile. Toque real dos novos botões.

## Erros / limitações conhecidas
- Diferenças que ainda faltam para a referência: personagens/Orion mais detalhados, carro enferrujado, barreiras e cones na rua,
  placas verdes de direção, retrato pintado, minimapa com ruas, inimigos/arma de fogo no HUD com munição.
- Casarões do fundo são caixas com cor (sem textura pintada) — bons de longe, simples de perto.
- Com o giro novo, coqueiros/objetos do lado sul podem ficar entre a câmera e o jogador (o pontilhado foi feito para o giro antigo; conferir).
- Ainda há borda: andando muito para o sul dá para ver o mar perto.
- Pendências antigas: colunas claras do interior, pontos de desmanche não somem, inimigos sem navmesh, "Lagoa Mundaú".

## Compilação / APK
- Sem APK (`[skip ci]`).

## Próxima ação (aguarda ordem)
- Visual v2: props de rua da referência (carro enferrujado, barreiras, cones, placas), personagens mais detalhados,
  depois combate/desempenho/personagem. Um APK seria bom para medir o FPS real com a câmera nova.
