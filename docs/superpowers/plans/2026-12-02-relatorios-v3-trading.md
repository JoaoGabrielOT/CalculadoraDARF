# Relatórios v3: day trade e swing trade — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ler o schema 3 (trading por ativo e Radar de trading), reorganizar a tela do relatório e a do ativo com trading primeiro, enriquecer os cards da grade com ordenação, tirar o "Resumo por ativo" da vista e publicar a release 2.19.0.

**Architecture:** Primeiro, em fila, a Etapa 0 congela o contrato em Dart: modelo v3, fixtures (reais v2 e sintéticas v3), funções puras (ordenação, filtro, rankings, faixa de IFR, régua de preços), dois widgets compartilhados (chips/selos de trading e seção recolhível), ganchos de interface e o código das variantes de golden. Depois duas frentes paralelas com arquivos disjuntos, ambas saindo da `migracao-flutter` já com a Etapa 0: **V** (tela do relatório) e **T** (tela/cartão do ativo). Os goldens são regenerados uma vez só, na integração.

**Tech Stack:** Flutter/Dart (flutter_test, goldens). Sem Node, Kotlin nem Apps Script nesta release.

**Spec:** `docs/superpowers/specs/2026-12-02-relatorios-v3-trading-design.md` (requisito: `prompt.md` do schema 3). Leia o spec inteiro antes da primeira task: ele tem as ordens das seções, os textos exatos e o algoritmo da régua.

**Para implementadores sonnet:** cada task diz os arquivos, as assinaturas e os testes com valores exatos. Não improvise assinatura pública nem mude arquivo que não é seu; se um teste ou o `flutter analyze` exigir isso, pare e devolva o problema no relatório. Escreva primeiro o teste, veja falhar pelo motivo certo, depois implemente.

## Global Constraints
- Worktree da Etapa 0 e da integração: `d:\.Minhas_Coisas\calculadora DARF\CalculadoraDARF\.claude\worktrees\migracao-flutter` (branch `migracao-flutter`, HEAD 15ab256 = release 2.18.0). Frentes: worktrees `D:\.Minhas_Coisas\calculadora DARF\wt-rel-v` e `wt-rel-t`, criadas com `frentes.cmd nova rel-v migracao-flutter` e `frentes.cmd nova rel-t migracao-flutter` **depois** do merge da Etapa 0. Cada agente só edita dentro da própria worktree e só nos arquivos de que é dono.
- Comandos Dart a partir de `app/`: `flutter test <arquivo>`, `flutter test --exclude-tags golden,vivo`, `flutter analyze`. Fixtures lidas a partir de `app/` como `../tests/fixtures/...`.
- **Nunca commitar:** `app/lib/nucleo/armazenamento_chave_valor.dart`, `app/test/app/telas/formularios/form_saldo_test.dart` (os dois aparecem modificados no `git status` da worktree principal e não são deste trabalho), `app/windows/flutter/generated_*`, `google-services.json`. Commits pequenos, sempre com `git add <arquivos nomeados>`; nunca `git add -A` nem `git add .`.
- **Sem `dart format` em pastas inteiras:** só `dart format <arquivo>` nos arquivos que você criou ou alterou (e só nas partes novas, para não gerar ruído em código antigo).
- `regras_test` proíbe `toStringAsFixed` fora de `lib/nucleo/compat/`: para número com casas use `precoTexto`, `fixoPython` (como o `relatorio.dart` já faz).
- Núcleo (`app/lib/nucleo/`) não importa nada de `app/lib/app/`. Texto vindo do JSON é sempre texto puro; links só `http`/`https` (`linkSeguro`).
- Layout: `Relatorio.temTrading` decide o layout de trading; `AtivoRelatorio.trading != null` decide o layout de trading do ativo. Sem eles, layout v2 (menos o resumo por ativo, que sai sempre).
- `versaoSchemaConhecida = 3`; aviso de versão só para `schemaVersion > 3`.
- Textos exatos, ordens de seção, chaves (`Key`) e cores: os do spec, itens 2 a 11. Chaves novas dos testes: as listadas em cada task.
- Frentes **não editam**: `relatorio.dart`, `trading.dart`, `regua_precos.dart`, `filtros_relatorio.dart`, `selos_trading.dart`, `secao_recolhivel.dart`, `telas_golden_test.dart`, fixtures. Se precisarem de algo novo no núcleo, criam função local no próprio arquivo e registram no relatório para a integração mover.
- Modelos: opus está no limite semanal até 05/12; todos os implementadores e revisores são **sonnet**. Revisão final no modelo mais capaz disponível; a release não espera opus.
- Frentes rodam `flutter test --exclude-tags golden,vivo`; goldens só na Task I.2.

## Review Focus
1. Os dois reais v2 (23 ativos cada) abrem em `VistaRelatorio` e no cartão de cada ativo sem exceção, no layout v2: sem Radar de trading, sem seletor de ordem, sem chip "Com alertas", sem tabela. Testes nas Tasks 0.1 e V.3.
2. v3 com campo null, tipo trocado (`ifr14` texto, `codigo` texto, `pivos: []`, `trading: "x"`), ativo sem alertas, ativo sem `trading` dentro de relatório v3: sem exceção e com o resto à vista. Testes 0.1, V.2, T.2.
3. Régua: `pivos == null`, pivôs parciais, preço fora da faixa de 52 semanas, marcadores colados, 360 px sem overflow, `Semantics` com a posição do preço. Testes 0.3 e T.1.
4. `schemaVersion` 3 sem aviso e 4 com aviso; os testes antigos que usavam 3 como "versão nova" passaram para 4 na Etapa 0. Testes 0.1 e V.3.
5. Resumo por ativo realmente fora: nenhuma chave `secao-g`, `linha-resumo-*`, `estrela-tabela-*`, nenhum texto "Resumo por ativo" em `lib/` e em `test/` (fora de comentário histórico); `flutter analyze` sem código morto. Teste V.1.
6. A ordem exibida é a do ‹ › no ativo aberto e a dos toques do Radar de trading; ordenar e filtrar juntos funciona. Testes V.1 e V.2.
7. Chips de alerta legíveis nos 4 temas (teste de contraste da Task 0.4) e goldens conferidos na I.2.
8. Nada de push, Drive, histórico ou seletor do dia alterado (`git diff --stat` da branch só toca os arquivos desta lista).

---

## Frentes, donos e ordem

| Etapa | Quem | Arquivos de que é dona | Entrega às outras |
|---|---|---|---|
| **0 (fila, antes de tudo)** | 1 implementador (sonnet), direto na `migracao-flutter` | `app/lib/nucleo/relatorios/relatorio.dart`, novos `app/lib/nucleo/relatorios/trading.dart` e `regua_precos.dart`, `app/lib/nucleo/relatorios/filtros_relatorio.dart`, `app/lib/nucleo/nucleo.dart` (2 exports), `app/lib/app/servicos/locais/relatorios_local.dart` (2 chaves), novos `app/lib/app/telas/relatorios/selos_trading.dart` e `secao_recolhivel.dart`, ganchos `tipoRelatorio` em `ativo_aberto.dart` e `cartao_ativo.dart`, testes `app/test/nucleo/relatorio_test.dart`, `relatorios_filtros_test.dart` e novos `relatorios_trading_test.dart`, `relatorios_regua_test.dart`, `app/test/app/telas/relatorios/selos_trading_test.dart`, `secao_recolhivel_test.dart`, `app/test/nucleo/apoio/fixture_relatorio.dart`, `app/test/app/goldens/telas_golden_test.dart`, os 2 testes que citavam `schemaVersion: 3` como "versão nova" (`vista_relatorio_test.dart` linhas 536-539 e 1812-1820), fixtures em `tests/fixtures/` | Interfaces das Tasks 0.1 a 0.5, congeladas depois do merge |
| **V: tela do relatório** (média, sonnet) | worktree `wt-rel-v` | em `app/lib/app/telas/relatorios/`: `vista_relatorio.dart`, `grade_ativos.dart`, `barra_filtros_relatorio.dart`, `paineis_relatorio.dart`, novos `radar_trading.dart` e `ordem_ativos.dart`; em `app/test/app/telas/relatorios/`: `vista_relatorio_test.dart`, `grade_ativos_test.dart`, novos `radar_trading_test.dart` e `ordem_ativos_test.dart` | Chamam `abrirAtivo(..., tipoRelatorio: r.tipo)`, já existente depois da Etapa 0 |
| **T: tela do ativo** (média, sonnet) | worktree `wt-rel-t` | em `app/lib/app/telas/relatorios/`: `cartao_ativo.dart`, `ativo_aberto.dart`, `fechamento_ativo.dart`, novos `trading_ativo.dart`, `regua_precos_widget.dart`, `medidor_ifr.dart`; em `app/test/app/telas/relatorios/`: `cartao_ativo_v2_test.dart`, novos `cartao_ativo_v3_test.dart`, `trading_ativo_test.dart`, `regua_precos_widget_test.dart`, `medidor_ifr_test.dart` | Mantém `abrirAtivo` com os mesmos parâmetros (mais o opcional `tipoRelatorio` da Etapa 0) |

- **Ordem dos merges** na `migracao-flutter` (integrador, suíte a cada merge, revisão rápida de integração depois de cada um): **V → T**. V primeiro porque tira a tabela e mexe nos testes antigos mais numerosos; T depois, com o fluxo "toque no card abre o ativo" já completo para conferir o ponta a ponta.
- **Onde esperar conflito:** nenhum arquivo em comum. Pontos de atenção: (1) V e T nunca editam `telas_golden_test.dart` nem PNG; (2) `paleta_relatorio.dart` e `selos_relatorio.dart` não têm dono nesta rodada: ninguém edita (use `selos_trading.dart` da Etapa 0); (3) `paineis_relatorio.dart` (V) expõe `ConteudoGlossario` público; T não o usa; (4) se T e V precisarem do mesmo helper novo, o integrador move para o núcleo depois.
- **Em fila, não em paralelo:** a Etapa 0 inteira (as tasks dependem uma da outra: 0.1 → 0.2 → 0.3 → 0.4 → 0.5) e a integração.
- **CI de uma frente antes do merge:** opcional (`workflow_dispatch` do `release.yml` na branch da frente, sem publicar); a suíte local cobre.

---

## Etapa 0 (fila): contrato do núcleo

### Task 0.1: Modelo v3, fixtures e helpers

**Files:**
- Modify: `app/lib/nucleo/relatorios/relatorio.dart`, `app/lib/app/servicos/locais/relatorios_local.dart` (só `'foco'` e `'radarTrading'` em `_camposRelatorio`), `app/test/nucleo/apoio/fixture_relatorio.dart`, `app/test/nucleo/relatorio_test.dart`, `app/test/app/telas/relatorios/vista_relatorio_test.dart` (só os dois trechos de `schemaVersion: 3` abaixo)
- Create: `tests/fixtures/real-v2-abertura-2026-12-02.json`, `tests/fixtures/real-v2-fechamento-2026-12-01.json` (cópias byte a byte dos arquivos do dono em `C:\Users\joao_\AppData\Local\Temp\claude\0fd96ae1b78a8ed2\0b4749b4-e382-4a55-bf3a-4a9b2583181b\scratchpad\reais-v2\relatorio-abertura-2026-12-02.json` e `...\relatorio-fechamento-2026-12-01.json`; use `cp`, não reescreva), `tests/fixtures/relatorio-abertura-2026-12-03.json`, `tests/fixtures/relatorio-fechamento-2026-12-03.json`

