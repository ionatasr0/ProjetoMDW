# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-06 (LAB 03 — Orion) · **Branch:** `ccr-8cc94732-wp5bxw` · **Parada:** LAB 03 concluído (regra de parada).

## 1. O que foi implementado

**Cérebro local do Orion** (`scripts/orion/orion_brain.gd`, RefCounted, sem internet):
- Análise de itens, máquinas e alvos do mundo (`data/knowledge/scan_targets.json`, 7 novos): na primeira vez registra a
  descoberta e dá fragmentos da área; alvo com documento lê o documento. Cada análise gasta 4% de bateria.
- Humor → expressão da tela (repouso, feliz, curioso, preocupado, alerta, confuso, processando, triste).
- Falas por regras com intervalo mínimo (`orion_lines.json`, 7 gatilhos novos) e checagem a cada 3 s (não a cada quadro):
  bateria baixa, saúde, sede, fome, noite, ocioso.
- Dicas progressivas de enigmas; depois da última, só encorajamento (nunca a resposta). Menos dicas = mais conhecimento.
- Comunicação (`ask`): ambiente, missão, bateria. **Gancho de IA opcional** (`responder: Callable`) — se vazio, usa o local.
- Monitoramento ambiental e de riscos (`environment_report`). Estado (bateria, humor, dicas) salvo em `Game.orion`.

**No mundo** (`scripts/orion/orion_controller.gd`, `scannable.gd`):
- 13 alvos na cena de teste: as 5 caixas (item), o gerador (máquina), carro, placa, trepadeira, poste, calçada,
  quadro de força e um **caderno na marquise que só o Orion alcança**.
- Botão **ANALISAR** (tecla Q): o Orion voa até o alvo, mostra "processando" e fala a análise + risco.
- **Controle direto** (botão PILOTAR / tecla G): joystick e câmera passam para o Orion; SUBIR/DESCER;
  desliza nas paredes (raio de colisão); limite de sinal de 20 m; gasta 1,2%/s de bateria e devolve o controle a 0%.

**Interface** (estética âmbar própria, desenhada por código):
- **Tablet** (`scripts/ui/orion_tablet.gd`, botão Orion/Conhecimento ou Tab): Missões, **Conhecimento** (árvore por área com
  linhas de requisito e botão Estudar), Descobertas, Documentos, Receitas, **Mapa** (jogador, Orion, objetivo, alvos
  analisados/não analisados), Orion (estado, monitoramento, perguntas). Pausa o jogo enquanto aberto.
- **Enigmas** (`scripts/ui/puzzle_panel.gd`): circuito (toque gira as peças, energia acende), material e teclado, com
  "Dica do Orion".

**Missão ampliada** (`missao_mercado.gd`):
- Antes de dar partida no gerador: enigma **isolante_gerador** (fios descascados → borracha).
- Depois do gerador: novo enigma **circuito_postes** no quadro ao lado do painel acende os postes da rua.
- O caderno da marquise (`caderno_eletricista`) conta como ligar o quadro e dá uma pista da história.

## 2. Testado de verdade

- `timeout 400 godot --headless --path . res://tests/test_runner.tscn -- --no-smoke` → **442 passaram, 0 falharam**
  (antes: 370). Novas suítes: `test_orion_brain` (análise, bateria, dicas, recompensa, falas, gancho de IA, save) e
  `test_orion_cena` (análise na cena, tablet em todas as abas, estudar pela árvore, pilotar até a marquise e ler o caderno,
  limite de sinal, teclado com dica). `test_missao_mercado` agora passa pelo isolante e pelo circuito dos postes.
- Capturas reais (Xvfb, GL Compatibility/llvmpipe) em `docs/screenshots/lab03_*.png`: HUD com análise do carro,
  tablet (conhecimento, descobertas, mapa) e enigma de circuito com dica.

## 3. Não testado

- **Desempenho no Galaxy M34**: não medido. O FPS das capturas (≈12) é renderização por CPU — não vale.
- Controle direto **sem captura de tela** (testado só pela lógica); toque real nos botões SUBIR/DESCER não testado em celular.
- Leitura do texto do tablet em tela pequena de celular.

## 4. Erros / limitações conhecidos

- Caderno da marquise é uma caixa simples (TEMPORÁRIO, no `ASSET_MANIFEST.md`).
- Falas "ocioso" do `orion_lines.json` citam um lugar real (Lagoa Mundaú) — conferir com a regra da cidade fictícia.
- O tablet pausa o jogo inteiro (inclusive o relógio): decisão de projeto, pode mudar.
- Triângulo escuro grande à esquerda do HUD (indicador de objetivo fora da tela, anterior a este LAB) — rever no polimento.

## 5. Compilação / APK

Push dispara o workflow `APK de desenvolvimento` (dois APKs). Resultado não conferido no momento deste relatório.

## 6. Próxima ação concreta

1. Instalar o APK no M34: testar ANALISAR, PILOTAR (subir até o caderno), o tablet e os dois enigmas; anotar FPS.
2. Ajustar tamanho dos botões/texto do tablet conforme o celular.
3. Só com ordem do proprietário: **LAB 04 — Combate**.
