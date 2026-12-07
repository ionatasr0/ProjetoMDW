# Operação Astra — expedição costeira

**Versão jogável** `9f2d5de07b085345c1b9f45e02058f3f8856765b` em `labs/astra-world-expansion`. Godot 4.6.2-stable e GDScript. A base oficial identificada na auditoria foi `0fbd7026ff95168d4f7deddcddb162ecfb949fad`, da branch `ccr-8cc94732-wp5bxw`. A branch padrão apontava para `f6535832`. Os pushes desta operação tiveram como destino exclusivo a ref da Astra.

## Como jogar pelo celular

No menu, abra **Expedição costeira · Astra → Expedição · Ilhéus e Maceió**. Caio começa no cais de Ilhéus. Ao entrar na rua transversal e contornar os prédios, a travessa de serviço liga os dois lados do quarteirão. Chegue à bancada coberta e toque em **Usar** para ler a folha de turno ou em **Analisar** para o Orion examiná-la. O tablet, na aba **Mapa**, passa a indicar a reserva. O símbolo vazado identifica uma reserva já recolhida.

Na Travessa das Balanças, atravesse a abertura da cerca em frente ao depósito e use a porta. Há um rádio recuperável lá dentro. O jogo aceita salvar e carregar no interior. A saída leva ao mesmo endereço. O embarque na orla permite chegar a Maceió, e a estrada transversal abre o outro setor de cada cidade. No modo de expedição, fale com a engenheira de campo no edifício leste para liberar a perua e o aeródromo. **Pista de testes · veículos** tem um slot próprio e libera a condução desde o início.

## Ruas e locais de exploração

| Setor | Rua de serviço | Pista e destino |
|---|---|---|
| Cais do Cacau, Ilhéus | Travessa das Balanças | O livro da balança leva à reserva de pesagem. O depósito permite investigar e recolher o rádio. |
| Orla da Lagoa, Maceió | Rua da Viação | A escala de serviço indica o armário da equipe do terminal. |
| Estrada do Cacau, Ilhéus | Caminho da Secagem | A folha da última safra localiza madeira e sementes. A escola rural conserva um arquivo. |
| Campus da Lagoa, Maceió | Alameda dos Laboratórios | O caderno do plantão indica material médico. O arquivo, o hospital escola e a enfermaria integram a exploração. |

Cada travessa tem aproximadamente 50 m entre os cruzamentos, calçada lateral, portões de carga, trecho de cerca danificado, cones, barreira, perua imobilizada, entulho e uma estação de leitura. O desenho deixa passagem pela faixa central. O lote do depósito reutiliza as fachadas coloniais, a vegetação, os lightmaps e o interior mobiliado do acervo. A câmera gira suavemente ao entrar na rua estreita.

## Sistemas integrados

- **Fundação.** O menu mantém o acesso à campanha e acrescenta a expedição. Caio, câmera, joystick, animações, HUD, combate, inventário, painel de fabricação, tablet e Orion vêm da base oficial.
- **Exploração e itens.** O roteiro de cada rua usa documentos e alvos de análise da base de dados. A descoberta entra no conhecimento, no mapa e no salvamento. O saque desconta somente o que cabe na mochila. O descarte conserva quantidade e durabilidade. Objetos físicos adormecem após estabilizar. Há modelos próprios para itens específicos e representações compartilhadas por categoria.
- **Equipe e tecnologias.** A análise do painel com Orion e um circuito recuperado no arquivo permitem reconstruir o emissor. Plasma atinge um alvo visível. O pulso interrompe drones próximos e consome carga do companheiro. As armas de fogo da expedição contam disparos e requerem recarga. As patrulhas guardam munição restante e mortes por setor.
- **Transporte.** A perua tem direção, marcha à ré, colisões, entrada e saída, porta-malas, carga, desgaste e manutenção. O corredor aéreo tem duas pistas, aceleração, curva, subida, redução, pouso e desembarque no distrito correspondente.
- **Reconstrução e ameaças.** As duas centrais recebem baterias recuperadas. A bancada funciona com energia e a sinalização muda no mundo. Um drone transporta água de uma reserva finita até a base. A comunidade usa população, estoques, instalações e indicadores do sistema de assentamentos. Há atendimento de uma sobrevivente, escambo, pesquisa e consumo de sucata por turno, fauna fictícia, tempestade com interrupção, neblina e anomalia com exposição ambiental.

## Arquitetura e custo de execução

A cena `scenes/astra/expedition.tscn` estende a fundação jogável. A sessão persiste em `Game.world`, com dados regionais em `Game.region_state` e os slots `astra` e `astra_pista`. O depósito instancia o interior sob demanda, inclusive ao restaurar uma posição interna. O corredor aéreo troca de cena pelo `SceneRouter`. Cada distrito carrega sua malha e suas colisões. A geometria estática foi agrupada por edifício ou conjunto, com LOD de importação, reutilização de malhas e MultiMesh para entulho. A atualização de contexto ocorre a cada 0,15 s. O cálculo dos estoques distantes usa turnos discretos.