**Interfaces (públicas, em `relatorio.dart`):**
- `const int versaoSchemaConhecida = 3;` (era 2). `Relatorio.versaoNova` não muda de forma.
- `enum TendenciaMedias { alta, baixa, lateral }` e `TendenciaMedias? tendenciaDe(Object? v)` (trim, minúsculas, sem acento: `alta|baixa|lateral`; outro → null).
- `enum TipoNivel { suporte, resistencia, alvoTecnico, stopCitado, outro }` e `TipoNivel tipoNivelDe(Object? v)` (`suporte`, `resistencia`, `alvo_tecnico`, `stop_citado`, `outro`; comparar sem caixa e sem `_`; desconhecido ou null → `outro`).
- `class Medida { const Medida({this.texto, this.valor}); final String? texto; final double? valor; static Medida? preco(Object? v); static Medida? percentual(Object? v); static Medida? amplitude(Object? v); static Medida? volume(Object? v); static Medida? razao(Object? v); }`. Todos: `valor = valorDe(v)` (para `razao`: número em (0,20) como veio; texto sem `%` por `valorDe`; senão null), texto pelos auxiliares existentes (`preco` → `_textoOuNumero`; `percentual` → `_variacao`; `amplitude` → número vira `precoTexto(n.abs())` + `%`, texto como veio; `volume` → `_volume`; `razao` → `_volumeVsMedia`). Devolvem null se `texto == null && valor == null`.
- `class UltimoPregao { final String? data; final Medida? abertura, maxima, minima, fechamento, variacao, amplitude, gapAbertura; bool get vazio; static UltimoPregao? deJson(Object? json); }` (`abertura/maxima/minima/fechamento` = `preco`; `variacao` e `gapAbertura` = `percentual`; `amplitude` = `amplitude`; `vazio` quando tudo null; `deJson` devolve null se não for mapa ou se vazio).
- `class VariacoesTrading { final Medida? dia, semana, mes, ano; ... }` (todas `percentual`; `deJson` nulo se vazio).
- `class VolumeTrading { final Medida? dia, media20, relacao; ... }` (`dia` e `media20` = `volume`; `relacao` = `razao`).
- `class Volatilidade { final Medida? atr14, atrPercentual; final String? texto; ... }` (`atr14` = `preco`; `atrPercentual` = `amplitude`).
- `class IndicadoresTrading { final double? ifr14; final String? ifrLeitura; final Medida? mm9, mm21, mm200, maxima52s, minima52s, distanciaMax52s, distanciaMin52s; final String? precoVsMedias, fonte, dataReferencia; final TendenciaMedias? tendenciaMedias; ... }` (`ifr14 = valorDe(raw)`; médias e 52s = `preco`; distâncias = `percentual`; `precoVsMedias`: texto, ou lista de textos unidos por `' · '`).
- `class PivosTrading { final String? base; final Medida? pivo, r1, r2, s1, s2; bool get vazio; static PivosTrading? deJson(Object? json); }` (níveis = `preco`; `vazio` = sem nenhum nível; `deJson` devolve null se `vazio`, mesmo com `base`; `base` aceita texto ou número).
- `class NivelAnalista { final String? fonte, texto, data, url; final TipoNivel tipo; final Medida? valor; static NivelAnalista? deJson(Object? json); }` (descarta item sem nenhum campo; mantém item com `valor` null).
- `class ResumoTecnico { final String? fonte, prazo, resumo, url; ... }` (descarta item vazio).
- `class AlertaTrading { final int codigo; final String texto; static AlertaTrading? deJson(Object? json); }` (`codigo`: inteiro, inteiro-decimal (`3.0`) ou texto numérico (`"3"`); ausente ou ilegível → 0; sem `texto` e sem código válido → null).
- `class CatalisadorCurto { final String? data, evento; ... }` (descarta item sem os dois).
- `class Trading { final String? resumoTrader, liquidez; final UltimoPregao? ultimoPregao; final VariacoesTrading? variacoes; final VolumeTrading? volume; final Volatilidade? volatilidade; final IndicadoresTrading? indicadores; final PivosTrading? pivos; final List<NivelAnalista> niveisAnalistas; final List<ResumoTecnico> resumoTecnicoTerceiros; final List<AlertaTrading> alertas; final List<CatalisadorCurto> catalisadoresCurtoPrazo; bool get vazio; static Trading? deJson(Object? json); }` (`deJson` nulo quando não é mapa ou `vazio`).
- `class ParRanking { final String ticker; final Object? bruto; double? get numero => valorDe(bruto); static ParRanking? deJson(Object? json); }` (`bruto` = o `valor` cru, só se for texto não vazio ou número finito, senão null; sem ticker → null).
- `class AlertaRadar { final String ticker; final int codigo; final String texto; static AlertaRadar? deJson(Object? json); }` (mesma regra de código de `AlertaTrading`; sem ticker → null).
- `class RadarTrading { final List<ParRanking> maioresAltas, maioresBaixas, maiorVolumeRelativo, maiorAmplitude, ifrSobrevendidos, ifrSobrecomprados, pertoMaxima52s, pertoMinima52s; final List<AlertaRadar> alertas; final String? observacao; bool get vazio; static RadarTrading? deJson(Object? json); }` (`vazio` = oito listas e `alertas` vazias e sem observação; `deJson` nulo se não for mapa ou `vazio`).
- `PrecoExterior` + `final String? preMercado` (texto ou número via `_textoOuNumero`); `ComparacaoManha` + `final String? pivosManha` (texto); `ComparacaoManha.deJson` passa a considerar `pivosManha` na regra de "vazio".
- `AtivoRelatorio` + `final Trading? trading` (parâmetro nomeado opcional no construtor, padrão null); `Relatorio` + `final String? foco`, `final RadarTrading? radarTrading`, `bool get temTrading => (radarTrading != null && !radarTrading!.vazio) || ativos.any((a) => a.trading != null);`.
- Em `fixture_relatorio.dart`: `Map<String, Object?> fixtureRealAberturaV2()`, `fixtureRealFechamentoV2()`, `fixtureAberturaV3()`, `fixtureFechamentoV3()` (cópia nova a cada chamada, no estilo dos existentes), com constantes de caminho `../tests/fixtures/real-v2-abertura-2026-12-02.json`, `real-v2-fechamento-2026-12-01.json`, `relatorio-abertura-2026-12-03.json`, `relatorio-fechamento-2026-12-03.json`.

**Conteúdo das fixtures sintéticas v3** (`schemaVersion: 3`, `foco: "day_trade_swing_trade"`, `tipo`, `data: "2026-12-03"`, `dataExtenso`, `geradoEm` `…T07:53:00-03:00` na abertura e `…T18:37:00-03:00` no fechamento, `titulo`, `origemAtivos {planilha "Radar B3", aba "Radar", quantidade 7}`, `avisosTopo: []`, `alertas: []`, 2 `indicadores`, `resumo`, `termometro {positiva 2, mista 1, neutra 3, negativa 1}`, `painelEspecialistas`, `painelPrevisoes` (fechamento: `null`), `agenda` com 2 eventos, `glossario` com 2 termos, `educacaoRisco`, `aviso`, 1 `fontesCenario`; no fechamento, `destaques` como na v2 com `placarRadar` de 7 tickers). Os 7 ativos, na ordem do JSON, com **os valores exatos desta tabela** (os testes de ordenação dependem deles):

| posicao | ticker | tipoAtivo | `variacoes.dia` | `volume` | `ifr14` | `tendenciaMedias` | alertas (códigos) |
|---|---|---|---|---|---|---|---|
| 1 | PETR4 | acao | `1.2` (número) | `dia` 45678900, `media20` 21750000, `relacao` `2.1` (número) | `27.8` | alta | 2 (1 e 2) |
| 2 | VALE3 | acao | `"−2,40%"` (texto, sinal U+2212) | `relacao` `"0,8× a média"` | `74.1` | baixa | 1 (1) |
| 3 | ITUB4 | acao | `"+0,40%"` | sem `volume` | `"55,2"` (texto) | lateral | chave `alertas` **ausente** |
| 4 | WEGE3 | acao | `0` (número) | `relacao` `"1,0× a média"` | `50` (inteiro) | lateral | `alertas: []` |
| 5 | T1TW34 | bdr | `3.5` | `dia` 8000000, `media20` 5000000, **sem** `relacao` | `61.3` | alta | 2 (4 e 9) |
| 6 | RURA11 | fundo | `-0.1` | `relacao` `0.3` | `44.0` | **ausente** | 0 (`alertas: []`) e `liquidez` começando com `"Baixa:"` |
| 7 | MGLU3 | acao | — | — | — | — | `trading: null`; `preco.variacao` `"+5,10%"` |

Casos que cada ativo cobre (todos nas duas fixtures): **PETR4** completo: `ultimoPregao {data "2026-12-02" (no fechamento "2026-12-03"), abertura 38.2, maxima 38.9, minima 37.9, fechamento 38.5, variacao 1.2, amplitude 2.6, gapAbertura 0.3}`, `variacoes {dia 1.2, semana "+2,10%", mes "−3,40%", ano 8.5}`, `volatilidade {atr14 0.85, atrPercentual 2.21, texto}`, `indicadores {ifrLeitura "sobrevendido", mm9 38.1, mm21 38.9, mm200 36.5, precoVsMedias "acima da MM9, abaixo da MM21", maxima52s 42.0, minima52s 28.0, distanciaMax52s "−8,3%", distanciaMin52s 37.5, fonte "Yahoo Finance", dataReferencia "2026-12-02"}`, `pivos {base "Fechamento, máxima e mínima de 02/12/2026", s2 36.0, s1 37.2, pivo 38.0, r1 38.8, r2 40.0}`, `niveisAnalistas` com 3 itens (XP `suporte` valor `37.0`; BTG `resistencia` valor `"R$ 41,00"`; Genial `alvo_tecnico` valor `null` e `url "javascript:alert(1)"`), `resumoTecnicoTerceiros` com 2, `catalisadoresCurtoPrazo` com 2, `liquidez "Alta: negocia em média R$ 1,2 bilhão por dia."`, `resumoTrader`, e `precoExterior: null`. **VALE3**: `pivos: null`, `niveisAnalistas` com um `suporte 52.0` e uma `resistencia 56.0`, `maxima52s`/`minima52s` presentes. **ITUB4**: indicadores parciais (só `ifr14`, `tendenciaMedias`, `fonte`), `ultimoPregao` só com `fechamento "R$ 32,10"` e `variacao "+0,40%"`, `pivos {pivo 32.0, r1 32.8}`. **T1TW34**: `precoExterior {ticker "TTWO", bolsa "Nasdaq", texto "US$ 216,54", valor 216.54, moeda "USD", preMercado "US$ 221,40 (+2,1%) no pré-mercado"}` (no fechamento, `preMercado "US$ 219,80 (−0,9%) no after-hours"`). **RURA11**: `liquidez "Baixa: negocia em média R$ 120 mil por dia; spreads largos."`. **MGLU3**: `trading` ausente. No fechamento, também: PETR4 `pregao {fechamento "R$ 38,50", variacao "+1,20%", direcao "alta", minima, maxima, volume 45678900, volumeVsMedia "2,1× a média", motivo "Alta com o petróleo e o dólar."}` e `comparacaoManha {leituraManha "positiva", consensoManha "compra", variacaoDia "+1,20%", coerente "sim", explicacao, pivosManha "Pivô da manhã R$ 38,00; o preço fechou acima do R1 (R$ 38,80)."}`; VALE3 `comparacaoManha {coerente "nao"}` (sem `pivosManha`).

`radarTrading` (nas duas): `maioresAltas [{T1TW34, 3.5}, {PETR4, 1.2}, {ITUB4, "+0,40%"}]`, `maioresBaixas [{VALE3, "−2,40%"}]`, `maiorVolumeRelativo [{PETR4, 2.1}, {T1TW34, 1.6}]`, `maiorAmplitude [{PETR4, 2.6}, {VALE3, "3,10%"}]`, `ifrSobrevendidos [{PETR4, 27.8}]`, `ifrSobrecomprados [{VALE3, 74.1}]`, `pertoMaxima52s [{WEGE3, "1,2%"}]`, `pertoMinima52s: []`, `alertas` com 6 itens: `{VALE3, 1}`, `{PETR4, 2}`, `{PETR4, 1}`, `{ZZZZ3, 3}` (ticker fora da lista), `{T1TW34, "3"}` (código texto), e a repetição exata de `{PETR4, 1}` (mesmo texto); `observacao "Rankings calculados sobre os 7 ativos do Radar."`.

