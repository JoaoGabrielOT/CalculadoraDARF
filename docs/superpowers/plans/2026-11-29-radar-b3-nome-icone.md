# Radar B3 (nome + ícone) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development ou executing-plans. Duas frentes paralelas em worktrees (`frente-icone`, `frente-nome`), arquivos disjuntos.

**Goal:** trocar o nome exibido para "Radar B3", a aba Radar para "Meu radar" e o ícone em Android, Windows e web, sem mexer em identificadores de dados/atualização.

**Spec:** `docs/superpowers/specs/2026-11-29-radar-b3-nome-icone-design.md`

## Global Constraints
- NÃO mudar: `applicationId`, nomes `CalculadoraDARF.exe/.apk`, repositório, `AppId`/`DefaultDirName`/exe do Inno, `%APPDATA%\JoaoGabrielOT\Calculadora DARF`, AUMID `JoaoGabrielOT.CalculadoraDARF`, `nomePlanilha`, pasta "Calculadora DARF - Relatórios", User-Agent, `android/main.py`.
- Nunca commitar `app/lib/nucleo/armazenamento_chave_valor.dart`, `app/test/app/telas/formularios/form_saldo_test.dart`, `app/windows/flutter/generated_*`, `google-services.json`.
- `flutter analyze` sem avisos e `flutter test` verde antes de entregar.

## Review Focus
1. Atualização por cima no Android: mesmo `applicationId` e assinatura; ícone adaptativo não pode quebrar o build (`mipmap-anydpi-v26/ic_launcher.xml` com recursos que existem em todas as densidades).
2. Windows: instalador novo sobre o antigo mantém a pasta e os dados, e não deixa dois atalhos.
3. Planilha do Google continua sendo achada (nomePlanilha intacto).
4. Barra inferior do celular com "Meu radar" (mais longo) não estoura nem corta (goldens).
5. Ícone legível em 16 px (ICO e favicon usam a variante -16).

---

### Frente A: ícones (`frente-icone`)
**Files:** `assets/logo.png`, `assets/icone_janela.png`, `assets/icone.ico`, novos `assets/icone_frente.png`, `assets/icone_fundo.png`, `assets/icone_mono.png`; `app/tool/gerar_icones.dart`; `app/test/app/plataforma/icones_test.dart`; gerados em `app/android/app/src/main/res/mipmap-*` (+ `mipmap-anydpi-v26/ic_launcher.xml`), `app/android/app/src/main/res/drawable/ic_notificacao.xml`, `app/windows/runner/resources/app_icon.ico`, `app/web/icons/*`, `app/web/favicon.png`; `docs/marca/*` (commitar).

- [ ] Renderizar os PNGs-fonte a partir de `docs/marca/radar-b3*.svg` (Chrome headless com fundo transparente, como `scratchpad/icone/folha.py`):
  - `logo.png` 1024: ícone completo em quadrado arredondado (raio ~22%), cantos transparentes;
  - `icone_janela.png` 256: idem (fonte dos mipmaps legados);
  - `icone_frente.png` 1024: só `<g id="frente">`, fundo transparente; `icone_fundo.png` 1024: só `<g id="fundo">`, quadrado cheio;
  - `icone_mono.png` 1024: `radar-b3-mono.svg`, branco sobre transparente;
  - `icone.ico`: PNGs embutidos 16 e 24 da variante -16, e 32, 48, 64, 128, 256 do ícone completo arredondado.
- [ ] Teste primeiro (icones_test): existem `mipmap-anydpi-v26/ic_launcher.xml` (com background, foreground e monochrome) e, em cada densidade, `ic_launcher_foreground.png`, `ic_launcher_background.png` e `ic_launcher_monochrome.png` com 108/162/216/324/432 px (mdpi..xxxhdpi); hashes dos PNGs novos diferentes dos antigos.
- [ ] Estender `gerar_icones.dart` para gerar as camadas adaptativas e o XML; rodar `dart run tool/gerar_icones.dart`.
- [ ] `ic_notificacao.xml`: VectorDrawable 24 dp branco com a silhueta simplificada do radar (anel com abertura + ponto + traço da varredura), sem `<mask>`.
- [ ] `flutter analyze`, `flutter test test/app/plataforma/`; commit.
- [ ] Rodar o CI `workflow_dispatch` na branch não é necessário para esta frente; o build Android roda no CI da tag (o SDK Android não está na máquina).

### Frente B: nome e "Meu radar" (`frente-nome`)
**Files:** `app/android/app/src/main/AndroidManifest.xml` (só `android:label`), `app/windows/runner/main.cpp`, `app/windows/runner/Runner.rc` (FileDescription, ProductName), `app/instalador/CalculadoraDARF.iss`, `app/ci/testar_instalador.ps1`, `.github/workflows/release.yml` (só o `name:` da release), `app/web/manifest.json`, `app/web/index.html`, `app/lib/app/app.dart`, `app/lib/app/telas/casca.dart`, `app/lib/app/telas/conta/tela_conta.dart`, `app/lib/app/telas/falha_inicial.dart`, `app/lib/app/telas/login_web/tela_login_web.dart`, `app/lib/app/web/entrada_web.dart`, `app/lib/app/regras/textos.dart`, `app/lib/integracoes/google/login.dart`, `app/lib/integracoes/google/planilha.dart` (só o texto do convite), `app/lib/app/plataforma/notificacoes.dart` (só `appName`), testes e goldens afetados, `app/integration_test/app_test.dart`.

- [ ] Testes primeiro: `app_test.dart` espera título "Radar B3"; `web_pwa_test.dart` espera name/short_name "Radar B3" e `<title>Radar B3</title>`; teste da casca espera a aba "Meu radar".
- [ ] Trocar os textos visíveis "Calculadora DARF" → "Radar B3" (artigo: "o Radar B3"; ex.: "O Radar B3 guarda os seus dados…", "Volte para o Radar B3.", "Não foi possível iniciar o Radar B3."). Não tocar nos identificadores da lista de restrições.
- [ ] `Aba.radar => 'Meu radar'`; conferir largura na barra inferior (goldens do celular).
- [ ] Inno: `AppName`, `DefaultGroupName`, `UninstallDisplayName`, nomes dos atalhos e o texto do [Run] → "Radar B3"; `[InstallDelete]` dos atalhos antigos `{userprograms}\Calculadora DARF.lnk` e `{userdesktop}\Calculadora DARF.lnk`; `testar_instalador.ps1` procura o atalho novo e confere que o antigo sumiu.
- [ ] Atualizar goldens afetados (`flutter test --update-goldens` só nos arquivos afetados) e conferir as imagens novas (agente `conferidor-visual`).
- [ ] `flutter analyze` e `flutter test` completos; commit.

### Integração e release
- [ ] `integrador`: merge `frente-icone` e `frente-nome` em `migracao-flutter`, suíte a cada merge; revisão de integração.
- [ ] `revisor` (opus) no diff total.
- [ ] `lancador`: 2.15.0 (`versao.dart`, goldens da Conta, `docs/release/2.15.0.md`), conferir tags remotas, tag, CI até publicar; página da release aberta no Chrome; aviso no celular.
