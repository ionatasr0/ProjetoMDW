# RELATÓRIO DE LAB — MDW

**Sessão:** 2026-12-06 · **Branch:** `ccr-8cc94732-wp5bxw` · **Motivo da parada:** item 5 da ordem concluído (regra de parada).

## Situação dos LABs

| LAB | Status |
|---|---|
| LAB 00 — Auditoria | ✅ Concluído |
| LAB 01 — Fundação | 🟢 Cena de teste jogável + pipeline de arte + APKs (falta medir no celular) |
| LAB 02–08 (camada lógica) | 🟡 Lógica e dados prontos e testados; sem mundo/UI real |
| LAB 09–10 | ⛔ Não iniciados |

## 1. O que foi implementado

**Direção de arte oficial** registrada em `CLAUDE.md` (hand-painted, colonial nordestina fictícia, quente,
vegetação, câmera isométrica média; GLB CC0/original; Orion caixa voadora sem rodas/braços/pernas).

**Pipeline de assets originais (Blender 5.3 via `bpy`, sem rede para sites de assets)**
- `tools/blender/mdw_paint.py` — 17 texturas pintadas por código (reboco, barrado azul, telha de barro, asfalto
  rachado, calçada, ferrugem, madeira pintada, folha de coqueiro, capim, trepadeira…).
- `tools/blender/build_cena_teste.py` — rua colonial: 2 prédios (1 sobrado + 1 casa térrea), 7 coqueiros, mato,
  trepadeiras, carro enferrujado, barreiras, cone, postes, entulho, colisões e marcadores → `rua_colonial.glb`.
  Luz de fim de tarde **assada no Cycles** (direta + indireta) em 4 lightmaps.
- `tools/blender/build_personagens.py` — `caio.glb` (15 ossos, Idle/Walk/Run) e `orion.glb` (caixa retrô voadora,
  malha `Tela` para o rosto, propulsor brilhante).
- Tudo registrado em `ASSET_MANIFEST.md` (novo).

**Godot**
- `scenes/test/cena_teste.tscn` (agora a cena principal) + `scripts/test_scene/cena_teste.gd`.
- Shaders: `baked_lit` (albedo × lightmap, sem luz em tempo real), `foliage` (vento + some perto da câmera),
  `blob_shadow`. Névoa leve quente no `Environment`. Sol direcional **sem** mapa de sombras (sombras estão assadas).
- `PlayerController` (movimento relativo à câmera, corrida automática com joystick no limite, botão CORRER, teclado),
  `CameraRig` (isométrica média), `OrionFollower` (segue voando, balanço, inclinação, piscar/olhar no rosto),
  `VirtualJoystick`, `PerfPanel` (FPS, ms média/pior/p99, CPU ms, draw calls, triângulos, renderer, GPU,
  escala 3D −/+ de 0.50 a 1.00, limite 30/60/livre).
- Escala 3D padrão **0.75** (`Settings.render_scale`).

**GitHub Actions** — `.github/workflows/android-dev.yml` + `export_presets.cfg`:
baixa Godot 4.6.2 + templates, usa o Android SDK pré-instalado do runner, gera chave de depuração,
importa, roda os testes e exporta **dois APKs** (arm64):
`mdw-dev-compat.apk` (Compatibility, pacote `com.inlabs.mdw.dev`) e
`mdw-dev-mobile.apk` (Mobile/Vulkan, pacote `com.inlabs.mdw.dev.vk` — os dois instalam lado a lado).

## 2. O que foi testado de verdade

- Testes headless (Godot 4.6.2, Linux): **341 passaram, 0 falharam** (13 novos na cena de teste: carregamento,
  animações no GLB, lightmap em todos os `BK_*`, colisões importadas, malha do rosto do Orion, painel presente,
  jogador no chão, anda > 2 m em 1 s com joystick simulado, corrida ativada, Orion a < 3.5 m e voando, escala 3D muda).
- Renderização real com Xvfb: GL Compatibility (Mesa llvmpipe) e **Mobile/Vulkan (lavapipe)** — imagens em
  `docs/screenshots/` (`lab01_compat_llvmpipe.png`, `lab01_mobile_vulkan_lavapipe.png`, `lab01_caio_orion_closeup.png`).
  Cena tem ~11 mil triângulos e 38–64 draw calls (lido do painel).

## 3. O que NÃO foi testado

- **FPS no Samsung Galaxy M34: não medido.** O "30 FPS" que aparece nas capturas é do container (CPU, limite de 30) e
  **não** prova a meta. Precisa rodar os APKs no aparelho.
- Toque real (multitoque, joystick + botão ao mesmo tempo) — só simulado no teste.
- Instalação dos APKs no aparelho.

## 4. Erros e limitações

- Arte "provisório v0": personagens sem textura pintada (cores por material), animações simples por chaves,
  prédios sem ornamentos curvos. Está bem abaixo da qualidade das artes de referência — é base de pipeline e desempenho.
- Sites de assets CC0 bloqueados no ambiente → nenhum asset CC0 externo usado; tudo original.
- `test_world_smoke` antigo segue desativado (depende de `game_world.tscn`).

## 5. Estado da compilação / APK

- Scripts compilam sem erro (Godot 4.6.2, local e no CI).
- **GitHub Actions — sucesso** (execuções 1 e 2 do workflow "APK de desenvolvimento" na branch `ccr-8cc94732-wp5bxw`):
  importação ✅, testes 341/0 ✅, exportação Compatibility ✅, exportação Mobile ✅, assinatura de depuração (apksigner 35) ✅.
- Artefato **`mdw-dev-apks-2`** (~74 MB zip) com `mdw-dev-compat.apk` (~37 MB) e `mdw-dev-mobile.apk` (~37 MB).
- Conferido no CI, dentro dos APKs: Compatibility → `rendering_method = gl_compatibility`;
  Mobile → `rendering_method = mobile` + `android.hardware.vulkan.level/version` no manifesto.
- Não consegui baixar o artefato no container (armazenamento do GitHub bloqueado pelo proxy) — conferência feita no próprio CI.
- Somente arm64-v8a; APKs de **depuração** (não servem para loja).

## 6. Próxima ação concreta

1. Baixar o artefato `mdw-dev-apks-N` da aba **Actions** do GitHub, instalar os dois APKs no Galaxy M34.
2. Anotar no painel: FPS e ms (média/pior) em escala 0.75 e 1.0, em cada renderer, parado e correndo pela rua.
3. Com esses números: escolher o renderer padrão e o próximo passo de arte (v1) — aguardando ordem do proprietário.