- [ ] **Step 1: Mudar os testes antigos de versão.** Em `relatorio_test.dart` (linhas ~174-175 e ~696-702) e `vista_relatorio_test.dart` (linhas ~536-539 e ~1812-1820), onde `schemaVersion: 3` era a "versão nova", passar para `4` (e o título do teste para "schemaVersion 4…"); onde `schemaVersion: 2` esperava `versaoNova == false`, deixar. Rodar `flutter test test/nucleo/relatorio_test.dart`: deve falhar (constante ainda é 2).
- [ ] **Step 2: Escrever os testes novos** em `relatorio_test.dart`, grupo `'schema 3'`:
  - `Medida`: `Medida.preco(38.5)!.texto == '38,50'`, `Medida.preco('R$ 38,50')!.valor == 38.5`, `Medida.percentual(2.4)!.texto == '+2,40%'`, `Medida.percentual('−2,40%')!.valor == -2.4`, `Medida.amplitude(4.2)!.texto == '4,20%'`, `Medida.volume(12345678)!.texto == '12.345.678'`, `Medida.razao(2.1)!.texto == '2,1× a média'` e `.valor == 2.1`, `Medida.razao('0,8× a média')!.valor == 0.8`, `Medida.razao('+80%')!.valor == null`, `Medida.preco(null) == null`, `Medida.preco(<String, Object?>{}) == null`, `Medida.preco(double.nan) == null`.
  - `abertura v3`: `(schemaVersion, tipo, data, foco, versaoNova, temTrading) == (3, TipoRelatorio.abertura, '2026-12-03', 'day_trade_swing_trade', false, true)`; `radarTrading!.maioresAltas.map((p) => p.ticker) == ['T1TW34','PETR4','ITUB4']`; `ifrSobrecomprados.single.numero == 74.1`; `pertoMinima52s.isEmpty`; `alertas.length == 6`; `alertas.map((a) => a.codigo)` contém 3 duas vezes? (não: contém `[1, 2, 1, 3, 3, 1]` na ordem do JSON, o `"3"` virou 3); `observacao == 'Rankings calculados sobre os 7 ativos do Radar.'`.
  - `PETR4`: `trading!.ultimoPregao!.fechamento!.texto == '38,50'`, `.fechamento!.valor == 38.5`, `variacao!.texto == '+1,20%'`, `amplitude!.texto == '2,60%'`, `gapAbertura!.texto == '+0,30%'`; `volume!.dia!.texto == '45.678.900'`, `volume!.relacao!.valor == 2.1`; `indicadores!.ifr14 == 27.8`, `tendenciaMedias == TendenciaMedias.alta`, `mm21!.valor == 38.9`, `distanciaMax52s!.texto == '−8,3%'`, `distanciaMin52s!.texto == '+37,50%'`; `pivos!.s2!.valor == 36.0`, `pivos!.r2!.valor == 40.0`; `niveisAnalistas.length == 3`, `[0].tipo == TipoNivel.suporte`, `[1].valor!.valor == 41.0`, `[2].valor == null`, `[2].tipo == TipoNivel.alvoTecnico`, `[2].url == 'javascript:alert(1)'` (o modelo não filtra; a tela filtra); `alertas.map((a) => a.codigo) == [1, 2]`; `catalisadoresCurtoPrazo.length == 2`; `liquidez` não nulo.
  - `VALE3`: `trading!.pivos == null`, `niveisAnalistas.length == 2`, `indicadores!.tendenciaMedias == TendenciaMedias.baixa`, `ifr14 == 74.1`, `variacoes!.dia!.valor == -2.4`.
  - `ITUB4`: `indicadores!.ifr14 == 55.2`, `mm9 == null`, `mm200 == null`, `tendenciaMedias == TendenciaMedias.lateral`, `pivos!.pivo!.valor == 32.0`, `pivos!.s1 == null`, `alertas.isEmpty`, `trading!.vazio == false`.
  - `WEGE3`: `trading!.alertas.isEmpty`. `RURA11`: `tipoAtivo == 'fundo'`, `trading!.liquidez!.startsWith('Baixa')`. `T1TW34`: `precoExterior!.preMercado == 'US$ 221,40 (+2,1%) no pré-mercado'`. `MGLU3`: `trading == null`.
  - `fechamento v3`: `tipo == TipoRelatorio.fechamento`; PETR4 `comparacaoManha!.pivosManha!.startsWith('Pivô da manhã')`; VALE3 `comparacaoManha!.pivosManha == null` e `coerente == Coerencia.nao`; T1TW34 `preMercado!.contains('after-hours')`; `destaques!.placarRadar.length == 7`.
  - `tipos trocados`: `trading: 'x'` → `trading == null`; `trading: <String, Object?>{}` → null; `radarTrading: <Object?>[]` → null; `radarTrading.alertas: [{'ticker':'A','codigo':'3','texto':'t'}, {'ticker': null}, 5]` → um alerta de código 3; `niveisAnalistas: <String, Object?>{}` → lista vazia; `indicadores.tendenciaMedias: 'sideways'` → null; `niveisAnalistas[0].tipo: 'banana'` → `TipoNivel.outro`; `pivos: <Object?>[]` → null; `pivos: {'base': 'x'}` → null; `ultimoPregao: 5` → null; nenhum lança exceção.
  - `schemaVersion`: `fixtureAberturaV3()` com `4` → `versaoNova == true` e `radarTrading != null`; com `3` → false.
  - `reais v2`: abertura real: `(schemaVersion, tipo, data) == (2, TipoRelatorio.abertura, '2026-12-02')`, `ativos.length == 23`, `radarTrading == null`, `temTrading == false`, todo ativo com `trading == null`, `foco == null`. Fechamento real: `(tipo, data) == (TipoRelatorio.fechamento, '2026-12-01')`, `ativos.first.ticker == 'CSNA3'`, `ativos.first.pregao!.variacao == '-4,99%'`, `destaques!.maioresAltasIbovespa.first.ticker == 'BBAS3'`, `temTrading == false`. (Se um valor real divergir do esperado, confira no arquivo e ajuste o teste, não o modelo.)
- [ ] **Step 3: Rodar e ver falhar** (`flutter test test/nucleo/relatorio_test.dart`): erro de compilação (`Medida`, `fixtureAberturaV3` indefinidos).
- [ ] **Step 4: Copiar os reais, escrever as duas fixtures sintéticas e os helpers, implementar o modelo** no estilo tolerante do arquivo (`_texto`, `_mapa`, `_lista`, `_inteiro`, `_numero`). Acrescente `'foco'` e `'radarTrading'` em `_camposRelatorio`.
- [ ] **Step 5: Rodar e ver passar:** `flutter test test/nucleo`, `flutter test test/app/telas/relatorios/vista_relatorio_test.dart`, `flutter analyze`, depois `flutter test --exclude-tags golden,vivo`. Esperado: PASS e sem avisos.
- [ ] **Step 6: Commit.**
```bash
git add app/lib/nucleo/relatorios/relatorio.dart app/lib/app/servicos/locais/relatorios_local.dart app/test/nucleo/relatorio_test.dart app/test/nucleo/apoio/fixture_relatorio.dart app/test/app/telas/relatorios/vista_relatorio_test.dart tests/fixtures/real-v2-abertura-2026-12-02.json tests/fixtures/real-v2-fechamento-2026-12-01.json tests/fixtures/relatorio-abertura-2026-12-03.json tests/fixtures/relatorio-fechamento-2026-12-03.json
git commit -m "Relatórios: modelo do schema 3 (trading e Radar de trading) e fixtures reais v2 e sintéticas v3"
```

### Task 0.2: Funções puras de trading (rankings, alertas, IFR, card, ordenação, filtro)

**Files:**
- Create: `app/lib/nucleo/relatorios/trading.dart`; Modify: `app/lib/nucleo/nucleo.dart` (adicionar `export 'relatorios/trading.dart';` ao lado dos outros), `app/lib/nucleo/relatorios/filtros_relatorio.dart`
- Test: `app/test/nucleo/relatorios_trading_test.dart` (novo), `app/test/nucleo/relatorios_filtros_test.dart`

**Interfaces (em `trading.dart`, importa só `relatorio.dart`, `destaques.dart` e `compat/numeros.dart` se precisar):**
- `enum RankingTrading { altas, baixas, volume, amplitude, ifr, semanas52 }`; `String rotuloRanking(RankingTrading r)` → `'Altas'`, `'Baixas'`, `'Volume'`, `'Amplitude'`, `'IFR'`, `'52 semanas'`.
- `typedef GrupoRanking = ({String titulo, List<ParRanking> itens});` e `List<GrupoRanking> gruposDoRanking(RadarTrading r, RankingTrading ranking)`: altas → `[('Maiores altas', maioresAltas)]`; baixas → `[('Maiores baixas', maioresBaixas)]`; volume → `[('Maior volume relativo', maiorVolumeRelativo)]`; amplitude → `[('Maior amplitude', maiorAmplitude)]`; ifr → `[('Sobrevendidos (IFR abaixo de 30)', ifrSobrevendidos), ('Sobrecomprados (IFR acima de 70)', ifrSobrecomprados)]`; semanas52 → `[('Perto da máxima de 52 semanas', pertoMaxima52s), ('Perto da mínima de 52 semanas', pertoMinima52s)]`.
- `String textoRanking(RankingTrading r, ParRanking p)`: `bruto` texto → como veio; número: altas e baixas `percentual` (`+4,20%`, `-2,40%`), amplitude `4,20%`, volume `1,8×` (uma casa, sem o "a média"), ifr uma casa com vírgula (`27,8`), semanas52 `2,1%` (uma casa, sem sinal); `bruto` null → `'—'`.
- `enum FaixaIfr { sobrevendido, neutro, sobrecomprado }`; `FaixaIfr? faixaIfr(double? ifr)` (menor que 30 sobrevendido; maior que 70 sobrecomprado; 30 e 70 neutro; null → null); `double posicaoIfr(double ifr)` (`(ifr / 100)` limitado a 0..1); `String textoFaixaIfr(FaixaIfr f)` → `'Sobrevendido (abaixo de 30)'`, `'Neutro (entre 30 e 70)'`, `'Sobrecomprado (acima de 70)'`.
- `enum TomAlerta { ambar, azul, roxo, cinza, verde, ciano, vermelho }`; `TomAlerta tomDoAlerta(int codigo)` (1 ambar, 2 azul, 3 roxo, 4 cinza, 5 verde, 6 ciano, 7 vermelho, 8 azul, 9 roxo, outro cinza); `String rotuloAlerta(int codigo)` (1 `IFR`, 2 `Volume`, 3 `Gap`, 4 `Variação`, 5 `52 semanas`, 6 `Média`, 7 `Nível`, 8 `Evento`, 9 `BDR`, outro `Alerta`).
- `typedef AlertasDoTicker = ({String ticker, List<AlertaRadar> alertas});` e `List<AlertasDoTicker> agruparAlertas(RadarTrading r, List<AtivoRelatorio> ativos)`: um item por ticker (comparação sem caixa); ordem: a dos `ativos`, depois os tickers fora da lista na ordem de aparição; dentro de cada ticker, `codigo` crescente, descartando alerta repetido (mesmo código e mesmo texto).
- `String textoPrecoMedida(Medida? m)`: null ou sem texto → `'—'`; texto que começa com dígito, `+`, `-` ou `−` → `'R$ $texto'`; senão (já tem `R$`, moeda ou palavra) → o texto como veio.
- `double? variacaoDiaDe(AtivoRelatorio a)`: `trading.variacoes.dia.valor`, senão `trading.ultimoPregao.variacao.valor`, senão `valorDe(preco.variacao)`, senão null. `double? volumeRelativoDe(AtivoRelatorio a)`: `trading.volume.relacao.valor`, senão `dia.valor / media20.valor` se os dois forem maiores que 0, senão null. `double? ifrDe(AtivoRelatorio a)`: `trading.indicadores.ifr14`.
- `class CardTrading { final String? fechamento, variacao; final double? variacaoValor; final Direcao direcao; final TendenciaMedias? tendencia; final double? ifr; final FaixaIfr? faixaIfr; final int alertas; final bool temTrading; }` e `CardTrading cardTradingDe(AtivoRelatorio a)`: `fechamento` = `textoPrecoMedida(trading.ultimoPregao.fechamento)` se existir, senão `preco?.texto`; `variacao` = texto da mesma cadeia de `variacaoDiaDe` (o `Medida.texto`, ou `preco.variacao`); `direcao` pelo sinal de `variacaoValor` (maior que 0 alta, menor que 0 queda, senão neutra); `alertas = trading?.alertas.length ?? 0`; `temTrading = a.trading != null`.
- `enum OrdemAtivos { radar, variacao, volumeRelativo, ifr }`; `String rotuloOrdem(OrdemAtivos o)` → `'Posição no Radar'`, `'Variação'`, `'Volume relativo'`, `'IFR'`; `List<AtivoRelatorio> ordenarAtivos(List<AtivoRelatorio> ativos, OrdemAtivos ordem, {bool invertido = false})`: radar = `posicao` crescente; variação = `variacaoDiaDe` decrescente; volume = `volumeRelativoDe` decrescente; ifr = `ifrDe` crescente; `invertido` troca a direção; ativo sem o dado (null) vai sempre para o fim, e os empatados e os nulos ficam por `posicao` crescente (nulos de posição por último) e, por fim, pela ordem recebida (ordenação estável: use `ordenadoCom` de `destaques.dart` se ele for estável, senão ordene índices).
- Em `filtros_relatorio.dart`: `FiltroAtivos` ganha `final bool soComAlertas` (padrão false; entra em `vazio` e em `copiar({bool? soComAlertas})`); `filtrarAtivos` descarta quem não tem `trading != null && trading.alertas.isNotEmpty` quando `soComAlertas`.

