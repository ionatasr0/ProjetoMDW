# RELATÓRIO — Visual no estilo da referência, v2 (2026-12-07)

## Implementado
- Inimigos com estética própria (mesmo esqueleto e animações, peças e desgaste por variante — `build_caio.gd`):
  - Silente: pele cinza com veias, agregados minerais no pescoço/ombros, tiras rasgadas, sujeira e sangue seco.
  - Corredor (novo GLB): camisa vermelha rasgada, pele pálida.
  - Casca-grossa (novo GLB): crostas minerais facetadas cinza-azuladas no peito, ombros, antebraços e cabeça.
  - Saqueador: colete tático com bolsos, cinto e coldre, pano vermelho no rosto, joelheiras, coturno.
  - Infectados ganham olhos emissivos presos ao osso da cabeça (cor do `eyes` em `enemies.json`).
- Peças de rua da referência (`props/rua.glb`): barreira New Jersey com faixas amarelas/pretas desbotadas (com colisão),
  cones de trânsito e placa verde de direção com textos fictícios (Centro, Porto, Mercado Público).
- Ferramenta de revisão `tools/godot/preview_inimigos.tscn`.

## Testado de verdade
- Suíte headless: **527 passaram, 0 falharam**.
- Capturas reais (Xvfb): `docs/screenshots/visual_referencia_v2.png`, `docs/screenshots/inimigos_v2.png`.

## Não testado
- Desempenho no M34 (inimigos com mais vértices: 3,6 mil–5,6 mil; olhos com glow). Vulkan/Mobile.
- Inimigos animados dentro da rua (a captura de revisão é parada, em pose de repouso).

## Erros / limitações conhecidas
- Fundo da captura de revisão dos inimigos sai branco (só a ferramenta; o jogo usa o céu).
- Coqueiro do primeiro plano à direita pode tampar um pedaço da tela (como na referência, mas vale ajustar).
- Placa verde fica pequena ao fundo no ponto inicial.
- Ainda falta da referência: retrato pintado, minimapa com ruas, mais detalhe no Caio e no Orion.

## Compilação / APK
- Sem APK (`[skip ci]`).

## Próxima ação (aguarda ordem)
- Caio e Orion mais detalhados, retrato pintado, minimapa com ruas; combate e desempenho (APK para medir).
