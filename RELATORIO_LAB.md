# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-06 (LAB 01b) · **Branch:** `ccr-8cc94732-wp5bxw` · **Parada:** item 4 concluído (regra de parada).

## Ponto de partida (medido pelo proprietário no Galaxy M34)
Cena de teste anterior: **30 FPS, CPU 11,5 ms, 68 draw calls** (dado do proprietário, não medido por mim).

## 1. O que foi implementado

**Câmera** (`scripts/player/camera_rig.gd`): FOV 40°, inclinação 40°, giro 45° (rua em diagonal, fachadas visíveis),
distância 13,5 m (jogador ≈ 1/6,5 da altura em 720p, medido na captura), zoom por pinça / roda / gesto com limites
8–22 m, seguimento e zoom com amortecimento exponencial.
**Janela de visão**: `shaders/see_through.gdshaderinc` — tudo que estiver entre a câmera e o jogador (telhados,
troncos, copas, carro) vira pontilhado semitransparente num círculo em volta dele (funciona com malhas combinadas).
Copas a < 12 m da câmera somem em pontilhado (nunca cobrem a tela). O chão nunca some.

**Polimento**: folhas/capim/trepadeira com alfa suavizado na textura + correção de alfa por nível de mip no shader
(menos serrilhado e listras); folíolos maiores; grama quente e menos saturada; faixa de terra seca nas bordas e
manchas no capim; calçada com pedras de 25 cm e 5 tons; sombra-mancha mais suave (Caio, Orion, caixas, gerador).
Lightmaps re-assados.

**HUD** (`scripts/ui/hud.gd`, estética própria): retrato 3D do Caio (renderizado 1 vez), nível, barras de saúde,
energia, sede e contaminação (dados reais do `Survival`), menu lateral (Inventário, Fabricar, Assentamento,
Conhecimento, Orion — janelas com dados reais/resumos), região fictícia "Vila do Trapiche" + relógio, minimapa
circular (gira com a câmera, marca o próximo objetivo), lista da missão (coletas agrupadas), hotbar de 7 espaços
(inventário real), botões USAR (contextual) e CORRER, **FPS + ms sempre visíveis no topo** (toque abre o painel
completo com escala 3D), avisos e balão de fala do Orion, botões Salvar/Carregar.

**Missão "Reativar o Mercado Público"** (`data/quests/quests.json` → `lab_mercado`, `data/config/machines.json` →
`gerador_mercado`, `scripts/test_scene/missao_mercado.gd`), usando QuestSystem, Inventory, MachineRepair, Game e SaveManager:
1. Encontrar o Orion (desligado e tombado perto do carro) → USAR religa e ele passa a seguir.
2. Coletar 5 componentes em caixas pela rua (vela, 2 fios de cobre, combustível, chave inglesa).
3. Orion voa até o painel elétrico do mercado, mostra o rosto "processando" e diagnostica (exige as peças antes).
4. Reparar o gerador (instala peças, exige chave inglesa).
5. Luzes do mercado e dos postes acendem (+ luz pontual quente) → missão concluída.
Salvar grava inventário, missão, flags, máquinas, caixas coletadas e posição; Carregar recarrega a cena nesse estado.

**Arte nova (original, Blender)**: placa "MERCADO PÚBLICO — Vila do Trapiche · 1931", luzes das portas e postes,
`gerador.glb`, `painel_eletrico.glb`, `caixa_item.glb` (`tools/blender/build_props_missao.py`). Registrado no `ASSET_MANIFEST.md`.

## 2. O que foi testado de verdade
- Testes headless: **370 passaram, 0 falharam** (local e no GitHub Actions). Novos: câmera 45°/zoom limitado/HUD;
  missão de ponta a ponta (religar Orion, painel recusa sem peças, coleta, diagnóstico, reparo, luzes, conclusão) e
  **salvar no meio → concluir → carregar → estado do save restaurado** (Orion ativo, inventário, progresso, caixas sumidas, gerador quebrado).
- Capturas reais (Xvfb): `docs/screenshots/lab01b_hud_compat.png`, `lab01b_mercado_luzes.png`.

## 3. O que NÃO foi testado
- **FPS no M34 desta versão: não medido.** Mudanças com custo: HUD (Controls desenhados), 1 luz pontual (só após o
  reparo), shader de janela de visão (mais contas por pixel no cenário e nas folhas), retrato 3D (só 1 quadro).
  A meta de 30 FPS precisa ser conferida no aparelho.
- Pinça com dois dedos reais (só a lógica; sem tela de toque aqui). Joystick + botão ao mesmo tempo no aparelho.
- Os 24/9 FPS das capturas são renderização por CPU — não valem.

## 4. Erros e limitações
- Arte segue "provisório v0" (personagem sem textura pintada, prédios simples).
- Janela de visão é um círculo fixo em volta do jogador (não detecta objeto a objeto).
- Janelas do menu lateral são resumos; fabricação/assentamento completos ainda não existem.
- O relógio do jogo avança, mas a luz é fixa (assada às ~16 h).

## 5. Compilação / APK
GitHub Actions **sucesso**: artefato **`mdw-dev-apks-3`** com `mdw-dev-compat.apk` e `mdw-dev-mobile.apk`
(renderers conferidos dentro dos APKs). FPS aparece sempre no topo da tela.

## 6. Próxima ação concreta
1. Instalar `mdw-dev-apks-3` no M34 e anotar FPS/ms (topo da tela) parado, correndo e com as luzes acesas, nos 2 renderers.
2. Se cair abaixo de 30: desligar a janela de visão nas folhas, baixar a escala para 0.65 ou trocar a luz pontual por emissivo.
3. Aguardando ordem do proprietário para o próximo LAB.