- [ ] **Step 1: Testes que falham** (`relatorios_trading_test.dart`, usando `Relatorio.deJson(fixtureAberturaV3())`, `final ativos = r.ativos`):
  - Ordenação (listas de tickers; ordem de `ativos` no JSON = PETR4, VALE3, ITUB4, WEGE3, T1TW34, RURA11, MGLU3):
    - `radar` → `[PETR4, VALE3, ITUB4, WEGE3, T1TW34, RURA11, MGLU3]`; invertido → `[MGLU3, RURA11, T1TW34, WEGE3, ITUB4, VALE3, PETR4]`.
    - `variacao` → `[MGLU3, T1TW34, PETR4, ITUB4, WEGE3, RURA11, VALE3]` (MGLU3 usa o `preco.variacao` `+5,10%`); invertido → `[VALE3, RURA11, WEGE3, ITUB4, PETR4, T1TW34, MGLU3]`.
    - `volumeRelativo` → `[PETR4, T1TW34, WEGE3, VALE3, RURA11, ITUB4, MGLU3]` (T1TW34 vale 1,6 por 8000000/5000000; ITUB4 e MGLU3 sem dado, no fim por posição); invertido → `[RURA11, VALE3, WEGE3, T1TW34, PETR4, ITUB4, MGLU3]`.
    - `ifr` → `[PETR4, RURA11, WEGE3, ITUB4, T1TW34, VALE3, MGLU3]`; invertido → `[VALE3, T1TW34, ITUB4, WEGE3, RURA11, PETR4, MGLU3]`.
    - Lista vazia → vazia; a entrada não é alterada (copiar).
  - `cardTradingDe`: PETR4 → `fechamento == 'R$ 38,50'`, `variacao == '+1,20%'`, `direcao == Direcao.alta`, `tendencia == TendenciaMedias.alta`, `ifr == 27.8`, `faixaIfr == FaixaIfr.sobrevendido`, `alertas == 2`, `temTrading`. VALE3 → `variacao == '−2,40%'`, `direcao == Direcao.queda`, `faixaIfr == FaixaIfr.sobrecomprado`, `alertas == 1`. WEGE3 → `direcao == Direcao.neutra` (variação 0), `faixaIfr == FaixaIfr.neutro`, `alertas == 0`. ITUB4 → `ifr == 55.2`, `fechamento == 'R$ 32,10'`. MGLU3 → `temTrading == false`, `fechamento == preco.texto`, `variacao == '+5,10%'`, `direcao == Direcao.alta`, `ifr == null`, `tendencia == null`, `alertas == 0`.
  - `faixaIfr`: `29.99` sobrevendido, `30` e `70` neutro, `70.01` sobrecomprado, `null` null; `posicaoIfr(-5) == 0`, `posicaoIfr(150) == 1`, `posicaoIfr(27.8) == 0.278`.
  - `agruparAlertas(radar, ativos)`: tickers em ordem `[PETR4, VALE3, T1TW34, ZZZZ3]`; PETR4 com códigos `[1, 2]` (o repetido some); T1TW34 com `[3]`.
  - `gruposDoRanking`: títulos exatos dos 6 rankings (IFR e 52 semanas com 2 grupos); `textoRanking(altas, T1TW34)` `'+3,50%'`; `textoRanking(altas, ITUB4)` `'+0,40%'` (texto como veio); `textoRanking(baixas, VALE3)` `'−2,40%'`; `textoRanking(volume, PETR4)` `'2,1×'`; `textoRanking(amplitude, PETR4)` `'2,60%'`; `textoRanking(ifr, PETR4)` `'27,8'`; `textoRanking(semanas52, WEGE3)` `'1,2%'`; par com `bruto` null → `'—'`.
  - `tomDoAlerta`/`rotuloAlerta`: os 9 códigos + 0 e 12.
  - `textoPrecoMedida`: `Medida(texto: '38,50')` → `'R$ 38,50'`; `'R$ 41,00'` → igual; `'−1,5'` → `'R$ −1,5'`; null → `'—'`.
  - Em `relatorios_filtros_test.dart`: `soComAlertas` deixa PETR4, VALE3 e T1TW34 (os com `alertas` não vazios); `FiltroAtivos(soComAlertas: true).vazio == false`; combinado com `texto: 'vale'` → só VALE3; filtro vazio devolve a lista como veio.
- [ ] **Step 2:** `flutter test test/nucleo/relatorios_trading_test.dart test/nucleo/relatorios_filtros_test.dart` → FAIL de compilação.
- [ ] **Step 3: Implementar** `trading.dart`, o export e o filtro.
- [ ] **Step 4:** os dois testes, `flutter analyze`, `flutter test test/nucleo` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/nucleo/relatorios/trading.dart app/lib/nucleo/relatorios/filtros_relatorio.dart app/lib/nucleo/nucleo.dart app/test/nucleo/relatorios_trading_test.dart app/test/nucleo/relatorios_filtros_test.dart
git commit -m "Relatórios: funções puras de trading (rankings, alertas, faixa de IFR, card, ordenação e filtro)"
```

### Task 0.3: Régua de preços (função pura)

**Files:** Create `app/lib/nucleo/relatorios/regua_precos.dart`; Modify `app/lib/nucleo/nucleo.dart` (export); Test `app/test/nucleo/relatorios_regua_test.dart` (novo)

**Interfaces:**
- `enum TipoMarca { s2, s1, pivo, r1, r2, preco, minimo52, maximo52, suporte, resistencia, alvoTecnico, stopCitado, outro }`; `enum LadoMarca { abaixo, acima, preco }`.
- `class MarcaRegua { final String rotulo; final TipoMarca tipo; final LadoMarca lado; final double valor; final double posicao; final int linha; final String texto; final String? fonte; }`: `rotulo` = `S2`, `S1`, `Pivô`, `R1`, `R2`, `Preço`, `Mín. 52s`, `Máx. 52s`, `Suporte`, `Resistência`, `Alvo técnico`, `Stop citado`, `Nível`; `texto` = `textoPrecoMedida` do valor (ex.: `R$ 38,50`); `fonte` só nos de analista.
- `class ReguaPrecos { final double dominioMin, dominioMax; final List<MarcaRegua> marcas; final MarcaRegua preco; final MarcaRegua? abaixoDoPreco, acimaDoPreco; final Medida? minimo52, maximo52, distanciaMin52, distanciaMax52; final int linhasAbaixo, linhasAcima; String get descricao; }`. `marcas` inclui o preço e vem em ordem crescente de `posicao`; `linhasAbaixo`/`linhasAcima` = quantidade de linhas usadas (mínimo 1 quando há marcador no lado, senão 0).
- `ReguaPrecos? montarRegua({Medida? preco, PivosTrading? pivos, List<NivelAnalista> niveis = const [], Medida? minimo52, Medida? maximo52, Medida? distanciaMin52, Medida? distanciaMax52, double espacoMinimo = 0.12})`. Algoritmo exato = spec, item 7: pontos válidos (`valor` finito e maior que 0); conjunto da escala (com pivô: pivôs+analistas+preço; senão com analista: analistas+preço; senão com as duas pontas de 52 semanas: 52 semanas+preço; senão **null**); domínio = hull ampliado em 8% de cada lado (amplitude 0: 1% do valor); `posicao = (v - min) / (max - min)`; extremos de 52 semanas só viram marcador quando estão dentro do domínio; camadas por lado (pivôs e extremos 52s em `abaixo`, analistas em `acima`, preço em `preco`), em ordem de `posicao`, cada um na primeira linha (a partir de 0) cuja última posição seja menor ou igual a `posicao - espacoMinimo`; sem preço válido → null; empate de `posicao` mantém ordem: s2, s1, pivo, r1, r2, extremos, analistas na ordem recebida.
- `descricao`: `Preço R$ 38,50, entre Pivô R$ 38,00 e R1 R$ 38,80`; só abaixo → `Preço R$ x, acima de Pivô R$ y`; só acima → `Preço R$ x, abaixo de R1 R$ y`; nenhum → `Preço R$ x`. Vizinho = marcador (exceto o preço) de maior `valor` menor ou igual ao preço (abaixo) e de menor `valor` maior que o preço (acima).
- `PosicaoMedia`: `enum PosicaoMedia { acima, abaixo, naMedia }` e `({double percentual, PosicaoMedia posicao})? compararComMedia(double? preco, double? media)` (null se algum faltar ou `media <= 0`; `percentual = (preco / media - 1) * 100`; módulo menor que 0,05 → `naMedia`) e `String textoPosicaoMedia(({double percentual, PosicaoMedia posicao}) c)` → `acima (+1,3%)`, `abaixo (-2,0%)`, `na média` (uma casa, vírgula, `fixoPython`).

- [ ] **Step 1: Testes que falham** (`relatorios_regua_test.dart`, todos com `closeTo(x, 1e-9)` nas posições):
  - **A (pivôs completos):** preço `Medida(texto:'38,50', valor: 38.5)`, pivôs `s2 36.0, s1 37.2, pivo 38.0, r1 38.8, r2 40.0`, níveis `suporte 37.0` e `resistencia 41.0`, 52s `28.0`/`42.0`. Domínio `[35.6, 41.4]`; posições: s2 `0.0689655…` (`0.4/5.8`), s1 `0.2758620…`, pivô `0.4137931…`, r1 `0.5517241…`, r2 `0.7586206…`, preço `0.5`, suporte de analista `0.2413793…`, resistência `0.9310344…`. Os extremos de 52 semanas (28 e 42) **não** viram marcador (`marcas.length == 8`); `minimo52`/`maximo52` presentes; `abaixoDoPreco.rotulo == 'Pivô'`, `acimaDoPreco.rotulo == 'R1'`; `descricao == 'Preço R$ 38,50, entre Pivô R$ 38,00 e R1 R$ 38,80'`; com `espacoMinimo: 0.12` todos `linha == 0`; com `espacoMinimo: 0.2` as linhas dos pivôs são s2 0, s1 0, pivô 1, r1 0, r2 0; `linhasAbaixo == 2`, `linhasAcima == 1`.
  - **B (sem pivôs, `pivos: null`):** preço 10.0, níveis `suporte 9.2` e `resistencia 11.0`, 52s `7.0`/`14.0`. Domínio `[9.056, 11.144]`; posições: suporte `0.0689655…`, preço `0.4521072…`, resistência `0.9310344…`; 3 marcadores; `descricao == 'Preço R$ 10,00, entre Suporte R$ 9,20 e Resistência R$ 11,00'`.
  - **C (só 52s e preço):** preço 20.0, 52s `10.0`/`30.0`, sem pivôs e sem níveis. Domínio `[8.4, 31.6]`; marcadores `Mín. 52s` em `0.0689655…`, preço `0.5`, `Máx. 52s` em `0.9310344…` (os extremos entram porque estão no domínio).
  - **D (só preço) → `null`**; preço ausente ou `Medida(valor: null)` → `null`; preço 0 ou negativo → `null`.
  - **E (amplitude 0):** preço 10.0 e `pivo 10.0` → domínio `[9.9, 10.1]`, preço e pivô em `0.5`.
  - **F (novo topo):** preço 46.0, pivôs `s2 40.0, r2 44.0`, 52s `25.0`/`45.0`. Domínio `[39.52, 46.48]`; `Máx. 52s` (45) vira marcador no lado `abaixo`; `Mín. 52s` (25) não; `abaixoDoPreco.rotulo == 'Máx. 52s'`.
  - **G (pivôs parciais):** só `pivo 32.0` e `r1 32.8`, preço 32.1 → 3 marcadores; `descricao == 'Preço R$ 32,10, entre Pivô R$ 32,00 e R1 R$ 32,80'`.
  - **H (valores inválidos):** nível de analista com `valor` null, `0`, negativo ou `NaN` é ignorado (não entra em `marcas`).
  - **I (fonte):** marcador de analista traz `fonte`; marcador de pivô tem `fonte == null`.
  - `compararComMedia(38.5, 38.0)` → `acima`, percentual `1.3157894…`, texto `acima (+1,3%)`; `(38.0, 38.8)` → `abaixo`, `abaixo (-2,1%)`; `(38.0, 38.0)` e `(38.0, 38.01)` → `na média`; `(null, 1)` e `(1, 0)` → null.
- [ ] **Step 2:** FAIL de compilação. **Step 3:** implementar. **Step 4:** `flutter test test/nucleo/relatorios_regua_test.dart`, `flutter analyze` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/nucleo/relatorios/regua_precos.dart app/lib/nucleo/nucleo.dart app/test/nucleo/relatorios_regua_test.dart
git commit -m "Relatórios: régua de preços (posicionamento dos níveis, com e sem pivôs) e posição do preço nas médias"
```

### Task 0.4: Widgets compartilhados (chips e selos de trading, seção recolhível)

**Files:** Create `app/lib/app/telas/relatorios/selos_trading.dart`, `app/lib/app/telas/relatorios/secao_recolhivel.dart`; Test `app/test/app/telas/relatorios/selos_trading_test.dart`, `app/test/app/telas/relatorios/secao_recolhivel_test.dart`

