# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-07 · **LAB 05 — Fabricação** (ordem do proprietário; LAB 04 Combate ainda não feito)
**Branch:** `ccr-8cc94732-wp5bxw` · **Parada:** LAB 05 concluído. Commit com `[skip ci]` (proprietário pediu sem APK por enquanto).

## 1. O que foi implementado

| Item do LAB 05 | Implementação |
|---|---|
| Receitas | 40 receitas (já existiam) agora jogáveis pela tela de fabricação; receitas travadas aparecem com o que falta |
| Bancadas | Oficina e bancada de eletrônica **montadas no Mercado Público** (estruturas do assentamento); mesa quebrada vira bancada; modelos originais `assets/models/props/bancadas.glb` (`tools/godot/build_bancadas.gd`) |
| Reparação | Aba Reparar: equipamentos (durabilidade, custo) e estado das máquinas |
| Projetos | `data/recipes/blueprints.json` (4 projetos); receitas avançadas exigem o projeto (`Game.has_blueprint`); achados no mundo ou por pesquisa |
| Pesquisa | `scripts/crafting/research.gd` + `data/config/research.json` (6 pesquisas): gasta material, anda com o **tempo do jogo**, dá fragmentos, ensina conhecimento e/ou destrava projeto; salva no meio |

- **Tela de fabricação** `scripts/ui/crafting_panel.gd`: abas Fabricar (categorias, tenho/preciso, requisitos, tempo de fabricação),
  Desmontar, Reparar, Pesquisa (barra de progresso) e Projetos. Botão **Fabricar** do HUD abre "à mão"; cada bancada abre a sua estação.
- **Achar coisas para construir**: 7 pontos de desmanche (`data/config/salvage.json`): caixotes e gaveta (pé de cabra),
  estante, **carro velho**, montes de sucata na rua. A gaveta do escritório tem o projeto da lanterna.
- **Missão nova `lab_oficina` — "Montar a oficina"** (começa ao concluir "Entrar no Mercado Público"): estudar Mecânica básica →
  juntar madeira, pregos e sucata → montar a oficina → fabricar um martelo → concluir uma pesquisa.

## 2. Testado de verdade
- Testes: **494 passaram, 0 falharam** (antes 457). Nova suíte `test_fabricacao`: missão inteira, desmanche com/sem ferramenta,
  bancada de eletrônica exige oficina, fabricação com tempo, todas as abas, pesquisa em metade/fim, uma por vez,
  pesquisa salva no meio e retomada, projetos destravando receitas, `DB.validate()` dos dados novos.
- Capturas (Xvfb): `docs/screenshots/lab05_oficina.png`, `lab05_fabricar.png`.

## 3. Não testado
- No celular (sem APK nesta fase, a pedido); toque e rolagem da tela de fabricação no M34.
- Desempenho.

## 4. Erros / limitações
- Bancada de eletrônica exige `circuitos` + item `circuito`: caminho longo no começo (proposital; pesquisa de circuitos ajuda).
- Pontos de desmanche dentro do mercado não somem depois de usados (caixotes fazem parte do GLB do interior).
- Pendências anteriores: colunas do interior claras; falas citam Lagoa Mundaú.

## 5. Compilação / APK
Sem APK (`[skip ci]`). Último APK gerado: LAB 03.

## 6. Próxima ação
Com ordem do proprietário: LAB 04 (Combate: inimigos, armas, IA) ou gerar APK para testar fabricação no M34.
