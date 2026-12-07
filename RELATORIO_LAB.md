# RELATÓRIO — Caio v3 + animações gratuitas (CC0) (2026-12-07)

Referência: ficha do protagonista do proprietário (`assets/concept/ficha_caio.png`).

## Implementado
- Caio v3 (`build_caio.gd`): moletom marrom-carvão de zíper aberto (fita do zíper, cordões, bolsos, punhos), camiseta bege,
  calça cargo cáqui-oliva com bolsos laterais com aba, botas de couro marrom com cano e cadarço, cabelo cacheado mais volumoso,
  mochila caramelo com bolsos laterais e fivela.
- Animações **gratuitas CC0** da Universal Animation Library (Quaternius), baixadas do espelho no GitHub (licença CC0 conferida):
  `tools/godot/retarget_ual.gd` adapta para o esqueleto do Caio (delta de rotação por osso + alinhamento T-pose/A-pose, quadril
  escalado pela altura) → `assets/animations/ual_anims.res`. `CharAnims.apply()` aplica no Caio, nos inimigos humanos e no lobby.
  Run ← Jog_Fwd_Loop, Sprint ← Sprint_Loop, Walk ← Walk_Loop, Idle ← Idle_Loop, Esquiva ← Roll, Soco ← Punch_Jab,
  Dano ← Hit_Chest, Morte ← Death01.
- Esquiva toca o rolamento; ataque corpo a corpo toca o soco; inimigos corpo a corpo socam; mortes usam a animação de queda.
- `screenshot.tscn` ganhou `--hold` (captura correndo).

## Testado de verdade
- Suíte: **534 passaram, 0 falharam** (novos: Caio tem as 6 animações CC0 e a corrida tem quadros).
- Em jogo, o osso do braço muda de pose com a corrida (verificado por script); capturas `docs/screenshots/caio_v3_*.png`.

## Não testado
- Desempenho no M34; visual da corrida no celular. Rolamento/soco só vistos em código, sem captura.
- A ferramenta `preview_personagem.gd` (roda fora do jogo) mostra pose T: não aplica as animações; usar captura em jogo.

## Erros / limitações conhecidas
- Regravar `caio_base.glb` pelo exportador quebra o esqueleto (corrigido restaurando o original; anotado no CLAUDE.md).
- O exportador GLTF perdia os quadros das animações novas → por isso as animações são aplicadas em tempo de jogo.
- Rosto ainda simples perto da ficha (sobrancelha, barba rala); retarget pode ter pequenos desvios nos ombros.

## Compilação / APK
- Sem APK (`[skip ci]`).

## Próxima ação (aguarda ordem)
- Rosto do Caio mais fiel, conferir rolamento/soco em captura, APK para medir FPS.