**Interfaces:**
- `selos_trading.dart`: `Color corDoTom(BuildContext context, TomAlerta tom)` (tabela do spec, item 8; no tema claro as fixas, nos escuros `aviso`/`textoSuave`/`alta`/`queda` do tema e `#8AB4F8`, `#C9A3F0`, `#7FD7EB`; sempre passada por `garantirContraste` contra `CoresApp.de(context).cartao`); `Color garantirContraste(Color cor, Color fundo, {double minimo = 4.5})` (se a razão de contraste WCAG for menor que `minimo`, varia a luminosidade em HSL, mais clara em fundo escuro e mais escura em fundo claro, em passos de 0,02 até passar; pura e testável); `double razaoContraste(Color a, Color b)`; `class ChipAlerta extends StatelessWidget { const ChipAlerta({super.key, required this.codigo, this.texto, this.rotulo, this.aoTocar}); }` (contorno de 1 px e texto na `corDoTom(tomDoAlerta(codigo))`, 12 px negrito, rótulo = `rotulo ?? rotuloAlerta(codigo)`, `Tooltip(message: texto)` quando há texto, `Semantics(label: '<rótulo>: <texto>', button: aoTocar != null)`; altura de toque 32 no PC e 40 no celular via `InkWell`); `Widget seloTendencia(TendenciaMedias t, {Key? key})` (`Selo` na `corLeitura` positiva/negativa/neutra com texto `↗ Alta`, `↘ Baixa`, `→ Lateral` e `Semantics` "Tendência de alta"/"baixa"/"lateral"); `Color corFaixaIfr(BuildContext context, FaixaIfr f)` (sobrevendido → `corLeitura(positiva)`, sobrecomprado → negativa, neutro → neutra).
- `secao_recolhivel.dart`: `class SecaoRecolhivel extends StatefulWidget { const SecaoRecolhivel({super.key, required this.id, required this.titulo, required this.construtor, this.resumo, this.aberta = false}); }`: cabeçalho tocável (`Key('recolhivel-$id-cabecalho')`, título em `tituloSecao`-like negrito, `resumo` em texto suave, ícone `expand_more`/`expand_less`, `Semantics(button: true, expanded: <estado>, label: titulo)`), container `Key('recolhivel-$id')` (um `Cartao`), conteúdo (`Key('recolhivel-$id-conteudo')`) construído só quando aberto (`construtor(context)`); estado interno preservado entre reconstruções do pai.

- [ ] **Step 1: Testes que falham.**
  - `razaoContraste(branco, preto) ≈ 21`; `garantirContraste` devolve a mesma cor quando já passa e uma cor com razão maior ou igual a 4,5 quando não passa (ex.: cinza `#808080` sobre `#FFFFFF` fica escurecido; `#404040` sobre `#241912` fica clareado).
  - **Contraste por tema:** para cada tema de `TemaVisual.carteira, terminal, claro, moderno` (monte um `MaterialApp(theme: temaDe(tema), home: Builder(...))` e leia `CoresApp.de(context)`), para cada `TomAlerta.values`: `razaoContraste(corDoTom(context, tom), CoresApp.de(context).cartao) >= 4.5`.
  - `tomDoAlerta` aparece nos chips: `ChipAlerta(codigo: 1)` mostra `IFR`; código 12 mostra `Alerta`; `aoTocar` dispara; sem `aoTocar` o `Semantics` não é botão; com `texto`, `Tooltip.message == texto`.
  - `seloTendencia(TendenciaMedias.alta)` mostra `↗ Alta`; `baixa` `↘ Baixa`; `lateral` `→ Lateral`; a cor do `Selo` de alta é a `corLeitura` positiva do tema (compare com `corLeitura(context, Leitura.positiva)`).
  - `corFaixaIfr` das três faixas = `corLeitura` das leituras positiva, neutra, negativa.
  - `SecaoRecolhivel`: nasce fechada (`recolhivel-x-conteudo` ausente e o `construtor` **não** é chamado); tocar no cabeçalho abre; tocar de novo fecha; `aberta: true` nasce aberta; o `resumo` aparece nos dois estados; `Semantics.expanded` acompanha o estado; o estado sobrevive a um `pump` com o pai reconstruído.
