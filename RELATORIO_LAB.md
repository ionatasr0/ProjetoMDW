# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-06 (pós-LAB 03: estilo, Caio humanizado e nova primeira missão) · **Branch:** `ccr-8cc94732-wp5bxw`
**Parada:** pedido do proprietário concluído; limite de contexto próximo. Builds com `[skip ci]` (proprietário pediu sem APK por enquanto).

## 1. O que foi implementado

**Estilo / cidade abandonada**
- `shaders/baked_lit.gdshader`: desgaste por tipo de superfície com máscara sem emenda (`assets/materials/decay_mask.png`):
  asfalto rachado com buracos, bordas quebradas e mato; faixa apagada; calçada com pedras arrancadas e musgo; paredes com
  escorrido, sujeira na base e reboco caído mostrando tijolo; telhado com musgo e telhas faltando. Luz "pintada" (sombra fria, luz quente).
- Cor de cinema no `Environment` (fílmico, brilho, contraste). Poças d'água só dentro dos buracos (`shaders/puddle.gdshader`).
- Calçada de paralelepípedos e ferrugem repintadas por script (`tools/textures/repaint_texturas.py`).
- Entulho original (17 peças, `assets/models/props/entulho.glb`, `tools/godot/build_entulho.gd`) espalhado com MultiMesh
  (`scripts/world/debris_scatter.gd`): ~560 peças na rua + montes de escombros nas fachadas; determinístico; longe dos objetivos.
- Sombreamento estilizado (`shaders/stylized_lit.gdshader`, `scripts/world/stylize.gd`) no Caio, Orion e objetos.
- HUD: painéis com sombra e borda, barras em cápsula com número dentro, hotbar arredondada, lista da missão limitada a 5 linhas,
  avisos sem cobrir as barras, botões do Orion reposicionados.

**Caio v2 (humanizado)** — `tools/godot/build_caio.gd` gera um corpo novo sobre o esqueleto e as animações do Caio v1
(`tools/godot/base/caio_base.glb`): tronco e membros com pesos suaves nas juntas, mãos com polegar, rosto (olhos, sobrancelhas,
nariz, boca, orelhas, queixo), cabelo cacheado curto, faixa preta fina, moletom escuro aberto com camiseta bege, mochila ocre, jeans e tênis.

**Nova primeira missão: "Entrar no Mercado Público"** (`lab_mercado`, mesmo id):
1. Encontrar o robô perdido (sem bateria — o Caio leva o Orion nas costas).
2. Achar um pé de cabra (item novo `pe_de_cabra`).
3. Forçar a porta emperrada → entra no **interior do Mercado Público** (`assets/models/interiores/mercado_interior.glb`,
   `tools/godot/build_mercado_interior.gd`: ladrilho hidráulico, barrado azul, reboco caído, colunas, bancas, prateleira, caixotes,
   viga caída, tomada; colisões `-colonly`; entulho próprio). Entrar/sair pela porta (câmera pula junto).
4. Coletar componentes (2 dentro, 3 fora) → 5. reparar e ligar o gerador (enigma do isolante) →
6. **ligar o Orion na tomada** (carrega e acorda) → 7. Orion analisa o quadro de força → 8. luzes acesas →
9. **escolher o lugar do assentamento** (janela de escolha; só o Mercado Público disponível por ora) → assentamento criado.
Quadro dos postes (circuito) continua como opcional.

## 2. Testado de verdade
- `timeout 500 godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` → **457 passaram, 0 falharam**
  (`test_missao_mercado` reescrito para o fluxo novo, `test_abandono_visual` novo).
- Capturas reais (Xvfb, GL Compatibility/llvmpipe): `docs/screenshots/estilo_*`, `caio_v2*.png`, `mercado_interior.png`.

## 3. Não testado
- Renderer Mobile/Vulkan com os shaders novos (a captura via lavapipe foi interrompida).
- Desempenho no Galaxy M34 (nenhum APK gerado nesta sessão, a pedido).
- Toque real nos botões novos no celular.

## 4. Erros / limitações conhecidos
- Colunas do interior saíram claras (deviam ser ferro verde) — revisar cor/luz.
- Interior sem iluminação própria assada (usa o sol + 3 luzes pontuais quando a energia volta).
- Os GLBs gerados no Godot renomeiam ossos (`upper_arm_L`); nenhum código depende dos nomes.
- Se `build_cena_teste.py` (Blender) for rodado de novo, rodar `tools/textures/repaint_texturas.py` depois.
- Falas "ocioso" do Orion citam lugar real (Lagoa Mundaú) — decidir com o proprietário.

## 5. Compilação / APK
Commits com `[skip ci]`: nenhum APK gerado (pedido do proprietário). Último APK: LAB 03 (sucesso).

## 6. Próxima ação concreta
1. Proprietário decide quando gerar APK de novo para testar no M34.
2. Ajustar cor das colunas e iluminação do interior.
3. Próximos passos pedidos: inimigos, armas, itens e construção (LAB 04 Combate / LAB 05 Fabricação) — só com ordem.
