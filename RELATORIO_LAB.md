# RELATÓRIO — Bloco "Inventário clicável + Menu de início" (2026-12-07)

## Implementado
- `scripts/ui/inventory_panel.gd` (`InventoryPanel`): grade tocável da mochila (cor do item, quantidade, barra de durabilidade),
  linha de equipamentos (toque = desequipar), painel de detalhes com Usar / Equipar / Desmontar / Descartar 1.
  Aberto por `hud.open_window("inventario")` (substitui a lista de texto antiga).
- `scenes/menus/menu_inicial.tscn` + `scripts/menus/menu_inicial.gd` (`MenuInicial`) — **nova cena principal**:
  vinheta IN LABS, lobby 3D (Caio, Orion flutuando, fogueira com luz tremulando, entulho, câmera girando),
  Continuar (desativado sem save) / Novo jogo (lista as dificuldades do DB) / Configurações (FPS 30-60, escala 3D, volume) / Créditos / Sair.
- Referência visual nova do proprietário salva em `assets/concept/referencia_hud_rua.png`.

## Testado de verdade
- Suíte headless: **525 passaram, 0 falharam** (novo `test_inventario_menu`: abrir, selecionar, usar água, equipar cano, descartar, fechar; menu com 5 botões e dificuldades).
- Screenshot real (Xvfb/Mesa) do menu com lobby.

## Não testado
- Inventário e menu no celular (toque real, tamanho dos botões no M34). Vulkan/Mobile. Desempenho.
- Screenshot do painel de inventário (só teste lógico).

## Erros / limitações conhecidas
- Pé de cabra não é equipável (é ferramenta da porta; o combate já o usa como arma improvisada da mochila).
- Ícones dos itens ainda são blocos de cor (sem ícones desenhados).
- Pendências anteriores: colunas internas claras, triângulo preto à esquerda do HUD, pontos de desmanche não somem, inimigos sem navmesh, "Lagoa Mundaú" nas falas.

## Compilação / APK
- Sem APK (commit com `[skip ci]`).

## Próxima ação (aguarda ordem)
- Proprietário pediu: **deixar o jogo como a referência `referencia_hud_rua.png`** (rua colonial com prédios de 2 andares,
  telhado de barro, trepadeiras, asfalto rachado com faixa amarela, placas verdes, carro enferrujado, barreiras, cones; HUD com
  retrato + barras de vida/energia/sede/radiação, botões laterais Inventário/Construção/Civilização/Pesquisa/Orion, minimapa
  redondo com cidade e hora, painel de missão, hotbar com ícones e barra de durabilidade, botões de mira/arma/correr/granada/kit).
- Conflitos a decidir: na referência o Orion tem **rodas** (regra atual: sem rodas, flutuando) e o prédio usa nome e brasão reais.
- Depois: combate, desempenho, personagem, assets (bloco já pedido).