- [ ] **Step 2:** FAIL. **Step 3:** implementar. **Step 4:** os dois testes e `flutter analyze` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/app/telas/relatorios/selos_trading.dart app/lib/app/telas/relatorios/secao_recolhivel.dart app/test/app/telas/relatorios/selos_trading_test.dart app/test/app/telas/relatorios/secao_recolhivel_test.dart
git commit -m "Relatórios: chips de alerta por código (contraste conferido nos 4 temas), selo de tendência e seção recolhível"
```

### Task 0.5: Ganchos de interface e variantes de golden (só código)

**Files:** Modify `app/lib/app/telas/relatorios/ativo_aberto.dart` e `app/lib/app/telas/relatorios/cartao_ativo.dart` (só o parâmetro), `app/test/app/goldens/telas_golden_test.dart`

**Interfaces:**
- `abrirAtivo(..., TipoRelatorio tipoRelatorio = TipoRelatorio.abertura)`, `AtivoAberto({..., this.tipoRelatorio = TipoRelatorio.abertura})` e `CartaoAtivo(..., {this.tipoRelatorio = TipoRelatorio.abertura})`, repassados de um para o outro (`CartaoAtivo` guarda e ainda não usa). Nenhum comportamento muda; os testes existentes seguem verdes sem edição.
- Goldens (só código; **nenhum PNG novo nem alterado nesta task**): em `telas_golden_test.dart`, acrescentar as variantes `('trading', 'secao-radar-trading')`, `('trading_lista', 'secao-h')`, `('trading_fechamento', 'secao-radar-trading')`, `('cartao_trading', 'grade-PETR4')`, `('cartao_trading_regua', 'grade-PETR4')` ao laço dos `relatorios_*` (temas carteira, terminal e claro; moderno só em `trading_lista`), com `v3: true` no `_servicos` (usa `fixtureAberturaV3()` ou `fixtureFechamentoV3()`, datas `2026-12-03`, na lista do histórico como as v2); `trading_fechamento` usa o fechamento; `cartao_trading_regua` abre o PETR4 e rola até `Key('regua-PETR4')` com `Scrollable.ensureVisible` antes da captura. Como `secao-radar-trading` e `regua-PETR4` só existirão depois das frentes, essas variantes ficam fora da suíte comum (tag `golden` já exclui).

- [ ] **Step 1:** `flutter analyze` e `flutter test --exclude-tags golden,vivo` (baseline verde).
- [ ] **Step 2:** aplicar as mudanças; `flutter analyze` sem avisos; `flutter test --exclude-tags golden,vivo` → PASS.
- [ ] **Step 3: Commit.**
```bash
git add app/lib/app/telas/relatorios/ativo_aberto.dart app/lib/app/telas/relatorios/cartao_ativo.dart app/test/app/goldens/telas_golden_test.dart
git commit -m "Relatórios: parâmetro tipoRelatorio no ativo aberto e variantes de golden do schema 3 (só código)"
```

### Desvio da Etapa 0 (notas do implementador; nenhuma assinatura pública mudou)
- **Contraste dos tons (Task 0.4):** `corDoTom` e o teste medem o contraste contra a superfície real do chip, `Color.alphaBlend(cartao, fundo)`, e não contra `cartao` cru: no tema Moderno o `cartao` é branco a 5% de opacidade, e a razão contra o branco puro exigiria cores escuras num fundo escuro. Nos outros três temas o cartão é opaco e as duas medidas coincidem.
- **Alerta sem texto (Task 0.1):** `AlertaTrading`/`AlertaRadar` com código válido (maior que 0) e sem `texto` são mantidos com `texto == ''`; só sem os dois (código inválido e sem texto) viram null. Código 0 significa ausente ou ilegível.
- **`ComparacaoManha` (Task 0.1):** não tinha regra de "vazio"; o campo `pivosManha` só foi acrescentado.
- **`textoPosicaoMedia` (Task 0.3):** o exemplo `abaixo (-2,0%)` do texto da task é ilustrativo; o valor real de `compararComMedia(38.0, 38.8)` é -2,06%, que vira `abaixo (-2,1%)` (o teste usa isso).
- **Testes do filtro `soComAlertas`** ficaram em `relatorios_filtros_test.dart`, como o plano manda; `relatorios_trading_test.dart` cobre o resto da Task 0.2.

### Fecho da Etapa 0
- [ ] `flutter test --exclude-tags golden,vivo` e `flutter analyze` na `migracao-flutter`: PASS. `git status` sem arquivo proibido staged. Revisão rápida da Etapa 0 (`revisor`, sonnet) contra o spec, itens 1, 8 e 10: assinaturas, tolerância a null, contraste.
- [ ] Criar as worktrees das frentes: `frentes.cmd nova rel-v migracao-flutter` e `frentes.cmd nova rel-t migracao-flutter` (na raiz do repositório principal). A Etapa 0 vira "congelada": interfaces das Tasks 0.1 a 0.5 não mudam sem acordo.

---

## Frente V: tela do relatório (worktree `wt-rel-v`)

### Task V.1: Resumo por ativo sai; ordem e filtro dos cards

**Files:**
- Modify: `app/lib/app/telas/relatorios/vista_relatorio.dart`, `grade_ativos.dart`, `barra_filtros_relatorio.dart`
- Create: `app/lib/app/telas/relatorios/ordem_ativos.dart`
- Test: `app/test/app/telas/relatorios/vista_relatorio_test.dart`, `grade_ativos_test.dart`, novo `ordem_ativos_test.dart`

**Interfaces:**
- Consumes (Etapa 0): `Relatorio.temTrading`, `AtivoRelatorio.trading`, `cardTradingDe`, `CardTrading`, `OrdemAtivos`, `ordenarAtivos`, `rotuloOrdem`, `FiltroAtivos.soComAlertas`, `ordenarParaExibicao`, `seloTendencia`, `corFaixaIfr`, `corDirecao`, `textoVariacao`.
- Produces: `class SeletorOrdemAtivos extends StatelessWidget { const SeletorOrdemAtivos({super.key, required this.ordem, required this.invertido, required this.aoMudar}); final OrdemAtivos ordem; final bool invertido; final void Function(OrdemAtivos ordem, bool invertido) aoMudar; }` em `ordem_ativos.dart`: título "Ordenar por", `Wrap` de `ChipFiltro` (seleção única) com `rotuloOrdem`, chaves `ordem-radar`, `ordem-variacao`, `ordem-volume`, `ordem-ifr`, e `IconButton` (chave `ordem-inverter`, dica "Inverter a ordem", ícone `swap_vert`, `Semantics` com o estado) que chama `aoMudar(ordem, !invertido)`; toque em outro chip chama `aoMudar(nova, false)`; chave do conjunto `ordem-ativos`.
- `SliverGradeAtivos` ganha `final bool trading` (padrão false) e usa `cardTradingDe` quando `trading && ativo.trading != null`.
- `BarraFiltrosRelatorio` ganha `final bool mostrarAlertas` (padrão false): quando true, chip "Com alertas" (chave `filtro-com-alertas`) que liga `soComAlertas`; entra na contagem de "Filtros (N)" do celular.

Mudanças na vista (`_EstadoVista`): estado novo `OrdemAtivos _ordem = OrdemAtivos.radar` e `bool _invertido = false`; `final exibicao = r.temTrading ? ordenarAtivos(r.ativos, _ordem, invertido: _invertido) : ordenarParaExibicao(r.ativos);` no lugar de `ativos`; `filtrados = filtrarAtivos(exibicao, ...)`; `SeletorOrdemAtivos` entra logo abaixo da barra de filtros, só com `r.temTrading`; `_filtro.soComAlertas` é desligado em `didUpdateWidget` quando o novo relatório não tem trading. Remover do `build` o bloco `if (filtrados.isNotEmpty) bloco(_TabelaResumo(...))`; apagar `_TabelaResumo`, `_LinhaResumo` e `_EstrelaTabela` e os imports que ficarem sem uso. O texto "Nenhum ativo neste relatório." passa a ter `Key('sem-ativos')`. O comentário de `barra_filtros_relatorio.dart:1` passa a dizer "antes da grade de ativos". `PaletaRelatorio.fundoDestaque` não é de V (arquivo sem dono): se `flutter analyze` não apontar uso morto de membro público, deixe.

**Layout do card de trading** (em `grade_ativos.dart`, `_CardAtivo`): coluna com `ticker` (★ se destaque), `fechamento` (13 px), variação `textoVariacao(c.variacao, c.direcao)` na `corDirecao` (12 px negrito; chave `grade-variacao-<tk>`), `seloTendencia(c.tendencia!)` se houver (chave `grade-tendencia-<tk>`), `IFR <valor com 1 casa e vírgula>` na `corFaixaIfr` (12 px negrito; chave `grade-ifr-<tk>`), `N alerta(s)` em texto suave (chave `grade-alertas-<tk>`; `1 alerta`, `2 alertas`; some com 0). No PC (`detalhado`): empresa abaixo do ticker e consenso no fim, como hoje; sem `SeloLeitura` no card de trading. O `Semantics` do card: `ticker, <leitura>, [em destaque,] fechamento <x>, variação <v>, tendência <alta|baixa|lateral>, IFR <valor>, <N> alertas` (partes ausentes somem). A faixa lateral na cor da leitura e a borda verde do destaque ficam. Os cards continuam compactos o bastante para 3 colunas em 360 px sem estouro.

- [ ] **Step 1: Testes que falham.**
  - `vista_relatorio_test.dart`: **apagar** os testes e os trechos que dependem de `secao-g` da tabela, `linha-resumo-*`, `estrela-tabela-*` e do título "Resumo por ativo" (linhas ~297, ~613-677, ~736, ~800-845, ~1330-1386, ~1454-1464; onde um teste só usa a tabela como âncora de posição, trocar a âncora por `secao-h`); **novo grupo `'sem resumo por ativo'`**: com a fixture v1, a v2 sintética e a real v2 (`fixtureRealAberturaV2()`), `find.text('Resumo por ativo')` e `find.byKey(const Key('secao-g'))` não existem; `find.byType(Table)` não existe na vista; a barra `filtros-ativos` vem antes de `secao-h`; relatório sem ativos mostra `Key('sem-ativos')`. **Grupo `'ordem dos cards'`** (fixture `fixtureAberturaV3()`, janela `Size(1366, 20000)`): `ordem-ativos` existe; ordem inicial dos `grade-*` em tela = `[PETR4, VALE3, ITUB4, WEGE3, T1TW34, RURA11, MGLU3]` (use `t.getTopLeft`/`getCenter` por chave e confira que `y` e `x` seguem a leitura da grade); tocar `ordem-variacao` → `[MGLU3, T1TW34, PETR4, ITUB4, WEGE3, RURA11, VALE3]`; tocar `ordem-inverter` → `[VALE3, RURA11, WEGE3, ITUB4, PETR4, T1TW34, MGLU3]`; tocar `ordem-ifr` → o inverso some (volta à direção padrão) `[PETR4, RURA11, WEGE3, ITUB4, T1TW34, VALE3, MGLU3]`; `ordem-volume` → `[PETR4, T1TW34, WEGE3, VALE3, RURA11, ITUB4, MGLU3]`; com a fixture v2 e com a real v2, `ordem-ativos` e `filtro-com-alertas` **não** existem; o filtro "Com alertas" (celular: abrir "Filtros") deixa só PETR4, VALE3 e T1TW34; ordenar e filtrar juntos mantém a ordem; tocar num card abre o ativo e o ‹ › segue a ordem escolhida (`ativo-proximo` do card de PETR4, com ordem por variação, vai para T1TW34... confira o ticker no título).
  - `grade_ativos_test.dart`: card de PETR4 (trading): textos `R$ 38,50`, `▲ +1,20%`, `↗ Alta`, `IFR 27,8`, `2 alertas`; cor do `IFR` = `corLeitura` positiva (sobrevendido); VALE3: `IFR 74,1` na cor negativa e `↘ Baixa`; WEGE3: `IFR 50,0` cinza e **sem** `grade-alertas-WEGE3`; RURA11: sem `grade-tendencia-RURA11`; MGLU3 (sem trading): card antigo (com `SeloLeitura`, sem `grade-ifr-MGLU3`); em relatório v2 (fixture 27/11) nenhum card muda; `Semantics` do PETR4 contém `IFR 27,8` e `2 alertas`; em 360 px com 7 cards: sem overflow (`t.takeException() == null`).
  - `ordem_ativos_test.dart`: o seletor mostra os 4 rótulos exatos; tocar chama `aoMudar(nova, false)`; o inverter chama `aoMudar(atual, !invertido)`; o chip selecionado muda de estado.
- [ ] **Step 2:** rodar os três arquivos → FAIL. **Step 3:** implementar. **Step 4:** os três arquivos, `flutter analyze`, `flutter test --exclude-tags golden,vivo` → PASS.
- [ ] **Step 5: Commit** (por arquivo nomeado):
```bash
git add app/lib/app/telas/relatorios/vista_relatorio.dart app/lib/app/telas/relatorios/grade_ativos.dart app/lib/app/telas/relatorios/barra_filtros_relatorio.dart app/lib/app/telas/relatorios/ordem_ativos.dart app/test/app/telas/relatorios/vista_relatorio_test.dart app/test/app/telas/relatorios/grade_ativos_test.dart app/test/app/telas/relatorios/ordem_ativos_test.dart
git commit -m "Relatórios: resumo por ativo sai da vista; cards de trading com ordenação e filtro de alertas"
```

### Task V.2: Radar de trading

**Files:** Create `app/lib/app/telas/relatorios/radar_trading.dart`; Modify `vista_relatorio.dart` (inserir a seção); Test `app/test/app/telas/relatorios/radar_trading_test.dart` (novo), `vista_relatorio_test.dart`

**Interfaces:**
- Consumes: `RadarTrading`, `agruparAlertas`, `gruposDoRanking`, `textoRanking`, `rotuloRanking`, `RankingTrading`, `ChipAlerta`, `tituloSecao`, `Cartao`, `ChipFiltro`, `corLeitura`.
- Produces: `class RadarTradingWidget extends StatefulWidget { const RadarTradingWidget({super.key, required this.radar, required this.ativos, required this.aoAbrir}); final RadarTrading radar; final List<AtivoRelatorio> ativos; final void Function(int indice) aoAbrir; }`. `ativos` é a lista na ordem de exibição, **sem filtros** (a mesma passada a `abrirAtivo` pelos painéis); `aoAbrir` recebe o índice nela (ticker fora da lista: sem toque, sem `InkWell`). Chave do conjunto `secao-radar-trading`. Exposição estática: `static bool temConteudo(RadarTrading? r) => r != null && !r.vazio`.

Estrutura: `tituloSecao('Radar de trading')`; `radar-observacao` (texto suave, só se `observacao != null`); se há alertas: subtítulo `Alertas` e `Wrap` (`radar-alertas`) com um bloco por `AlertasDoTicker`: `Key('radar-alertas-<ticker>')`, ticker em negrito e os `ChipAlerta(codigo, texto)` com chave `radar-chip-<ticker>-<codigo>`; se alguma das oito listas tem item: chips de seleção única (`radar-aba-altas|baixas|volume|amplitude|ifr|semanas52`, rolagem horizontal no celular, padrão `altas`) e, abaixo, para cada `GrupoRanking`, o título do grupo (só quando o ranking tem 2 grupos), linhas `n. TICKER valor` (`radar-item-<aba>-<ticker>`, valor via `textoRanking`, alta em `corLeitura` positiva, baixa em negativa nas abas de variação; demais em texto normal; `Semantics` "n, TICKER, valor") e, para grupo vazio, "Nenhum ativo neste ranking". Sem alertas e sem rankings, só título e observação.

Na vista: `if (RadarTradingWidget.temConteudo(r.radarTrading)) bloco(RadarTradingWidget(...))` logo depois do Resumo (`secao-e`) e antes da Agenda; no layout de trading, a Agenda e os blocos do fechamento passam para depois do Radar (ordem do spec, item 2); no layout v2 a ordem fica a de hoje.

- [ ] **Step 1: Testes que falham** (`radar_trading_test.dart`, fixture v3, `Size(1366, 20000)` e `Size(360, 800)`):
  - Mostra o título "Radar de trading" e a observação `Rankings calculados sobre os 7 ativos do Radar.`; sem `observacao`, `radar-observacao` não existe.
  - Alertas: blocos na ordem `PETR4, VALE3, T1TW34, ZZZZ3`; PETR4 tem `radar-chip-PETR4-1` e `radar-chip-PETR4-2` (um só chip por código, o repetido não duplica); `radar-chip-T1TW34-3`; chip mostra `IFR` (código 1) e `Volume` (2); a cor do texto do chip = `corDoTom(tomDoAlerta(1))`; tocar no bloco de PETR4 chama `aoAbrir(0)` e no de T1TW34 `aoAbrir(4)`; o bloco `ZZZZ3` não responde a toque.
  - Abas: padrão `altas` com itens `T1TW34 +3,50%`, `PETR4 +1,20%`, `ITUB4 +0,40%` nesta ordem; tocar `radar-aba-baixas` mostra `VALE3 −2,40%`; `radar-aba-volume`: `PETR4 2,1×`, `T1TW34 1,6×`; `radar-aba-amplitude`: `PETR4 2,60%`, `VALE3 3,10%`; `radar-aba-ifr`: títulos "Sobrevendidos (IFR abaixo de 30)" com `PETR4 27,8` e "Sobrecomprados (IFR acima de 70)" com `VALE3 74,1`; `radar-aba-semanas52`: "Perto da máxima de 52 semanas" com `WEGE3 1,2%` e "Perto da mínima de 52 semanas" com "Nenhum ativo neste ranking"; tocar uma linha chama `aoAbrir` com o índice certo.
  - Radar só com `observacao` (listas vazias): sem abas nem alertas; `RadarTradingWidget.temConteudo(RadarTrading.deJson({'ladoAlgum': 1}))` é false; com `observacao` é true.
  - 360 px: sem overflow (`t.takeException() == null`), chips de aba rolam (`Scrollable` horizontal presente).
  - `vista_relatorio_test.dart`: v3 abertura → `secao-radar-trading` existe, **antes** da agenda e **antes** de `secao-h` (compare `y`), depois de `secao-e`; v2 sintética e real v2 → não existe. Fechamento v3 → ordem `secao-radar-trading` < agenda < `secao-placar-radar` < `secao-h`. Tocar num ticker do Radar abre o ativo (`relatorio-ativo` presente) com o ticker certo no título.
- [ ] **Step 2:** FAIL. **Step 3:** implementar. **Step 4:** os testes, `flutter analyze`, `flutter test --exclude-tags golden,vivo` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/app/telas/relatorios/radar_trading.dart app/lib/app/telas/relatorios/vista_relatorio.dart app/test/app/telas/relatorios/radar_trading_test.dart app/test/app/telas/relatorios/vista_relatorio_test.dart
git commit -m "Relatórios: Radar de trading com alertas por ticker e rankings em abas"
```

### Task V.3: Reorganização, recolhíveis e compatibilidade

**Files:** Modify `vista_relatorio.dart`, `paineis_relatorio.dart` (`_ConteudoGlossario` → `ConteudoGlossario` público, sem mudar o visual); Test `vista_relatorio_test.dart`

**Interfaces:** consome `SecaoRecolhivel`, `PaineisRelatorio`, `ExplicacaoPrecoAlvo`, `ConteudoGlossario`, `textoTermometro`. Produz: o layout de trading do spec, item 2.

Implementação: no `build`, `final trading = r.temTrading;`. Com `trading`: nesta ordem, `topo`, cabeçalho, avisos, indicadores + resumo, Radar (V.2), agenda e (fechamento) placar/Ibovespa/depois do fechamento, barra de filtros + `SeletorOrdemAtivos` + `secao-h` + grade, `SecaoRecolhivel(id: 'leitura', titulo: 'Leitura das notícias', resumo: textoTermometro(r.termometro), construtor: legenda + termômetro + sinais favoráveis)`, `SecaoRecolhivel(id: 'paineis', titulo: 'Especialistas e previsões das casas', construtor: ExplicacaoPrecoAlvo (se `temGuia(r)`) + PaineisRelatorio)` (só se `PaineisRelatorio.temConteudo` ou `temGuia`), `SecaoRecolhivel(id: 'glossario', titulo: 'Glossário', construtor: ConteudoGlossario(r.glossario))` (só com termos), educação de risco, aviso, fontes. A `_Legenda`, o termômetro e os destaques deixam de ser filhos diretos no layout de trading; no layout v2 ficam onde estão hoje. O ícone de glossário do cabeçalho continua. `PaineisRelatorio.aoAbrir` e o Radar usam a lista `exibicao` sem filtros. Passar `tipoRelatorio: r.tipo` em todas as chamadas de `abrirAtivo`.