O gerador de arte e colisões está em `tools/astra/build_coast.py`. Os modelos autorais e as dependências de autoria constam em `ASSET_MANIFEST.md`. O diff completo da versão jogável lista os 102 arquivos adicionados ou modificados, inclusive os GLBs, parâmetros de importação, cenas, código, material de teste e capturas. [Arquivos modificados](https://github.com/ionatasr0/ProjetoMDW/compare/0fbd7026ff95168d4f7deddcddb162ecfb949fad...9f2d5de07b085345c1b9f45e02058f3f8856765b)

## Validação

| Execução local | Resultado |
|---|---|
| Godot 4.6.2, suíte herdada na origem | 564 passaram, 0 falharam |
| Godot 4.6.2, suíte herdada na versão jogável | 564 passaram, 0 falharam. A asserção do menu passou a esperar também a opção Astra. |
| Suíte de integração Astra, diretório de dados limpo | 74 passaram, 0 falharam |
| Abertura pela cena principal, Xvfb e Mesa Compatibility | Menu renderizado e processo encerrado |
| APK local de depuração | Exportado. Pacote `com.inlabs.mdw.astra`, ARM64, versão `0.2.0-astra`. Assinatura v2/v3 verificada por `apksigner`. |

A suíte Astra abre a expedição pelo botão do menu. Verifica movimento, animação, colisões de piso, parede, vão de porta e veículo, alinhamento da câmera, coleta, escaneamento, limite de peso, descoberta de reserva, descarte, persistência de estoque e salvamento no interior. Também verifica duas cidades, troca terrestre para o campus, entrega do robô, atendimento, construção, habilitação e condução da perua, porta-malas, consumo de energia, pulso, plasma, recarga e voo até a pista de destino.

A suíte herdada roda com `--no-smoke`, como previsto pelo projeto, porque o smoke antigo depende da cena ausente `game_world.tscn`. O teste de corrupção gera intencionalmente um aviso de recuperação por backup. A suíte herdada também relata instâncias ObjectDB remanescentes ao encerrar.

```bash
godot --headless --path . --import
timeout 300 godot --headless --path . res://tests/test_runner.tscn -- --no-smoke
XDG_DATA_HOME="$(mktemp -d)" timeout 180 godot --headless --fixed-fps 60 --path . res://tests/astra_runner.tscn
```

## Capturas reais e desempenho medido

As imagens abaixo são quadros do jogo em Xvfb, OpenGL Compatibility e Mesa llvmpipe, a 1280 × 720. O coletor espera 30 quadros e registra os 60 seguintes. A tabela mostra a mediana e o percentil 95 do intervalo entre quadros, com a configuração padrão de escala 3D de 0,75. Os tempos incluem renderização e agendamento no computador Cloud.

| Cena capturada | Mediana | P95 |
|---|---:|---:|
| Travessa das Balanças | 119,5 ms | 170,3 ms |
| Interior do depósito | 64,7 ms | 74,0 ms |
| Campus de Maceió | 77,6 ms | 87,2 ms |
| Corredor aéreo | 36,7 ms | 55,0 ms |

![Travessa das Balanças em Ilhéus](docs/screenshots/astra_travessa_ilheus.png)

![Interior do depósito da pesagem](docs/screenshots/astra_deposito_ilheus.png)

![Campus da Lagoa em Maceió](docs/screenshots/astra_campus_maceio.png)

![Voo entre os aeródromos](docs/screenshots/astra_voo_costeiro.png)

## Build Android

O GitHub Actions concluiu a execução 13 sobre o commit jogável `9f2d5de07b085345c1b9f45e02058f3f8856765b` e publicou os APKs de desenvolvimento Compatibility e Mobile/Vulkan e os logs. O APK Compatibility disponibilizado diretamente ao proprietário foi exportado localmente desse mesmo código e teve sua assinatura Android verificada. O armazenamento de artefatos recusou a transferência de volta para esta máquina, o que impediu a comparação dos binários locais com os do CI. [Execução 13](https://github.com/ionatasr0/ProjetoMDW/actions/runs/47907211128) · [APKs](https://github.com/ionatasr0/ProjetoMDW/actions/runs/47907211128/artifacts/16098387921) · [Logs](https://github.com/ionatasr0/ProjetoMDW/actions/runs/47907211128/artifacts/16097629395)

## Limitações e continuidade

- Os quatro setores e o corredor aéreo são geografias condensadas. A expansão urbana contínua, viadutos, redes de bairros e fachadas, pavimentações e interiores mais variados continuam pendentes. O percurso da pista é simplificado e reinicia em saídas da área operacional.
- A perua e o avião leve são os veículos jogáveis. As demais classes terrestres e o helicóptero, ordens táticas completas para companheiros humanos, alianças, guerras e frotas autônomas continuam em aberto. O consórcio simula um estoque finito, pesquisa e confiança local. Há um robô de transporte funcional.
- Há silhuetas compartilhadas entre categorias de itens, prédios com a mesma planta e um modelo humano reutilizado para NPCs. O couraçado ainda precisa de animação corporal própria. A simulação e os assets da expedição permanecem experimentais.
- A primeira captura da aeronave registrou, no encerramento do processo gráfico, duas texturas OpenGL de 5.460 bytes remanescentes cada. A medição de uma sessão longa e a investigação do ciclo de vida desses recursos continuam pendentes.
- Instalação em Android, retomada após suspensão, multitoque, vibração, consumo, temperatura, uso prolongado de memória e FPS no Galaxy M34 5G aguardam teste físico. A suíte cobre Ilhéus costeira e Maceió costeira e interior em maior profundidade. Os oito pontos das quatro trilhas ainda precisam de uma caminhada manual completa no telefone.

Para continuar, usar a perua e percorrer os dois cruzamentos de cada setor no M34, comparar as builds Compatibility e Mobile e registrar tempos de quadro e temperatura. Em seguida, diversificar os interiores com os modelos aprovados e testar descarte, salvamento e retomada após suspensão. Para integração com Claude, revisar primeiro as travessas, os destinos de pesquisa e o teste de persistência da reserva. O isolamento de `scripts/astra` permite avaliar esses conjuntos separadamente antes de decidir sobre transporte ou campanha.