- [ ] **Step 1: Testes que falham** (`vista_relatorio_test.dart`):
  - **Ordem (v3 abertura, `Size(1366, 20000)`, `y` de cada chave):** cabeçalho < avisos (se houver) < `secao-e` < `secao-radar-trading` < agenda < `filtros-ativos` < `ordem-ativos` < `secao-h` < `recolhivel-leitura` < `recolhivel-paineis` < `recolhivel-glossario` < educação de risco < aviso. **Fechamento v3:** agenda < `secao-placar-radar` < Ibovespa < "Depois do fechamento" < `secao-h`.
  - **Recolhíveis:** os três nascem fechados (`recolhivel-leitura-conteudo`, `-paineis-conteudo`, `-glossario-conteudo` ausentes; títulos e `resumo` do termômetro visíveis); tocar em `recolhivel-leitura-cabecalho` mostra o termômetro e `secao-destaques` (quando houver destaque); tocar no de painéis mostra "Consenso das casas" e um chip de ticker abre o ativo; o glossário mostra o termo `Preço-alvo`; o relatório de fechamento v3 não tem `painelPrevisoes` e o recolhível mostra só o painel de especialistas.
  - **Compatibilidade:** v1 (fixture 26/11), v2 sintética e **reais v2** (`fixtureRealAberturaV2()`, `fixtureRealFechamentoV2()`) montam sem exceção em `Size(1366, 20000)` e `Size(360, 800)`, sem `secao-radar-trading`, sem `ordem-ativos`, sem `recolhivel-*`, com `_Legenda`/termômetro/painéis na ordem de hoje e com 23 `grade-*` nos reais; v3 sem `radarTrading` mas com `trading` nos ativos: sem radar, com `ordem-ativos` e recolhíveis; v3 com `radarTrading` e **sem** `trading` nos ativos: com radar, com `ordem-ativos` (ordenações caem para `preco.variacao`), cards antigos.
  - **Versão:** `schemaVersion: 3` (fixture v3 original) não mostra `versao-nova`; `4` mostra e ainda desenha o Radar.
  - **Navegação:** com ordem por variação aplicada, `abrirAtivo` recebe a lista ordenada (o ‹ a partir do primeiro da ordem não existe; o › vai para o segundo da ordem exibida); o toque no card de uma lista filtrada ("Com alertas") navega só entre os filtrados.
  - **Tela do relatório no celular e no PC com o relatório trocado:** `didUpdateWidget` com outro relatório sem trading liga o layout v2 sem exceção e zera `soComAlertas`.
- [ ] **Step 2:** FAIL. **Step 3:** implementar. **Step 4:** `flutter test test/app/telas/relatorios`, `flutter analyze`, `flutter test --exclude-tags golden,vivo` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/app/telas/relatorios/vista_relatorio.dart app/lib/app/telas/relatorios/paineis_relatorio.dart app/test/app/telas/relatorios/vista_relatorio_test.dart
git commit -m "Relatórios: ordem de trading primeiro, painéis recolhíveis e compatibilidade com v1 e v2"
```

---

## Frente T: tela do ativo (worktree `wt-rel-t`)

### Task T.1: Régua de preços e medidor de IFR (widgets)

**Files:** Create `app/lib/app/telas/relatorios/regua_precos_widget.dart`, `app/lib/app/telas/relatorios/medidor_ifr.dart`; Test `app/test/app/telas/relatorios/regua_precos_widget_test.dart`, `medidor_ifr_test.dart`

**Interfaces:**
- Consumes: `ReguaPrecos`, `montarRegua`, `MarcaRegua`, `TipoMarca`, `LadoMarca`, `FaixaIfr`, `faixaIfr`, `posicaoIfr`, `textoFaixaIfr`, `corDoTom`, `corLeitura`, `Cartao`/`CoresApp`.
- Produces: `class ReguaPrecosWidget extends StatelessWidget { const ReguaPrecosWidget(this.ticker, this.regua, {super.key}); final String ticker; final ReguaPrecos regua; }` com chave `regua-<ticker>` no conjunto; `class MedidorIfr extends StatelessWidget { const MedidorIfr(this.ticker, this.ifr, {super.key, this.leitura}); final String ticker; final double ifr; final String? leitura; }` com chave `medidor-ifr-<ticker>`; constante `const legendaRegua = 'Níveis de referência calculados por fórmula ou citados por analistas; não são sinais de compra ou venda.';` em `regua_precos_widget.dart`.

**Régua:** o widget recebe a `ReguaPrecos` já montada (espaço mínimo padrão 0,12). Dentro de um `LayoutBuilder`, calcula `espaco = larguraDoRotulo / larguraDaBarra` (rótulo de cerca de 64 px no celular e 76 px no PC); se `espaco` for maior que 0,12, reatribui as linhas localmente com uma função privada `_reatribuir(marcas, espaco)` que aplica a mesma regra gulosa do spec (item 7, passo 5). `montarRegua` não muda. Desenho: barra de 8 px (fundo `linha`, faixa central entre S1 e R1 com leve realce quando ambos existem), preço como linha vertical de 2 px (`c.texto`) mais rótulo "Preço R$ x" acima, marcadores abaixo da barra (pivôs e extremos 52s dentro do domínio) em linhas de 28 px de altura cada, marcadores de analista acima da barra em linhas de 28 px (rótulo `Suporte R$ 37,00`, e a fonte em texto suave quando couber), as pontas com os textos `Mín. 52s R$ 28,00` (esquerda) e `Máx. 52s R$ 42,00` (direita) abaixo das extremidades (e a distância em texto suave quando existir), e a legenda fixa no fim. Cores: S1/S2 `corLeitura` positiva, R1/R2 negativa, Pivô `c.texto`, analistas por tipo (`suporte` verde, `resistencia` vermelho, `alvoTecnico` azul, `stopCitado` âmbar, `outro` cinza, via `corDoTom`), extremos 52s `c.textoSuave`. `Semantics(label: regua.descricao)` no conjunto e `ExcludeSemantics` nos marcadores soltos. Chaves: `regua-marca-<ticker>-<rotulo sem espaços>` por marcador; `regua-legenda-<ticker>`; `regua-pontas-<ticker>`.

**Medidor:** barra de 12 px com três segmentos proporcionais (30, 40, 30), cores `corLeitura` positiva/neutra/negativa a 0,35 de opacidade; ponteiro (barra de 3 px mais triângulo) em `posicaoIfr(ifr)`; marcas de texto `0`, `30`, `70`, `100` sob a barra; valor `IFR(14): 27,8` em 18 px negrito na `corFaixaIfr`; abaixo `leitura ?? textoFaixaIfr(faixa)`; `Semantics(label: 'IFR 27,8, sobrevendido')` (`sobrecomprado`/`neutro` conforme a faixa); chaves `medidor-ifr-ponteiro-<ticker>` e `medidor-ifr-leitura-<ticker>`.

- [ ] **Step 1: Testes que falham.**
  - Régua (monte com `montarRegua` a partir das fixtures: PETR4 da `fixtureAberturaV3()` = caso A; VALE3 = sem pivôs): mostra `S2`, `S1`, `Pivô`, `R1`, `R2`, `Preço R$ 38,50`, `Suporte R$ 37,00`, `Resistência R$ 41,00`, as pontas `Mín. 52s R$ 28,00` e `Máx. 52s R$ 42,00` e a legenda exata; a legenda aparece **sempre** (também sem pivôs); posição horizontal do marcador do preço é a metade da largura da barra (`closeTo(larguraBarra * 0.5, 1)`), a de `S2` é `0.0689655 × largura`; em VALE3 (sem pivôs) não há `regua-marca-VALE3-S1`; `Semantics.label` do conjunto é `regua.descricao`; **sem overflow** em 360 px com os 8 marcadores (`t.takeException() == null`) e com marcadores colados (monte a régua com `pivo 38.0, r1 38.05, r2 38.1` e confirme que linhas diferentes têm `y` diferentes e que nenhum par na mesma linha se sobrepõe horizontalmente: confira `Rect` dos marcadores); marcador de analista sem `fonte` não mostra texto extra.
  - Medidor: `MedidorIfr('PETR4', 27.8)` → `IFR(14): 27,8`, leitura `Sobrevendido (abaixo de 30)`, ponteiro em `0.278 × largura`; `74.1` → `Sobrecomprado (acima de 70)`; `50` → `Neutro (entre 30 e 70)`; `leitura: 'sobrevendido forte'` aparece no lugar do texto padrão; `150` e `-5` mantêm o número escrito e prendem o ponteiro nas pontas; as cores do valor = `corFaixaIfr`; `Semantics` com `IFR 27,8, sobrevendido`; rótulos `30` e `70` presentes; sem overflow em 360 px.
- [ ] **Step 2:** FAIL. **Step 3:** implementar. **Step 4:** os dois testes e `flutter analyze` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/app/telas/relatorios/regua_precos_widget.dart app/lib/app/telas/relatorios/medidor_ifr.dart app/test/app/telas/relatorios/regua_precos_widget_test.dart app/test/app/telas/relatorios/medidor_ifr_test.dart
git commit -m "Relatórios: widget da régua de preços (com e sem pivôs) e medidor de IFR"
```

### Task T.2: Blocos de trading do ativo

**Files:** Create `app/lib/app/telas/relatorios/trading_ativo.dart`; Test `app/test/app/telas/relatorios/trading_ativo_test.dart`

**Interfaces (todas em `trading_ativo.dart`, recebem o `Trading` e `ticker`; cada uma devolve `SizedBox.shrink()` quando não há o que mostrar):**
- `ResumoTraderAtivo(ticker, Trading t)` (chave `trading-resumo-<tk>`: `resumoTrader` na caixa azul de destaque, `caixaRelatorio` com `azulFundoDe`/`azulTextoDe`, 14 px; abaixo `trading-alertas-<tk>` com `ChipAlerta(codigo, texto)` por alerta e o `texto` em linha pequena embaixo de cada chip; sem alertas, "Nenhum alerta para este ativo" em texto suave);
- `UltimoPregaoAtivo(ticker, Trading t)` (`ultimo-pregao-<tk>`: grade `Wrap` de pares rótulo/valor: "Data" (`dataCurta`), "Abertura", "Máxima", "Mínima", "Fechamento" (cada preço por `textoPrecoMedida`), "Variação" (`PilulaDirecao`), "Amplitude", "Gap de abertura" (pílula); linha "Volume: <dia> · média 20: <media20> · <relacao>" e linha "ATR(14): <atr14> (<atrPercentual> do preço)" seguida do `volatilidade.texto`; campo ausente: a parte some);
- `IndicadoresAtivo(ticker, Trading t, double? preco)` (`indicadores-<tk>`: `MedidorIfr` se `ifr14 != null`; "Médias" com uma linha por MM9/MM21/MM200: `<rótulo> <textoPrecoMedida(mm)> · <textoPosicaoMedia(compararComMedia(preco, mm.valor))>`; `precoVsMedias`; "Tendência das médias" com `seloTendencia`; "Variações" com Dia, Semana, Mês, Ano em `PilulaDirecao` (direção pelo sinal de `valor`); "Fonte: <fonte>" e "Referência: <dataCurta(dataReferencia)>"); `preco` = `ultimoPregao.fechamento.valor` ou `Preco.valor`, escolhido por quem chama;
- `NiveisAnalistasAtivo(ticker, List<NivelAnalista>, {aoAbrirLink})` (`niveis-analistas-<tk>`: por nível, "Suporte · R$ 37,00 · XP · 28/11/2026", o texto, e `LinkRelatorio(url)` — link só quando `linkSeguro` aceita; rótulos `Suporte`, `Resistência`, `Alvo técnico`, `Stop citado`, `Outro`; nível sem valor mostra só o texto) e `ResumoTecnicoAtivo(ticker, List<ResumoTecnico>, {aoAbrirLink})` (`resumo-tecnico-<tk>`: "fonte · prazo", resumo e link);
- `CatalisadoresAtivo(ticker, List<CatalisadorCurto>)` (`catalisadores-<tk>`: "data · evento", `dataCurta` quando a data é ISO) e `LiquidezAtivo(ticker, String)` (`liquidez-<tk>`: texto; título "Liquidez").
- Todos com título de seção igual ao do spec, item 6 (via o mesmo estilo do rótulo `_Campo`; como `_Campo` é privado do `cartao_ativo.dart`, crie um `CampoTrading(rotulo, filhos)` equivalente neste arquivo).

- [ ] **Step 1: Testes que falham** (`trading_ativo_test.dart`; monte cada widget isolado com `montarComponente` e os `Trading` de `fixtureAberturaV3()` e `fixtureFechamentoV3()`):
  - Resumo: PETR4 mostra o texto do resumo e 2 chips (`IFR`, `Volume`) com o texto de cada alerta; WEGE3 mostra "Nenhum alerta para este ativo"; ITUB4 (sem chave `alertas`) idem; texto do resumo ausente → sem a caixa azul mas com a linha de alertas.
  - Último pregão: PETR4 mostra `R$ 38,20`, `R$ 38,90`, `R$ 37,90`, `R$ 38,50`, `▲ +1,20%`, `2,60%`, `+0,30%`, `45.678.900`, `21.750.000`, `2,1× a média`, `ATR(14): R$ 0,85`; ITUB4 (parcial) mostra só Fechamento e Variação, sem rótulo "Abertura"; `Trading` sem `ultimoPregao` → vazio.
  - Indicadores: PETR4: medidor com `IFR(14): 27,8`; linha `MM9 R$ 38,10 · acima (+1,0%)`, `MM21 R$ 38,90 · abaixo (-1,0%)`, `MM200 R$ 36,50 · acima (+5,5%)` (preço 38,5; confira as casas pelo cálculo e ajuste o esperado se `fixoPython` arredondar diferente, mas mantenha o formato); selo `↗ Alta`; 4 pílulas de variação; "Fonte: Yahoo Finance" e "Referência: 02/12/2026"; ITUB4 (parcial): medidor `IFR(14): 55,2`, selo `→ Lateral`, sem linhas de média, sem "Variações"; sem indicadores nem variações → vazio.
  - Níveis: PETR4: 3 itens; o do BTG mostra `R$ 41,00`; o da Genial (valor null) mostra só o texto; o link `javascript:alert(1)` **não** vira `InkWell` (só texto) e os `https` abrem via `aoAbrirLink`; lista vazia → vazio. Resumo técnico: 2 itens com link `https`.
  - Catalisadores e liquidez: RURA11 mostra "Baixa: negocia em média R$ 120 mil por dia; spreads largos."; MGLU3 (sem trading) não chega aqui; catalisadores vazios → vazio.
  - 360 px sem overflow em todos.
- [ ] **Step 2:** FAIL. **Step 3:** implementar. **Step 4:** teste e `flutter analyze` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/app/telas/relatorios/trading_ativo.dart app/test/app/telas/relatorios/trading_ativo_test.dart
git commit -m "Relatórios: blocos de trading do ativo (resumo do trader, último pregão, indicadores, níveis, resumo técnico, catalisadores, liquidez)"
```

### Task T.3: Cartão do ativo na ordem de trading, fechamento e recolhível

**Files:** Modify `cartao_ativo.dart`, `fechamento_ativo.dart`, `ativo_aberto.dart` (só se precisar repassar algo; a assinatura já foi preparada na Etapa 0); Test `app/test/app/telas/relatorios/cartao_ativo_v3_test.dart` (novo), `cartao_ativo_v2_test.dart` (só se um teste antigo quebrar por motivo legítimo)

**Interfaces:**
- `fechamento_ativo.dart`: `PregaoAtivo(ticker, pregao, {bool soMotivo = false})` (com `soMotivo`, só o `motivo`, ou nada se ele for null); `ComparacaoManhaAtivo` mostra, no fim, "Pivôs da manhã: <texto>" com a chave `pivos-manha-<ticker>` quando `pivosManha != null` (vale nos dois layouts).
- `cartao_ativo.dart`: `final trading = a.trading;` e, quando não nulo, o corpo da aba Relatório na **ordem do spec, item 6**: `ResumoTraderAtivo`; `UltimoPregaoAtivo`; régua (`ReguaPrecosWidget` dentro de um campo "Régua de preços" quando `montarRegua(preco: ultimoPregao.fechamento ?? Medida(valor: preco.valor, texto: preco.texto?), pivos:, niveis:, minimo52:, maximo52:, distanciaMin52:, distanciaMax52:)` não é null; a legenda fixa só aparece com a régua); `IndicadoresAtivo`; `NiveisAnalistasAtivo` e `ResumoTecnicoAtivo`; `CatalisadoresAtivo` e `LiquidezAtivo`; no fechamento, "Pregão de hoje" (`PregaoAtivo(soMotivo: trading.ultimoPregao != null)`) e "Comparação com a manhã"; a **explicação** (caixa azul de hoje) e o resto da v2 na ordem: Notícias, Riscos, Próximos eventos, Quem é dono, Preço (com semana, mês e ação nos EUA; `preMercado` como linha extra "Pré-mercado (EUA): …" quando `widget.tipoRelatorio == abertura` e "After-hours (EUA): …" quando fechamento, em `textoSuave`); por fim `SecaoRecolhivel(id: 'especialistas-<tk>', titulo: 'Especialistas e previsões', construtor: …)` contendo exatamente os blocos "O que dizem os especialistas" e "Previsões dos analistas" de hoje (extraídos para um método privado compartilhado com o layout v2, para não duplicar), só quando há algum deles; e Fontes. O `Key` do recolhível fica `recolhivel-especialistas-<tk>` (padrão do `SecaoRecolhivel`). Sem `trading` o corpo é o de hoje, **sem mudança de ordem** (só ganha `pivosManha` e `preMercado`: este último, na v2, como linha extra do bloco Preço com os mesmos rótulos).

- [ ] **Step 1: Testes que falham** (`cartao_ativo_v3_test.dart`, `CartaoAtivo(a, aoAbrirLink: …, tipoRelatorio: …)` montado em `Size(360, 4000)` e `Size(1366, 4000)`):
  - **Ordem (PETR4, abertura v3):** `y` crescente de `trading-resumo-PETR4` < `ultimo-pregao-PETR4` < `regua-PETR4` < `indicadores-PETR4` < `niveis-analistas-PETR4` < `resumo-tecnico-PETR4` < `catalisadores-PETR4` < `liquidez-PETR4` < `explicacao-PETR4` < texto "Notícias" < "Riscos" < `recolhivel-especialistas-PETR4`; "O que dizem os especialistas" e "Previsões dos analistas" **não** estão na árvore até tocar `recolhivel-especialistas-PETR4-cabecalho`; depois de tocar, estão, com os selos/placar de hoje (`placar-PETR4`).
  - **Cabeçalho mantido:** selos de leitura, consenso (`consenso-PETR4`) e previsão (`previsao-PETR4`) e as abas `abas-PETR4`; trocar para "Gráficos" e voltar não perde o estado do recolhível.
  - **Fechamento (fixtureFechamentoV3, `tipoRelatorio: fechamento`):** PETR4 mostra "Pregão de hoje" **só** com "Alta com o petróleo e o dólar." (sem repetir "Fechamento"/volume), "Comparação com a manhã" com selo "Coerente" e `pivos-manha-PETR4` com `Pivôs da manhã: Pivô da manhã R$ 38,00; …`; VALE3: selo "Não coerente" e **sem** `pivos-manha-VALE3`; T1TW34: "After-hours (EUA): US$ 219,80 (−0,9%) no after-hours"? (o JSON já traz o sufixo; o rótulo mostra o texto como veio depois de `After-hours (EUA): `); na abertura, T1TW34 mostra `Pré-mercado (EUA): US$ 221,40 (+2,1%) no pré-mercado`.
  - **Parciais e ausentes:** VALE3 (`pivos: null`): régua sem `S1`..`R2`, com `Suporte` e `Resistência`, e a legenda; ITUB4: sem `ultimo-pregao` completo (só Fechamento/Variação), medidor com 55,2, sem `niveis-analistas`, `trading-alertas` com "Nenhum alerta para este ativo"; WEGE3: idem alertas; RURA11: `liquidez-RURA11` com o texto; um ativo com `trading` mas sem preço nem `ultimoPregao.fechamento`: sem régua e **sem** legenda e sem exceção; MGLU3 (sem `trading`): layout v2 idêntico ao de hoje (use um `find` da ordem v2: explicação < Pregão (se houver) < Quem é dono < Preço < Notícias < "O que dizem os especialistas" não recolhível).
  - **Reais v2:** cada um dos 23 ativos de `fixtureRealAberturaV2()` e `fixtureRealFechamentoV2()` monta sem exceção no layout v2 (sem `trading-resumo-*`, sem recolhível); no fechamento real, `Pregão de hoje` e `Comparação com a manhã` completos como hoje.
  - **Links:** o `javascript:alert(1)` da Genial não é tocável; `aoAbrirLink` chamado com `https` ao tocar um link válido do resumo técnico.
  - `cartao_ativo_v2_test.dart` e `grade_ativos`/`vista` (de V) continuam verdes no merge (o v2 do cartão não muda).
- [ ] **Step 2:** FAIL. **Step 3:** implementar (extrair o bloco de especialistas/previsões num método e usar nos dois layouts). **Step 4:** `flutter test test/app/telas/relatorios`, `flutter analyze`, `flutter test --exclude-tags golden,vivo` → PASS.
- [ ] **Step 5: Commit.**
```bash
git add app/lib/app/telas/relatorios/cartao_ativo.dart app/lib/app/telas/relatorios/fechamento_ativo.dart app/lib/app/telas/relatorios/ativo_aberto.dart app/test/app/telas/relatorios/cartao_ativo_v3_test.dart
git commit -m "Relatórios: cartão do ativo na ordem de trading, pivôs da manhã, pré-mercado e especialistas recolhíveis"
```
(Se `ativo_aberto.dart` ou `cartao_ativo_v2_test.dart` não mudaram, tire-os do `git add`.)

---

## Integração e release

### Task I.1: Merges V → T (integrador)
- [ ] Merge de `wt-rel-v` na `migracao-flutter`; `flutter test --exclude-tags golden,vivo`, `flutter analyze`: PASS. Revisão rápida de integração (`revisor`, sonnet), foco: nenhum `secao-g`, `linha-resumo`, `estrela-tabela`, "Resumo por ativo" em `app/lib` e `app/test` (`grep`); reais v2 abrem sem seções de trading; ‹ › e toque do Radar na ordem exibida.
- [ ] Merge de `wt-rel-t`; mesma suíte; revisão rápida, foco no fluxo completo: Radar de trading → toque no chip → ativo aberto com a ordem de trading → ‹ › → "Ver no Radar"; régua e medidor em 360 px; fechamento com `pivosManha`.
- [ ] Commit de merge de cada um (nenhum arquivo da lista proibida; `git status` conferido).

### Task I.2: Goldens (uma vez só)
- [ ] `flutter test test/app/goldens/telas_golden_test.dart --tags golden --update-goldens --plain-name relatorios_` em `app/`.
- [ ] `conferidor-visual` nos PNGs `relatorios_*` novos e alterados, com este checklist: nenhuma tabela "Resumo por ativo" em nenhum PNG (os 30 antigos `relatorios_*` mudaram só por isso); `relatorios_trading_*`: Radar com chips de alerta legíveis nos 3 temas (contorno e texto na cor do tom, sem texto escuro sobre fundo escuro), abas dos rankings sem corte a 360 px; `relatorios_trading_lista_*`: card com ticker, fechamento, variação colorida, selo de tendência, IFR colorido e alertas sem corte nas 3 colunas do celular, seletor "Ordenar por" visível; `relatorios_cartao_trading_*`: resumo do trader em destaque, chips de alerta, último pregão; `relatorios_cartao_trading_regua_*`: régua com preço, pivôs, níveis de analistas e as pontas de 52 semanas sem sobreposição de rótulos, legenda fixa, medidor de IFR com faixas 30 e 70; recolhíveis fechados com resumo; nada cortado sem reticências.
- [ ] `flutter test --tags golden` inteiro: PASS; `git status` confirma que só `relatorios_*` mudaram (mais os novos). Commit "Goldens: relatórios v3 (trading, régua, cards enriquecidos, sem resumo por ativo)".

### Task I.3: Revisão final
- [ ] `revisor` (sonnet, modelo mais capaz disponível) na branch inteira contra o spec e os 8 itens do Review Focus, nas duas plataformas (Windows: janela 1366 com a coluna do histórico; Android: 360 px). Aplicar as correções com um `implementador` (sonnet), com a suíte depois. `git diff --stat main..` só toca os arquivos desta lista (nada de push, Drive, histórico).

### Task I.4: Release 2.19.0 (lancador)
- [ ] `git ls-remote --tags origin` sem `2.19.0` (se existir, subir a versão).
- [ ] `app/lib/versao.dart` → `'2.19.0'`; atualizar os testes e goldens que citam `2.18.0` (`grep -rn "2\.18\.0" app/test app/lib`: `dialogo_atualizacao_test`, `tela_conta_test`, `atualizador_test` e os goldens da Conta); `docs/release/2.19.0.md` (tom das notas anteriores, para leigo): relatórios agora focados em day trade e swing trade; **Radar de trading** (alertas por ativo e rankings); cards da lista com fechamento, variação, tendência, IFR e alertas e com **ordenação** (posição no Radar, variação, volume relativo, IFR); tela do ativo com resumo do trader, último pregão, **régua de preços**, indicadores com medidor de IFR, níveis e resumo técnico, catalisadores e liquidez; no fechamento, os pivôs da manhã; especialistas e previsões recolhíveis; **o "Resumo por ativo" saiu** (os cards o substituem); continua lendo os relatórios antigos; sem mudança em dados, imposto, DARF, planilha nem notificações.
- [ ] Tag, CI até publicar (`monitor-ci`, no máximo uma consulta a cada 10 minutos), página da release aberta no Chrome, aviso no celular (`SendUserFile`, `status: "proactive"`). Nada para o dono fazer (sem Apps Script nem servidor novo).
- [ ] Follow-up (fora da release): quando o primeiro v3 real (fechamento de 02/12) estiver na pasta, copiar para `tests/fixtures/real-v3-fechamento-2026-12-02.json`, acrescentar o helper e um teste de parsing e de montagem da vista; ajustar o modelo se o formato real divergir das suposições do spec.
