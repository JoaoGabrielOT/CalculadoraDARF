# Relatórios v2: abertura e fechamento — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ler, listar, guardar, mostrar e avisar os relatórios de abertura e de fechamento no schema 2, com hoje no topo, histórico agrupado e filtrável, os blocos novos e o push dos dois tipos, até a release 2.18.0.

**Architecture:** Primeiro, em fila, a Etapa 0 congela o contrato em Dart puro: modelo v2, fixtures v2 e identidade/ordem/agrupamento por (data, tipo). Depois três frentes paralelas com arquivos disjuntos, todas saindo da `migracao-flutter` já com a Etapa 0: **P** (pasta do Drive, cache e push: Apps Script, servidor, Kotlin), **A** (aba: seletor do dia, histórico, faixa, controle) e **R** (vista do relatório e cartão do ativo com os blocos novos). Os goldens são regenerados uma vez só, na integração, para não haver conflito de PNG.

**Tech Stack:** Flutter/Dart (flutter_test, goldens), Node (`node --test`), Kotlin (FCM), Google Apps Script.

**Spec:** `docs/superpowers/specs/2026-12-01-relatorios-v2-design.md` (requisito do dono: `prompt.md` na raiz do repositório principal).

## Global Constraints
- Nomes: `relatorio-abertura-AAAA-MM-DD.json` e `relatorio-fechamento-AAAA-MM-DD.json`; regex `^relatorio-(abertura|fechamento)-(\d{4}-\d{2}-\d{2})\.json$` com data real do calendário. Identidade = (data, tipo); ordem: data, depois abertura (0) antes de fechamento (1); chave de ordem `"AAAA-MM-DD#0"` / `"AAAA-MM-DD#1"`, nome inválido `""`.
- Toda comparação de "mais novo" (avisado, notificado, último enviado) usa a chave, nunca o texto do nome entre tipos diferentes.
- Consulta do Drive: `'1pIy2wYGucMq_1Jitg96yWy8Bxu4ytn5B' in parents and trashed = false and (name contains 'relatorio-abertura-' or name contains 'relatorio-fechamento-')`.
- `versaoSchemaConhecida = 2`; aviso (chave `versao-nova`, texto atual) só para `schemaVersion > 2`; JSON sem `tipo` vale abertura; sem `schemaVersion` vale 1.
- Payload FCM inalterado: `{tipo: 'relatorio', v: '1', nome}`. Corpo do POST inalterado: `{nome}`.
- Id da notificação Android = `AAAAMMDD * 10 + (0 abertura | 1 fechamento)`.
- Textos exatos: "Fechamento disponível após ~18h40"; "Relatórios de hoje"; "Abertura"; "Fechamento"; "Histórico"; "Todos"; "Os relatórios de hoje ainda não estão disponíveis (a abertura sai por volta de 8h em dias de pregão)"; "Mostrando os relatórios de <data por extenso>"; "Novo relatório de abertura: …" / "Novo relatório de fechamento: …"; "O que dizem os especialistas"; "Previsões dos analistas"; "Previsão de terceiros, não garantia."; "Mudanças recentes"; "Pregão de hoje"; "Comparação com a manhã"; "Coerente" / "Não coerente" / "Inconclusivo"; "Placar do Radar"; "Maiores altas do Ibovespa"; "Maiores baixas do Ibovespa"; "Depois do fechamento"; "Agenda de hoje" / "Agenda do próximo pregão"; "Próximos eventos"; "Glossário"; "Consenso das casas"; "Previsões das casas"; selos de consenso "Compra" / "Manter" / "Venda" / "Dividido" / "Sem recomendação"; selos de previsão "▲ Subida" / "▼ Queda" / "■ Estável" / "Previsões divididas"; tipos de previsão "Preço-alvo" / "Análise técnica" / "Projeção de resultado" / "Comentário"; notificação "Novo relatório de abertura" / "Novo relatório de fechamento", texto "Relatório de DD/MM/AAAA. Toque para abrir.", canal "Aviso de relatório novo (abertura e fechamento)".
- Cores: as da paleta atual pelo mapeamento `Leitura` (compra/subida/coerente = positiva, manter/estável/inconclusivo/sem recomendação = neutra, venda/queda/não coerente = negativa, dividido = mista), via `corLeitura` (cores fixas no Claro e cores do tema nos temas escuros). "Sem recomendação" = contorno de 1 px, fundo transparente. Nenhuma cor nova.
- Texto do JSON é sempre texto puro; links só `http`/`https` (`linkSeguro`).
- Fixtures lidas a partir de `app/`: `../tests/fixtures/...`. A fixture v1 `tests/fixtures/relatorio-abertura-2026-11-26.json` fica.
- Nunca commitar: `app/lib/nucleo/armazenamento_chave_valor.dart`, `app/test/app/telas/formularios/form_saldo_test.dart`, `app/windows/flutter/generated_*`, `google-services.json`. Commits pequenos, com `git add` de arquivos nomeados.
- Cada frente trabalha só na própria worktree e só nos arquivos de que é dona (tabela "Frentes").
- Comandos: Dart a partir de `app/` (`flutter test …`, `flutter analyze`); Node a partir da raiz (`node --test web_servidor/test/*.test.js`). As frentes rodam `flutter test --exclude-tags golden,vivo`; goldens só na Task I.2.

## Review Focus
1. Avisado `relatorio-fechamento-2026-12-01.json` e chega `relatorio-abertura-2026-12-02.json`: tem que contar como novo no Dart (`maisNovosQue`), no Kotlin (`repetido`) e no Apps Script. Testes nas Tasks 0.2 e P.3; Kotlin na revisão (sem infraestrutura de teste JVM).
2. Hoje só com a abertura: abre a abertura e mostra "Fechamento disponível após ~18h40". Hoje sem nada: abre o principal do dia mais recente, com o seletor daquele dia e sem o aviso. Testes nas Tasks 0.2 e A.1.
3. Campos v2 de tipo errado (`destaques` lista, `pregao` texto, `placarRadar[].variacao` número ou `"−2,40%"` com U+2212, `niveis` lista de números, `especialistas: null`): sem exceção, com o resto do relatório à vista. Testes nas Tasks 0.1 e R.1.
4. Nome de fechamento com `"tipo": "abertura"` no JSON: a identidade é a do nome, há log e os blocos de fechamento aparecem pelo conteúdo. Testes nas Tasks 0.1 e P.1.
5. Índice da 2.17 (avisado = abertura de ontem) e pasta com abertura e fechamento de hoje: os dois entram como novos e a faixa mostra o fechamento. Pasta nova sem índice: nenhum aviso na primeira listagem. Testes nas Tasks P.1 e A.2.

---

## Frentes, donos e ordem

| Etapa | Quem | Arquivos de que é dona | Entrega às outras |
|---|---|---|---|
| **0 (fila, antes de tudo)** | 1 implementador (opus), na `migracao-flutter` | `app/lib/nucleo/relatorios/relatorio.dart`, `app/lib/nucleo/relatorios/selecao.dart`, `app/test/nucleo/relatorio_test.dart`, `app/test/nucleo/relatorios_selecao_test.dart`, `app/test/nucleo/apoio/fixture_relatorio.dart`, `tests/fixtures/relatorio-abertura-2026-12-01.json`, `tests/fixtures/relatorio-fechamento-2026-12-01.json` | Interfaces das Tasks 0.1 e 0.2, congeladas depois do merge |
| **P: pasta e push** (média, pode ser sonnet) | worktree `wt-rel-push` | `app/lib/integracoes/google/relatorios.dart`, `app/lib/app/servicos/locais/relatorios_local.dart`, `app/test/integracoes/google/relatorios_test.dart`, `app/test/app/servicos/relatorios_local_test.dart` (e os irmãos `servicos_isolate_test.dart` e `servicos_web_test.dart` só se citarem a consulta), `app/test/app/estado/push_relatorios_test.dart`, `app/test/app/plataforma/plataforma_push_test.dart`, `ferramentas/apps_script/relatorios_push.gs`, `ferramentas/apps_script/LEIA-ME.md`, `web_servidor/api/push/relatorio.js`, `web_servidor/test/apps_script.test.js`, `web_servidor/test/push.test.js`, `app/android/.../PushRelatorios.kt`, `app/android/.../ServicoPush.kt` | Nada para A e R (contrato só da Etapa 0) |
| **A: aba** (pesada, opus) | worktree `wt-rel-aba` | `app/lib/app/telas/relatorios/tela_relatorios.dart`, `app/lib/app/telas/relatorios/controle_relatorios.dart`, novos `app/lib/app/telas/relatorios/historico_relatorios.dart` e `app/lib/app/telas/relatorios/seletor_dia.dart`, `app/test/app/telas/relatorios/tela_relatorios_test.dart`, `app/test/app/telas/relatorios/controle_relatorios_test.dart`, `app/test/app/apoio/servicos_eco.dart`, `app/test/app/telas/casca_test.dart` | Usa `VistaRelatorio(...)` com o construtor de hoje, sem mudança |
| **R: relatório** (pesada, opus) | worktree `wt-rel-vista` | `vista_relatorio.dart`, `cartao_ativo.dart`, `especialistas_ativo.dart`, `paleta_relatorio.dart` (em `app/lib/app/telas/relatorios/`), novos `selos_relatorio.dart`, `previsoes_ativo.dart`, `fechamento_ativo.dart`, `fechamento_relatorio.dart`, `paineis_relatorio.dart` (mesma pasta), `app/test/app/telas/relatorios/vista_relatorio_test.dart`, novo `app/test/app/telas/relatorios/cartao_ativo_v2_test.dart`, `app/test/app/goldens/telas_golden_test.dart` (só o código; nenhum PNG) | Mantém o construtor de `VistaRelatorio` e a assinatura de `abrirAtivo` |

- **Worktrees** (depois do merge da Etapa 0): `frentes.cmd nova rel-push migracao-flutter`, `frentes.cmd nova rel-aba migracao-flutter`, `frentes.cmd nova rel-vista migracao-flutter`, que criam `D:\.Minhas_Coisas\calculadora DARF\wt-rel-*`. Três frentes, das quais só A e R são pesadas.
- **Ordem dos merges na `migracao-flutter`** (integrador, suíte a cada merge, revisão rápida de integração depois de cada um): **P → R → A**. P primeiro porque é a mais independente e faz os fechamentos entrarem na lista. R antes de A porque A é a que mais mexe no fluxo da aba e se beneficia de testar com a vista nova.
- **Onde esperar conflito:** em código, nenhum, se as posses forem respeitadas. Pontos de atenção: (1) `tela_relatorios_test.dart`/`controle_relatorios_test.dart` (A) usam `servicos_eco.dart` (A), e nenhum outro dono mexe nele; (2) PNGs dos goldens `relatorios_*`: nenhuma frente commita PNG; (3) se R ou A precisar de algo novo no núcleo, **não edita** `relatorio.dart`/`selecao.dart`: cria uma função local no próprio arquivo e registra no relatório para a integração mover.
- **CI de uma frente antes do merge:** `workflow_dispatch` do `release.yml` na branch da frente, sem publicar (push de branch não dispara o CI).

---

## Etapa 0 (fila): contrato do núcleo

### Task 0.1: Modelo v2 e fixtures v2

**Files:**
- Modify: `app/lib/nucleo/relatorios/relatorio.dart`
- Create: `tests/fixtures/relatorio-abertura-2026-12-01.json`, `tests/fixtures/relatorio-fechamento-2026-12-01.json`
- Modify: `app/test/nucleo/apoio/fixture_relatorio.dart`
- Test: `app/test/nucleo/relatorio_test.dart`

**Interfaces:**
- Consumes: nada novo.
- Produces (todos em `relatorio.dart`, públicos):
  - `const int versaoSchemaConhecida = 2;`
  - `enum TipoRelatorio { abertura, fechamento }` e `TipoRelatorio? tipoRelatorioDe(Object? v)` (trim + minúsculas; outro valor → null).
  - `enum PrevisaoConsenso { subida, queda, estavel, dividido, semDados }` e `PrevisaoConsenso? previsaoConsensoDe(Object? v)` (`'sem_dados'` → `semDados`; desconhecido → null).
  - `enum DirecaoPrevista { subida, queda, estavel }` e `DirecaoPrevista? direcaoPrevistaDe(Object? v)`.
  - `enum Coerencia { sim, nao, inconclusivo }` e `Coerencia coerenciaDe(Object? v)` (`'não'` também → `nao`; desconhecido ou null → `inconclusivo`).
  - `enum TipoPrevisao { precoAlvo, analiseTecnica, projecaoResultado, comentario }` e `TipoPrevisao tipoPrevisaoDe(Object? v)` (`preco_alvo`, `analise_tecnica`, `projecao_resultado`, `comentario`; desconhecido → `comentario`).
  - `double? valorDe(Object? v)`: número JSON finito; ou texto pt-BR: tira tudo que não é dígito, `,`, `.`, `+`, `-` ou `−` (U+2212 vira `-`), remove `.` de milhar, `,` vira `.`; ilegível → null.
  - Campos texto-ou-número usam `String? _textoOuNumero(Object? v)`: texto como veio; número com vírgula decimal e 2 casas; `Pregao.volume` inteiro com ponto de milhar.
  - `Preco` + `String? moeda, variacaoSemana, variacaoMes`; `Preco.variacao` e `Indicador.variacao` passam a texto-ou-número.
  - `PrecoExterior` + `String? moeda`.
  - `ItemEspecialista` + `String? analista`, `DirecaoPrevista? direcaoEsperada`.
  - `class PlacarPrevisoes { final int subida, queda, estavel; int get total; static PlacarPrevisoes? deJson(Object? json); }` (mesma regra do `Placar`: três chaves inteiras de 0 a 1.000.000, senão null).
  - `class PrevisaoAnalista { final String? fonte, horizonte, niveis, texto, data, url; final TipoPrevisao tipo; final DirecaoPrevista? direcao; static PrevisaoAnalista? deJson(Object? json); }` (`niveis` em lista vira itens texto-ou-número unidos por `' · '`).
  - `Especialistas` + `String? consensoTexto, fontePlacar, previsaoTexto`, `PrevisaoConsenso? previsaoConsenso`, `PlacarPrevisoes? placarPrevisoes`, `List<String> mudancasRecentes`, `List<PrevisaoAnalista> previsoes`, `double? precoReferenciaValor, alvoMedioValor, alvoMinValor, alvoMaxValor` (via `valorDe` do valor cru), `bool get temDados` (= `consenso != null || placar != null || itens.isNotEmpty`). `precoReferencia`, `alvoMedio`, `alvoMin`, `alvoMax` e `potencialMedio` passam a texto-ou-número.
  - `class Pregao { final String? fechamento, variacao, minima, maxima, volume, volumeVsMedia, motivo; final Direcao direcao; bool get vazio; static Pregao? deJson(Object? json); }`
  - `class ComparacaoManha { final Leitura? leituraManha; final String? consensoManha /* normalizado */, variacaoDia, explicacao; final Coerencia coerente; static ComparacaoManha? deJson(Object? json); }` (`leituraManha` null quando ausente; não cai em neutra).
  - `AtivoRelatorio` + `Pregao? pregao`, `ComparacaoManha? comparacaoManha`, `List<String> proximosEventos` (item texto; item mapa vira `juntar` de `data`, `horario` e `evento` com `' · '`).
  - `class EventoAgenda { final String? horario, evento; final List<String> ativos; static EventoAgenda? deJson(Object? json); }` (sem horário e sem evento → null).
  - `class TermoGlossario { final String termo; final String? explicacao; static TermoGlossario? deJson(Object? json); }` (sem termo → null).
  - `class PainelEspecialistas { final List<String> compra, neutra, venda, dividido, semDados; bool get vazio; static PainelEspecialistas? deJson(Object? json); }` (chave JSON `sem_dados`).
  - `class PainelPrevisoes { final List<String> subida, queda, estavel, dividido, semDados; bool get vazio; static PainelPrevisoes? deJson(Object? json); }`
  - `class VariacaoTicker { final String ticker; final String? variacao; final double? percentual; final Direcao direcao; static VariacaoTicker? deJson(Object? json); }`: `direcao` do JSON quando é `alta`/`queda`/`neutra`; senão pelo sinal de `percentual` (>0 alta, <0 queda, senão neutra); sem ticker → null.
  - `class DestaquesFechamento { final List<VariacaoTicker> maioresAltasIbovespa, maioresBaixasIbovespa, placarRadar; final List<String> aposFechamento; bool get vazio; static DestaquesFechamento? deJson(Object? json); }` (não mapa → null; a ordem do JSON é mantida).
  - `Relatorio`: `tipo` passa a `final TipoRelatorio tipo` (padrão `abertura`); + `List<EventoAgenda> agenda`, `List<TermoGlossario> glossario`, `PainelEspecialistas? painelEspecialistas`, `PainelPrevisoes? painelPrevisoes`, `DestaquesFechamento? destaques`; `bool get versaoNova => schemaVersion > versaoSchemaConhecida`; `static Relatorio deJson(Object? json, {String? dataDoArquivo, TipoRelatorio? tipoDoArquivo})`, com o tipo `tipoRelatorioDe(json['tipo']) ?? tipoDoArquivo ?? TipoRelatorio.abertura`.
  - Em `fixture_relatorio.dart`: `Map<String, Object?> fixtureAberturaV2()` e `Map<String, Object?> fixtureFechamentoV2()` (cópia nova a cada chamada), com os caminhos `../tests/fixtures/relatorio-abertura-2026-12-01.json` e `../tests/fixtures/relatorio-fechamento-2026-12-01.json`.

**Conteúdo das fixtures (sintéticas, schema 2; textos livres a critério, valores abaixo exatos):**
- **Abertura 2026-12-01:** `schemaVersion: 2`, `tipo: "abertura"`, `data: "2026-12-01"`, `geradoEm: "2026-12-01T07:53:00-03:00"`, `titulo: "Relatório de Abertura de Mercado"`, `origemAtivos {planilha "Radar B3", aba "Radar", quantidade 5}`, `avisosTopo: []`, 1 alerta, 2 indicadores, `termometro {positiva 1, mista 1, neutra 2, negativa 1}`, `painelEspecialistas {compra ["PETR4"], neutra [], venda ["VALE3"], dividido ["ITUB4"], sem_dados ["WEGE3","MGLU3"]}`, `painelPrevisoes {subida ["PETR4"], queda ["VALE3"], estavel [], dividido ["ITUB4"], sem_dados ["WEGE3","MGLU3"]}`, `destaques: null`, `agenda` com 2 eventos (`{"horario":"18:30","evento":"Decisão do Copom","ativos":["ITUB4"]}` é o segundo), `glossario` com 2 termos (o primeiro `"Preço-alvo"`), `educacaoRisco`, `aviso`, 1 `fontesCenario`. Ativos:
  1. `PETR4` positiva; `preco {texto "R$ 38,50", valor 38.5, moeda "BRL", data "2026-11-30", variacao "+1,20%", direcao "alta", variacaoSemana "+2,10%", variacaoMes "−3,40%"}`; `precoExterior/pregao/comparacaoManha: null`; `especialistas {consenso "compra", consensoTexto, placar {compra 2, neutra 1, venda 0}, fontePlacar, precoReferencia "R$ 38,50", alvoMedio "R$ 45,00", alvoMin "R$ 40,00", alvoMax "R$ 50,00", potencialMedio "+16,9%", previsaoConsenso "subida", previsaoTexto, placarPrevisoes {subida 2, queda 0, estavel 1}, guiaLeigo, mudancasRecentes ["BTG elevou o alvo de R$ 42 para R$ 48."], itens: 3 (BTG Pactual compra, precoAlvoValor 48, direcaoEsperada "subida", analista "Ana Souza"; XP neutra, direcaoEsperada null, analista null; Safra compra), previsoes: 2}`. A 1ª previsão: `{fonte "BTG Pactual", tipo "preco_alvo", direcao "subida", horizonte "12 meses", niveis ["R$ 48,00"], data "2026-11-27", url "https://exemplo.com/btg"}`; a 2ª: `{fonte "Análise gráfica", tipo "analise_tecnica", direcao "estavel", horizonte "curto prazo", niveis [37, 40], url "javascript:alert(1)"}`. `proximosEventos ["Resultado do 4º tri em 25/02/2026"]`.
  2. `VALE3` negativa; `precoExterior {ticker "VALE", bolsa "NYSE", texto "US$ 10,20", valor 10.2, moeda "USD"}`; `especialistas {consenso "venda", previsaoConsenso "queda", placar {0,1,2}, alvoMedio 52.3, itens 2, previsoes []}`.
  3. `ITUB4` mista; `especialistas {consenso "dividido", previsaoConsenso "dividido", placar {1,0,1}}`.
  4. `WEGE3` neutra; `especialistas: null`, `proximosEventos: []`, `fontes: []`.
  5. `MGLU3` neutra; `preco: null`; `especialistas {consenso "sem_dados", itens [], previsoes [], mudancasRecentes []}`.
- **Fechamento 2026-12-01:** mesmo esqueleto, `tipo: "fechamento"`, `geradoEm: "2026-12-01T18:37:00-03:00"`, `titulo: "Relatório de Fechamento de Mercado"`, `termometro {positiva 1, mista 1, neutra 1, negativa 2}`, `painelPrevisoes: null`, `glossario: []`, `agenda` com 1 evento (`{"horario":"09:00","evento":"IPCA-15","ativos":[]}`), `destaques {maioresAltasIbovespa [{"ticker":"PETR4","variacao":"+3,10%"},{"ticker":"EMBR3","variacao":"+2,80%"},{"ticker":"BBAS3","variacao":2.1}], maioresBaixasIbovespa [{"ticker":"VALE3","variacao":"−2,40%"},{"ticker":"CSNA3","variacao":"-1,90%"}], placarRadar [PETR4 "+3,10%" alta, ITUB4 "+0,40%" alta, WEGE3 "0,00%" neutra, MGLU3 "-1,10%" queda, VALE3 "−2,40%" queda], aposFechamento ["Petrobras divulga a produção de novembro às 19h."]}`. Os mesmos 5 ativos, com:
  - `PETR4` positiva: `pregao {fechamento "R$ 39,69", variacao "+3,10%", direcao "alta", minima "R$ 38,40", maxima "R$ 39,90", volume 45678900, volumeVsMedia "1,8× a média", motivo}`, `comparacaoManha {leituraManha "positiva", consensoManha "compra", variacaoDia "+3,10%", coerente "sim", explicacao}`.
  - `VALE3` negativa: `comparacaoManha {leituraManha "positiva", consensoManha "venda", variacaoDia "−2,40%", coerente "nao"}`.
  - `ITUB4` mista: `comparacaoManha {coerente "inconclusivo"}`.
  - `WEGE3` neutra: `comparacaoManha: null` (fechamento sem comparação), `especialistas: null`.
  - `MGLU3` negativa: `pregao {variacao "-1,10%", direcao "queda"}` (resto null), `comparacaoManha {coerente "talvez"}`.

- [ ] **Step 1: Escrever os testes que falham** em `relatorio_test.dart` (grupo `'schema 2'`):
  - `abertura v2`: `(r.schemaVersion, r.tipo, r.data, r.versaoNova) == (2, TipoRelatorio.abertura, '2026-12-01', false)`; `r.destaques == null`; `r.agenda.length == 2`, `r.agenda[1].ativos == ['ITUB4']`; `r.glossario.first.termo == 'Preço-alvo'`; `r.painelEspecialistas!.semDados == ['WEGE3', 'MGLU3']`, `r.painelPrevisoes!.estavel.isEmpty`.
  - `PETR4 da abertura`: `preco!.variacaoMes == '−3,40%'`, `preco!.moeda == 'BRL'`; `especialistas.previsaoConsenso == PrevisaoConsenso.subida`; `placarPrevisoes == (2, 0, 1)` (campos); `alvoMedioValor == 45.0`, `alvoMinValor == 40.0`, `alvoMaxValor == 50.0`, `precoReferenciaValor == 38.5`; `mudancasRecentes.length == 1`; `itens[0].analista == 'Ana Souza'`, `itens[0].direcaoEsperada == DirecaoPrevista.subida`, `itens[1].direcaoEsperada == null`; `previsoes[0].tipo == TipoPrevisao.precoAlvo`, `previsoes[1].tipo == TipoPrevisao.analiseTecnica`, `previsoes[1].niveis == '37,00 · 40,00'`, `previsoes[1].url == 'javascript:alert(1)'` (o modelo não filtra; a tela filtra); `proximosEventos.length == 1`; `pregao == null`, `comparacaoManha == null`.
  - `VALE3 alvo numérico`: `especialistas.alvoMedio == '52,30'`, `alvoMedioValor == 52.3`; `precoExterior!.moeda == 'USD'`.
  - `ativo sem especialistas`: WEGE3 `especialistas.temDados == false`, `itens.isEmpty`, `previsoes.isEmpty`, `previsaoConsenso == null`. MGLU3 `preco == null`, `consenso == 'sem_dados'`, `temDados == true`.
  - `fechamento v2`: `r.tipo == TipoRelatorio.fechamento`; `r.painelPrevisoes == null`; `r.glossario.isEmpty`; `r.destaques!.placarRadar.map((v) => v.ticker) == ['PETR4','ITUB4','WEGE3','MGLU3','VALE3']`; `placarRadar.last.percentual == -2.4` e `direcao == Direcao.queda`; `maioresAltasIbovespa[2].variacao == '+2,10%'` (ver Desvio da Etapa 0), `percentual == 2.1`, `direcao == Direcao.alta`; `aposFechamento.length == 1`.
  - `pregão e comparação`: PETR4 `pregao!.volume == '45.678.900'`, `pregao!.direcao == Direcao.alta`; `comparacaoManha!.coerente == Coerencia.sim`, `leituraManha == Leitura.positiva`; VALE3 `coerente == Coerencia.nao`; ITUB4 `coerente == Coerencia.inconclusivo` e `leituraManha == null`; WEGE3 `comparacaoManha == null`; MGLU3 `pregao!.fechamento == null`, `pregao!.vazio == false`, `coerente == Coerencia.inconclusivo`.
  - `v1 continua`: fixture 26/11 → `(r.schemaVersion, r.tipo) == (1, TipoRelatorio.abertura)` (substitui a asserção atual da linha 10, que comparava com `'abertura'`), `r.versaoNova == false`, `r.agenda.isEmpty`, `r.destaques == null`, todo ativo com `pregao == null` e `proximosEventos.isEmpty`.
  - `v1 sem tipo`: fixture 26/11 sem a chave `tipo` → `TipoRelatorio.abertura`; com `tipoDoArquivo: TipoRelatorio.fechamento` → `fechamento`. JSON `tipo: "abertura"` com `tipoDoArquivo: fechamento` → `abertura` (o JSON vale no modelo; a divergência é tratada na Task P.1).
  - `schema 3`: fixture de fechamento com `schemaVersion: 3` e uma chave `novidade: {}` → `versaoNova == true` e `destaques!.placarRadar.length == 5`; `schemaVersion: 2` → `versaoNova == false` (a asserção atual da linha 174, que esperava true para 2, passa a usar 3).
  - `tipos errados` (Review Focus 3): fixture de fechamento com `destaques: []`, `ativos[0].pregao: "x"`, `ativos[0].comparacaoManha: 5`, `ativos[0].especialistas.previsoes: {}`, `painelEspecialistas: {compra: "PETR4"}`, `agenda: [1, {"evento": null}]`, `glossario: [{"explicacao": "sem termo"}]` → `destaques == null`, `pregao == null`, `comparacaoManha == null`, `previsoes.isEmpty`, `painelEspecialistas!.compra.isEmpty`, `agenda.isEmpty`, `glossario.isEmpty`, sem exceção.
  - `valorDe`: `valorDe('R$ 1.234,56') == 1234.56`, `valorDe('+18,9%') == 18.9`, `valorDe('−2,3%') == -2.3`, `valorDe(7) == 7.0`, `valorDe('—') == null`, `valorDe(double.nan) == null`.
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/nucleo/relatorio_test.dart`. Esperado: FAIL de compilação (`TipoRelatorio`, `fixtureAberturaV2` indefinidos).
- [ ] **Step 3: Criar as duas fixtures, os helpers e implementar o modelo** com as interfaces acima, no estilo tolerante do arquivo (`_texto`, `_mapa`, `_lista`).
- [ ] **Step 4: Rodar e ver passar.** `flutter test test/nucleo` e `flutter analyze`. Esperado: PASS, sem avisos. Rodar também `flutter test --exclude-tags golden,vivo` (a troca de `Relatorio.tipo` para enum não pode quebrar mais nada).
- [ ] **Step 5: Commit.**
```bash
git add app/lib/nucleo/relatorios/relatorio.dart app/test/nucleo/relatorio_test.dart app/test/nucleo/apoio/fixture_relatorio.dart tests/fixtures/relatorio-abertura-2026-12-01.json tests/fixtures/relatorio-fechamento-2026-12-01.json
git commit -m "Relatórios: modelo do schema 2 (abertura e fechamento) e fixtures sintéticas"
```

> **Desvio da Etapa 0 (Task 0.1)** — nenhuma assinatura mudou; só detalhes de comportamento:
> - `valorDe` lê o **primeiro número** do texto (`[+-−]?\d[\d.]*(,\d+)?`, depois `−`→`-`, sem `.` de milhar, `,`→`.`) em vez de juntar todos os dígitos do texto. Os casos do plano dão o mesmo resultado; a diferença é que `"R$ 56,90 em 26/11"` (o `precoReferencia` real da fixture guia) vale 56.9, e não 56.902611.
> - `_textoOuNumero` e o volume usam `precoTexto`/`fixoPython` (de `formatacao.dart`/`compat/numeros.dart`), porque o `regras_test` proíbe `toStringAsFixed` fora de `compat/`.
> - `Preco.variacaoSemana` e `variacaoMes` também são texto-ou-número (o tipo continua `String?`).
> - Os enums do schema 2 comparam o nome sem caixa e sem `_` (`sem_dados` → `semDados`, `preco_alvo` → `precoAlvo`); por isso `semdados`/`precoalvo` também são aceitos.
> - `app/test/app/telas/relatorios/vista_relatorio_test.dart:536-539` (da frente R) passou de `schemaVersion: 2` para `3` já na Etapa 0, para a suíte continuar verde com `versaoNova` > 2. A frente R já sai com essa mudança.
>
> **Correções da revisão da Etapa 0** (assinaturas públicas iguais):
> - **Ordenar e agrupar sempre por `ResumoRelatorio` (nome do arquivo), nunca por `Relatorio.tipo`/`Relatorio.data`.** O tipo e a data do JSON servem só para o log de divergência.
> - `valorDe`: ponto é milhar só no padrão `\d{1,3}(\.\d{3})+(,\d+)?` (ou quando há vírgula decimal); sem vírgula, fora desse padrão, é decimal (`'0.5'` → 0.5, `'-3.2%'` → -3.2, `'R$ 56.90'` → 56.9, `'1.5%'` → 1.5, `'1.234'` → 1234). O sinal pode vir antes do símbolo: `[+-−]?\s*(?:R\$\s*)?` antes do dígito (`'-R$ 10'` → -10, `'−R$ 1.234,56'` → -1234.56, `'+R$ 10'` → 10).
> - Campos de variação (`variacao` de `Preco`, `PrecoExterior`, `Indicador`, `Pregao` e `VariacaoTicker`; `variacaoSemana`, `variacaoMes`, `variacaoDia`, `potencialMedio` e `ItemEspecialista.potencial`): texto como veio; número vira percentual com sinal (`2.4` → `"+2,40%"`, `-1.5` → `"-1,50%"`, `0` → `"0,00%"`). Campos de preço (`fechamento`, `minima`, `maxima`, `precoReferencia`, `alvoMedio`, `alvoMin`, `alvoMax`) continuam `"38,50"`; `Pregao.volume` inteiro continua `"45.678.900"`.
> - `PrecoExterior.variacao` e `Indicador.valor` também leem texto ou número (número não vira null nem `'—'`; `Indicador.valor` numérico sai como `"128450,50"`).
> - `Pregao.volumeVsMedia`: texto como veio; número com `0 < v < 20` é razão, com uma casa e vírgula (`1.8` → `"1,8× a média"`; inteiro sem casa, `2` → `"2× a média"`); `v ≥ 20`, zero ou negativo vira percentual com sinal (`80` → `"+80,00%"`, `-15` → `"-15,00%"`).

### Task 0.2: Identidade, ordem e agrupamento por (data, tipo)

**Files:**
- Modify: `app/lib/nucleo/relatorios/selecao.dart`
- Test: `app/test/nucleo/relatorios_selecao_test.dart`

**Interfaces:**
- Consumes: `TipoRelatorio` (Task 0.1).
- Produces (em `selecao.dart`):
  - `typedef IdRelatorio = ({String data, TipoRelatorio tipo});`
  - `IdRelatorio? idDoNome(String nome)`; `String? dataDoNome(String nome)` (mantida, `= idDoNome(nome)?.data`); `TipoRelatorio? tipoDoNome(String nome)`.
  - `String nomeRelatorio(String data, TipoRelatorio tipo)` → `'relatorio-${tipo.name}-$data.json'`.
  - `String chaveOrdem(String nome)` → `'AAAA-MM-DD#0'` / `'#1'`, ou `''`.
  - `String rotuloTipo(TipoRelatorio t)` → `'Abertura'` / `'Fechamento'`.
  - `ResumoRelatorio`: construtor igual; novo `TipoRelatorio get tipo => tipoDoNome(nome) ?? TipoRelatorio.abertura`.
  - `ordenarRelatorios`: data decrescente; depois `tipo.index` decrescente; depois nome decrescente.
  - `maisNovosQue(ordenados, avisado)`: `r` entra quando `(r.data, r.tipo.index) > (idDoNome(avisado)?.data ?? '', idDoNome(avisado)?.tipo.index ?? -1)` (comparação por data e depois índice).
  - `escolherRelatorio`: assinatura e regra iguais (com a ordem nova, hoje escolhe o fechamento quando ele existe).
  - `class DiaRelatorios { const DiaRelatorios({required this.data, this.abertura, this.fechamento}); final String data; final ResumoRelatorio? abertura, fechamento; ResumoRelatorio get principal; ResumoRelatorio? doTipo(TipoRelatorio t); }` (`principal` = `fechamento ?? abertura!`).
  - `List<DiaRelatorios> agruparPorDia(List<ResumoRelatorio> ordenados, {TipoRelatorio? tipo})`: um item por data, data decrescente; com `tipo`, só os dias que têm aquele tipo, e só ele preenchido.
  - `DiaRelatorios? diaDe(List<ResumoRelatorio> itens, String data)`.

- [ ] **Step 1: Escrever os testes que falham** (`relatorios_selecao_test.dart`):
  - `idDoNome`: `'relatorio-fechamento-2026-12-01.json'` → `(data: '2026-12-01', tipo: TipoRelatorio.fechamento)`; `'relatorio-abertura-2026-02-30.json'`, `'relatorio-Fechamento-2026-12-01.json'`, `'relatorio-fechamento-2026-12-01.json.bak'` e `'relatorio-outro-2026-12-01.json'` → null; `dataDoNome` do fechamento → `'2026-12-01'`.
  - `chaveOrdem`: abertura → `'2026-12-01#0'`, fechamento → `'2026-12-01#1'`, `'x'` → `''`; `nomeRelatorio('2026-12-01', TipoRelatorio.fechamento) == 'relatorio-fechamento-2026-12-01.json'`.
  - `ordem`: com F01, A01, A02 e F30/11 embaralhados → `[A02, F01, A01, F30]`.
  - `mais novos entre tipos` (Review Focus 1): avisado `F01` → em `[A02, F01, A01]` só `A02`; avisado `A01` → `[A02, F01]`; avisado `''` → todos.
  - `escolher hoje`: hoje `'2026-12-01'` com A01 e F01 → F01, `ehHoje` true; só A01 → A01; hoje `'2026-12-02'` sem itens do dia → o primeiro da lista, `ehHoje` false.
  - `agrupar`: `[A02, F01, A01, F30]` → 3 dias (`02` só abertura, `01` com os dois e `principal == F01`, `30` só fechamento); com `tipo: fechamento` → dias `01` e `30`, e `doTipo(abertura) == null` no dia `01`; com `tipo: abertura` → `02` e `01`.
  - `ResumoRelatorio.tipo`: nome de fechamento → `fechamento`; nome fora do padrão → `abertura`.
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/nucleo/relatorios_selecao_test.dart`. Esperado: FAIL (`idDoNome` indefinido).
- [ ] **Step 3: Implementar em `selecao.dart`** com as assinaturas acima; regex dos dois prefixos; a validação de data real continua `_dataReal`.
- [ ] **Step 4: Rodar e ver passar.** `flutter test --exclude-tags golden,vivo` e `flutter analyze`. Esperado: PASS. Os testes da aba, do cache e do push que hoje passam continuam passando, porque o padrão da Drive ainda traz só a abertura.
- [ ] **Step 5: Commit e merge.**
```bash
git add app/lib/nucleo/relatorios/selecao.dart app/test/nucleo/relatorios_selecao_test.dart
git commit -m "Relatórios: identidade por data e tipo, ordem e agrupamento por dia"
```
Revisão (`revisor`) da Etapa 0 inteira antes de criar as worktrees. Depois disso, `relatorio.dart` e `selecao.dart` ficam congelados para as frentes.

---

## Frente P: pasta e push

### Task P.1: Listagem do Drive e cache com os dois tipos

**Files:**
- Modify: `app/lib/integracoes/google/relatorios.dart:1,9-10`, `app/lib/app/servicos/locais/relatorios_local.dart:1,25-42,302-305,427`
- Test: `app/test/integracoes/google/relatorios_test.dart`, `app/test/app/servicos/relatorios_local_test.dart`

**Interfaces:**
- Consumes: `idDoNome`, `TipoRelatorio`, `Relatorio.deJson(..., tipoDoArquivo:)`, `ResumoRelatorio.tipo`, `ordenarRelatorios`, `maisNovosQue`.
- Produces: `consultaRelatorios` com o texto exato das Global Constraints; `RelatoriosLocal` com a mesma API pública de hoje.

- [ ] **Step 1: Escrever os testes que falham.**
  - `relatorios_test.dart`: a asserção da consulta exata (`:65`) passa a esperar o texto novo.
  - `relatorios_local_test.dart`:
    - `lista abertura e fechamento`: a fonte falsa traz A01, F01 e A30 → `visao.itens.map((i) => i.nome)` = `[F01, A01, A30]`; `visao.nomeAtual == F01` com hoje `2026-12-01`.
    - `hoje mantém os dois no cache`: `limiteConteudo: 1`, pasta com F01, A01 e mais 3 dias antigos → os conteúdos `relatorios/<F01>` e `relatorios/<A01>` existem no disco depois do `atualizar`.
    - `novos entre tipos` (Review Focus 5): índice gravado no formato da 2.17 com `avisado: 'relatorio-abertura-2026-11-30.json'` e pasta com A30, A01 e F01 → `visao.novos.map((r) => r.nome)` = `[F01, A01]`; índice vazio e a mesma pasta → `novos` vazio e `avisado == F01` gravado.
    - `marcarAvisados grava o fechamento`: depois de `marcarAvisados`, o índice tem `avisado == F01`.
    - `campos v2 contam como relatório`: o JSON `{ "destaques": {} }` (só uma chave nova) não é marcado inválido.
    - `tipo divergente` (Review Focus 4): F01 cujo conteúdo é a fixture de abertura v2 → abre; `r.tipo == TipoRelatorio.abertura`; o `registrar` recebeu uma linha com `'diverge do nome'`; a entrada não fica `invalido`.
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/integracoes/google/relatorios_test.dart test/app/servicos/relatorios_local_test.dart`. Esperado: FAIL na consulta, no cache de hoje e na divergência.
- [ ] **Step 3: Implementar.** A consulta nova. `_camposRelatorio` + `agenda`, `glossario`, `painelEspecialistas`, `painelPrevisoes`, `destaques`. `manter` com todos os itens de `hoje` (`ordenados.where((r) => r.data == hoje)`). `_baixar` e `_conteudo` passam `tipoDoArquivo: idDoNome(nome)?.tipo`. Em `_baixar`, se `r.tipo != id.tipo` ou `r.data != id.data`, `registrar('Tipo/data de $nome diverge do nome: JSON ${r.tipo.name} ${r.data}')`. `limiteConteudo` continua 10. Comentários de cabeçalho: "relatórios (abertura e fechamento)".
- [ ] **Step 4: Rodar e ver passar.** `flutter test --exclude-tags golden,vivo` e `flutter analyze`. Esperado: PASS. Se `servicos_isolate_test.dart` ou `servicos_web_test.dart` citarem a consulta antiga, atualizar só essa asserção.
- [ ] **Step 5: Commit.** `git add` dos arquivos acima; mensagem "Relatórios: pasta e cache com abertura e fechamento".

### Task P.2: Servidor aceita os dois prefixos

**Files:**
- Modify: `web_servidor/api/push/relatorio.js:6,17`
- Test: `web_servidor/test/push.test.js`

**Interfaces:**
- Produces: `POST /api/push/relatorio` aceita `{nome}` com `relatorio-(abertura|fechamento)-AAAA-MM-DD.json`; payload FCM igual.

- [ ] **Step 1: Escrever os testes que falham:** `aceita fechamento`: POST com `relatorio-fechamento-2026-12-01.json` → 204, e o FCM falso recebe `data` igual a `{tipo: 'relatorio', v: '1', nome: 'relatorio-fechamento-2026-12-01.json'}`. `recusa`: `relatorio-fechamento-2026-02-30.json`, `relatorio-Fechamento-2026-12-01.json`, `relatorio-fechamentos-2026-12-01.json` e `relatorio-fechamento-2026-12-01` → 400 `{erro: 'nome'}`.
- [ ] **Step 2: Rodar e ver falhar.** `node --test web_servidor/test/push.test.js`. Esperado: FAIL em `aceita fechamento`.
- [ ] **Step 3: Implementar:** `NOME = /^relatorio-(abertura|fechamento)-(\d{4})-(\d{2})-(\d{2})\.json$/` e o destructuring de `nomeValido` pulando o grupo do tipo.
- [ ] **Step 4: Rodar e ver passar.** `node --test web_servidor/test/*.test.js`. Esperado: PASS.
- [ ] **Step 5: Commit.** "Push: servidor aceita o relatório de fechamento".

### Task P.3: Apps Script com controle por tipo

**Files:**
- Modify: `ferramentas/apps_script/relatorios_push.gs` (inteiro), `ferramentas/apps_script/LEIA-ME.md`
- Test: `web_servidor/test/apps_script.test.js`

**Interfaces (funções puras no topo do `.gs`, testadas em Node pelo `vm`):**
- `tipoDoNome(nome) -> 'abertura' | 'fechamento' | null` (null também para data inexistente); `nomeValido(nome) -> boolean`.
- `chaveDoNome(nome) -> 'AAAA-MM-DD#0' | 'AAAA-MM-DD#1' | ''`.
- `maiorNome(nomes, tipo) -> string` (o maior nome válido daquele tipo, ou `''`).
- `novosRelatorios(nomes, ultimos) -> string[]`: `ultimos = {abertura: string|null, fechamento: string|null}`. Para cada tipo com último preenchido, os nomes válidos do tipo maiores que ele (texto); tipo sem último não contribui; sem repetição; ordenados por `chaveDoNome` crescente.
- `propriedadeDoTipo(tipo) -> 'ULTIMO_ABERTURA' | 'ULTIMO_FECHAMENTO'`; `sentinela(tipo) -> 'relatorio-' + tipo + '-0000-00-00.json'`.
- Serviços do Google (não testados): `nomesRecentes()` com `(title contains 'relatorio-abertura-' or title contains 'relatorio-fechamento-')` e 3 dias; `lerUltimos(props)` (sem `ULTIMO_ABERTURA` e com `ULTIMO_NOME`, grava `ULTIMO_ABERTURA = ULTIMO_NOME`); `inicializarPorTipo()` (trava; grava nas duas propriedades `maiorNome(nomes, tipo) || sentinela(tipo)`; não envia); `verificarRelatorios()` (tipo sem propriedade: grava o maior ou a sentinela e não envia daquele tipo nesta execução; envia os `novosRelatorios` em ordem; 204/400 gravam a propriedade do tipo do nome; outra resposta para).

- [ ] **Step 1: Escrever os testes que falham** (reescrever o arquivo para a API nova, mantendo os casos atuais de nome inválido):
  - `n = (t, d) => 'relatorio-' + t + '-' + d + '.json'`.
  - `tipoDoNome(n('fechamento','2026-12-01')) === 'fechamento'`; `tipoDoNome(n('fechamento','2026-02-30')) === null`; `chaveDoNome(n('abertura','2026-12-02')) === '2026-12-02#0'`.
  - `maiorNome([A01, F01, A02, 'x'], 'fechamento') === F01`; `maiorNome([A01], 'fechamento') === ''`.
  - `entre tipos` (Review Focus 1): `novosRelatorios([F01, A02], {abertura: A01, fechamento: F01})` → `[A02]`; `novosRelatorios([A01, F01, A02, F02], {abertura: A01, fechamento: F30})` → `[F01, A02, F02]`.
  - `tipo sem último não envia`: `novosRelatorios([F01], {abertura: A30, fechamento: null})` → `[]`.
  - `ignora inválidos e repetidos`: nomes com `.bak`, data `02-30`, `../`, prefixo `Fechamento` e F01 duas vezes → só um F01.
  - `propriedadeDoTipo('fechamento') === 'ULTIMO_FECHAMENTO'`; `sentinela('abertura') === 'relatorio-abertura-0000-00-00.json'`.
- [ ] **Step 2: Rodar e ver falhar.** `node --test web_servidor/test/apps_script.test.js`. Esperado: FAIL (`tipoDoNome` indefinida).
- [ ] **Step 3: Implementar o `.gs`** (ES5, `var`, como hoje) e atualizar o `LEIA-ME.md`: título "Push dos relatórios (abertura e fechamento)"; propriedades `ULTIMO_ABERTURA` e `ULTIMO_FECHAMENTO` no lugar de `ULTIMO_NOME`; passo 9 passa a executar `inicializarPorTipo`; passo 11 (teste ponta a ponta) com `ULTIMO_FECHAMENTO`; seção nova **"Atualizar da 2.17 para a 2.18"** com os passos 1 a 4 de "Depende do dono" do spec (colar depois da release, fora das janelas 7h45–8h05 e 18h30–18h50, executar `inicializarPorTipo`, conferir as propriedades, não mexer no acionador, `ULTIMO_NOME` pode ser apagado).
- [ ] **Step 4: Rodar e ver passar.** `node --test web_servidor/test/*.test.js`. Esperado: PASS.
- [ ] **Step 5: Commit.** "Push: Apps Script avisa abertura e fechamento com controle por tipo".

### Task P.4: Android: os dois tipos, sem repetição e sem colisão de id

**Files:**
- Modify: `app/android/app/src/main/kotlin/io/github/joaogabrielot/calculadoradarf/PushRelatorios.kt:18-31,73-84,97-116,118-157`, `.../ServicoPush.kt:8-31`
- Test: `app/test/app/estado/push_relatorios_test.dart` (lado Dart), `app/test/app/plataforma/plataforma_push_test.dart`

**Interfaces:**
- Produces (Kotlin, em `PushRelatorios`):
  - `data class IdRelatorio(val ano: Int, val mes: Int, val dia: Int, val fechamento: Boolean)`.
  - `fun idDoNome(nome: String): IdRelatorio?` (regex dos dois prefixos e a validação de data de hoje), no lugar de `dataDoNome`.
  - `fun chaveOrdem(nome: String): String` → `"AAAA-MM-DD#0"` / `"#1"`, ou `""`.
  - `repetido(pasta, nome)`: `chaveOrdem(nome) <= chaveOrdem(avisado) || chaveOrdem(nome) <= chaveOrdem(ultimo)`, (chave vazia de um índice ausente nunca bloqueia, porque toda chave válida é maior que `""`; nome inválido nunca chega aqui, porque o `ServicoPush` já descartou).
  - `gravarNotificado`: só grava se `chaveOrdem(nome) > chaveOrdem(ultimo)`.
  - `fun notificar(contexto: Context, nome: String, id: IdRelatorio): Boolean`: título por tipo; texto igual; canal com a descrição nova; `val idNotificacao = (id.ano * 10000 + id.mes * 100 + id.dia) * 10 + (if (id.fechamento) 1 else 0)`, usado no `notify` e no `requestCode`.
  - `relatorioDoIntent` valida com `idDoNome`.
- [ ] **Step 1: Escrever os testes Dart que falham:** em `push_relatorios_test.dart`, `toque de fechamento abre a aba com o nome`: `abrirRelatorioDaNotificacao('relatorio-fechamento-2026-12-01.json')` → `relatorioPedido` igual ao nome e `aba == Aba.relatorios`. Em `plataforma_push_test.dart`, `relatorioNovo de fechamento chega ao Dart`: a chamada de canal com o nome de fechamento chama `aoRelatorioNovo` com ele. (Os dois devem passar já, porque a ponte não depende do prefixo; ficam como trava de regressão.)
- [ ] **Step 2: Rodar.** `flutter test test/app/estado/push_relatorios_test.dart test/app/plataforma/plataforma_push_test.dart`. Esperado: PASS (trava). Se falhar, a ponte depende do prefixo: parar e reportar.
- [ ] **Step 3: Implementar o Kotlin** com as interfaces acima; comentários "relatório novo (abertura ou fechamento)".
- [ ] **Step 4: Verificar a compilação.** `flutter build apk --debug` em `app/` (agente `terminal`). Esperado: build OK. Se faltar `google-services.json` localmente, rodar o `workflow_dispatch` do `release.yml` na branch `wt-rel-push` (sem publicar) e conferir o job Android (`monitor-ci`, no máximo uma consulta a cada 10 minutos). Conferir na revisão, com o caso do Review Focus 1, que `chaveOrdem("relatorio-abertura-2026-12-02.json") > chaveOrdem("relatorio-fechamento-2026-12-01.json")`.
- [ ] **Step 5: Commit.** "Push: Android notifica abertura e fechamento com id por tipo".

---

## Frente A: aba

### Task A.1: Seletor do dia e "hoje"

**Files:**
- Create: `app/lib/app/telas/relatorios/seletor_dia.dart`
- Modify: `app/lib/app/telas/relatorios/tela_relatorios.dart:24-26,166-240`, `app/lib/app/telas/relatorios/controle_relatorios.dart`
- Test: `app/test/app/telas/relatorios/tela_relatorios_test.dart`, `app/test/app/telas/relatorios/controle_relatorios_test.dart`, `app/test/app/apoio/servicos_eco.dart`

**Interfaces:**
- Consumes: `DiaRelatorios`, `diaDe`, `rotuloTipo`, `ResumoRelatorio.tipo`, `TipoRelatorio` (Etapa 0).
- Produces:
  - `ControleRelatorios`: `DiaRelatorios? get diaAberto` (`diaDe(visao.itens, itemAberto.data)`); `Future<void> abrirTipo(TipoRelatorio tipo)` (abre `diaAberto?.doTipo(tipo)` pelo `abrir` de hoje; tipo ausente não faz nada).
  - `class SeletorDia extends StatelessWidget { const SeletorDia({super.key, required this.dia, required this.tipoAberto, required this.ehHoje, required this.aoEscolher}); final DiaRelatorios dia; final TipoRelatorio tipoAberto; final bool ehHoje; final ValueChanged<TipoRelatorio> aoEscolher; }`, com a chave `seletor-dia` na raiz. Dia com os dois tipos: `Segmentado<TipoRelatorio>` com as opções `seletor-abertura` / `seletor-fechamento`. Com um só: `Selo` do tipo e, se `ehHoje && dia.fechamento == null`, o texto `textoFechamentoPendente` (chave `fechamento-pendente`). Título "Relatórios de hoje" quando `ehHoje`; senão `dataPorExtenso(dia.data)`.
  - Constantes em `seletor_dia.dart`: `const textoFechamentoPendente = 'Fechamento disponível após ~18h40';`.
  - `textoHojeIndisponivel` novo (Global Constraints) e "Mostrando os relatórios de …".
- [ ] **Step 1: Escrever os testes que falham** (`servicos_eco.dart` ganha os itens e conteúdos de A01/F01 a partir das fixtures v2):
  - `hoje com os dois`: hoje `2026-12-01`, itens F01 e A01 → `seletor-dia` com `seletor-abertura` e `seletor-fechamento`; o aberto é F01 (título "Relatório de Fechamento de Mercado" à vista); tocar `seletor-abertura` abre A01 (título "Relatório de Abertura de Mercado").
  - `hoje só abertura` (Review Focus 2): itens A01 e F30 → aberto A01; `find.text('Fechamento disponível após ~18h40')` encontrado uma vez; sem `Segmentado` no seletor.
  - `hoje sem nada`: hoje `2026-12-02`, itens F01 e A01 → cartão com o `textoHojeIndisponivel` novo e "Mostrando os relatórios de Terça-feira, 1 de dezembro de 2026"; seletor do dia 01 sem `fechamento-pendente`; aberto F01.
  - `dia antigo pelo histórico`: abrir A30 (só abertura) → seletor com o título da data de 30/11, sem `fechamento-pendente`.
  - Atualizar a constante `textoHojeIndisponivel` no topo do teste (`:29`).
  - `controle_relatorios_test`: `abrirTipo(fechamento)` com A01 aberto → `nomeAberto == F01`; `abrirTipo(fechamento)` num dia sem fechamento → nada muda e nenhum pedido ao serviço.
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/app/telas/relatorios`. Esperado: FAIL (`seletor-dia` não encontrado).
- [ ] **Step 3: Implementar.** `SeletorDia` entra como o primeiro item de `topo` em `_Principal`, quando há relatório aberto e `controle.diaAberto != null`, com `ehHoje: controle.diaAberto!.data == visao.hoje`.
- [ ] **Step 4: Rodar e ver passar.** `flutter test --exclude-tags golden,vivo` e `flutter analyze`. Esperado: PASS.
- [ ] **Step 5: Commit.** "Relatórios: seletor Abertura/Fechamento do dia e aviso do fechamento pendente".

### Task A.2: Histórico agrupado, filtro por tipo e faixa por tipo

**Files:**
- Create: `app/lib/app/telas/relatorios/historico_relatorios.dart` (recebe `_ItemRelatorio`, `_lista`, `_ChipsPeriodo` e `_tituloLista`, que saem de `tela_relatorios.dart`)
- Modify: `app/lib/app/telas/relatorios/tela_relatorios.dart:110-162,322-599`, `app/lib/app/telas/relatorios/controle_relatorios.dart:67-74`
- Test: `app/test/app/telas/relatorios/tela_relatorios_test.dart`, `app/test/app/telas/relatorios/controle_relatorios_test.dart`, `app/test/app/telas/casca_test.dart` (só se citar "Anteriores")

**Interfaces:**
- Consumes: `agruparPorDia`, `DiaRelatorios`, `filtrarPorPeriodo`, `rotuloTipo`.
- Produces:
  - `ControleRelatorios`: `TipoRelatorio? tipoLista` (null = Todos) e `void definirTipoLista(TipoRelatorio? tipo)`, como `periodoDias`.
  - Em `historico_relatorios.dart`: `const tituloHistorico = 'Histórico';`; `class ListaHistorico extends StatelessWidget { const ListaHistorico({super.key, required this.controle, required this.visao, this.rolagem, this.padding, this.antes}); }`; `class FiltrosHistorico extends StatelessWidget { const FiltrosHistorico(this.controle, {super.key}); }` (período + tipo empilhados); `String textoHistoricoVazio(int? dias, TipoRelatorio? tipo)`.
  - Linha do dia: chave `item-relatorio-<data>`; selos `selo-relatorio-<data>-abertura` / `-fechamento` (o aberto marcado com a borda `navAtivo` de hoje); termômetro do `principal` (ou do tipo filtrado).
  - `Segmentado<TipoRelatorio?>` compacto com a chave `tipo-relatorios` e as opções `tipo-todos`, `tipo-abertura`, `tipo-fechamento`.
- [ ] **Step 1: Escrever os testes que falham:**
  - `agrupado`: itens F01, A01, A30, F27, A27 → 3 linhas (`item-relatorio-2026-12-01`, `-11-30`, `-11-27`); a linha 01 tem os dois selos e a 30 só `selo-relatorio-2026-11-30-abertura`.
  - `selo abre o tipo`: tocar `selo-relatorio-2026-11-27-fechamento` → `nomeAberto == F27`; tocar a linha fora dos selos → o principal (F27).
  - `filtro por tipo` (Review Focus 2): tocar `tipo-fechamento` → linhas 01 e 27 (a 30 some) e nenhum selo de abertura; `tipo-abertura` → 01, 30 e 27, sem selo de fechamento; `tipo-todos` volta.
  - `filtro com período`: hoje `2026-12-01`, `periodo-7` e `tipo-fechamento` → linhas 01 e 27; hoje `2026-12-10` (corte 03/12), `periodo-7` e `tipo-fechamento` → `periodo-vazio` com "Nenhum relatório de fechamento neste período"; `periodo-todos` com itens só de abertura e `tipo-fechamento` → "Nenhum relatório de fechamento".
  - `textos`: `find.text('Histórico')` no PC (título) e no celular (botão); "Relatórios anteriores" e "Anteriores" não aparecem mais (atualizar os testes atuais `:183-199`, `:614-619`, `:739`).
  - `faixa por tipo` (Review Focus 5): `relatoriosNovos` = `[F01, A01]` com `geradoEm` `2026-12-01T18:37:00-03:00` → faixa "Novo relatório de fechamento: Terça-feira, 1 de dezembro de 2026, gerado às 18:37"; "Abrir" abre F01 e dispensa os dois.
  - `controle`: `definirTipoLista(TipoRelatorio.abertura)` notifica uma vez; repetir o mesmo valor não notifica.
  - Continuam passando sem mudança de asserção: pedido da notificação, Atualizar, período, troca de conta, carteira.
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/app/telas/relatorios test/app/telas/casca_test.dart`. Esperado: FAIL.
- [ ] **Step 3: Implementar.** A lista usa `agruparPorDia(filtrarPorPeriodo(visao.itens, periodoDias, hoje), tipo: tipoLista)` num `ListView.builder` preguiçoso, como hoje. A faixa usa `rotuloTipo(novo.tipo).toLowerCase()`.
- [ ] **Step 4: Rodar e ver passar.** `flutter test --exclude-tags golden,vivo` e `flutter analyze`. Esperado: PASS. Sem overflow a 360, 840 e 1366 px nos testes de tela.
- [ ] **Step 5: Commit.** "Relatórios: histórico agrupado por dia com filtro por tipo e faixa por tipo".

---

## Frente R: relatório

### Task R.1: Selos e blocos novos no cartão do ativo

**Files:**
- Create: `app/lib/app/telas/relatorios/selos_relatorio.dart`, `app/lib/app/telas/relatorios/previsoes_ativo.dart`, `app/lib/app/telas/relatorios/fechamento_ativo.dart`
- Modify: `app/lib/app/telas/relatorios/cartao_ativo.dart:80-200`, `app/lib/app/telas/relatorios/especialistas_ativo.dart`
- Test: Create `app/test/app/telas/relatorios/cartao_ativo_v2_test.dart`

**Interfaces:**
- Consumes: modelo v2 (Task 0.1), `consensoDe` / `Consenso` (`destaques.dart`), `corLeitura`, `Selo`, `linkSeguro`, `LinkRelatorio`.
- Produces:
  - `selos_relatorio.dart`: `Widget seloConsenso(Consenso c, {Key? key})` ("Compra" / "Manter" / "Venda" / "Dividido" como `SeloLeitura` positiva/neutra/negativa/mista; `semDados` → `SeloContorno('Sem recomendação')`); `Widget? seloPrevisao(PrevisaoConsenso? p, {Key? key})` (null para `semDados` e null); `Widget seloCoerencia(Coerencia c, {Key? key})`; `class SeloContorno extends StatelessWidget { const SeloContorno(this.texto, {super.key}); }` (borda de 1 px `corLeitura(context, Leitura.neutra)`, fundo transparente, mesmo tamanho do `Selo`); `String setaPrevista(DirecaoPrevista? d)` (`'▲'`, `'▼'`, `'■'`, `''`); `String rotuloTipoPrevisao(TipoPrevisao t)`. Todos com `Semantics(label: 'Consenso das casas: …' / 'Previsão das casas: …')`.
  - `previsoes_ativo.dart`: `class PrevisoesAtivo extends StatelessWidget { const PrevisoesAtivo(this.ticker, this.previsoes, {super.key, required this.aoAbrirLink}); }`, com a chave `previsoes-<ticker>` e o rótulo `const textoPrevisaoTerceiros = 'Previsão de terceiros, não garantia.';`.
  - `fechamento_ativo.dart`: `class PregaoAtivo` (chave `pregao-<ticker>`, some se `pregao.vazio`) e `class ComparacaoManhaAtivo` (chave `comparacao-manha-<ticker>`).
  - `especialistas_ativo.dart`: `class ReguaAlvos extends StatelessWidget { const ReguaAlvos(this.ticker, this.especialistas, {super.key, this.precoAtual}); static bool desenhavel(Especialistas e, double? precoAtual); }` (chave `regua-<ticker>`; preço = `precoReferenciaValor ?? precoAtual`); `class MudancasRecentes` (chave `mudancas-<ticker>`, caixa âmbar, título "Mudanças recentes"); `CasaEspecialista` mostra também o analista e a `setaPrevista(direcaoEsperada)`.
  - `CartaoAtivo`: cabeçalho com `seloConsenso` (só se `especialistas.temDados`, chave `consenso-<ticker>`) e `seloPrevisao` (chave `previsao-<ticker>`); campo "O que dizem os especialistas"; ordem dos campos do spec, item 8. Construtor sem mudança.
- [ ] **Step 1: Escrever os testes que falham** (`cartao_ativo_v2_test.dart`, montando `CartaoAtivo` com ativos das fixtures v2 nos temas `claro` e `carteira`):
  - `selos do cabeçalho`: PETR4 → `consenso-PETR4` com "Compra", `previsao-PETR4` com "▲ Subida"; VALE3 → "Venda" e "▼ Queda"; ITUB4 → "Dividido" e "Previsões divididas"; MGLU3 → "Sem recomendação" (um `SeloContorno`) e sem `previsao-MGLU3`; WEGE3 → sem `consenso-WEGE3` e sem `previsao-WEGE3`.
  - `cores`: no tema claro, o texto "Compra" tem a cor `Color(0xFF1B7F3B)`, "Venda" `Color(0xFFB3261E)`, "Dividido" `Color(0xFFB06000)`; no tema carteira, "Compra" usa `CoresApp.de(context).alta`.
  - `especialistas`: PETR4 → `find.text('O que dizem os especialistas')`; `regua-PETR4` presente (38,5 / 40 / 45 / 50); `mudancas-PETR4` com "BTG elevou o alvo de R$ 42 para R$ 48."; VALE3 → sem `regua-VALE3` (sem min/máx) e com a comparação em texto quando houver alvo médio; WEGE3 → nenhum campo de especialistas.
  - `previsões`: PETR4 → `previsoes-PETR4` com "Previsão de terceiros, não garantia.", "Preço-alvo", "Análise técnica", "12 meses", "37,00 · 40,00"; o link "BTG Pactual" abre `https://exemplo.com/btg` (callback) e a 2ª previsão (`javascript:`) não vira link; VALE3 (`previsoes: []`) → sem `previsoes-VALE3` e sem o rótulo.
  - `fechamento`: PETR4 do fechamento → `pregao-PETR4` com "R$ 39,69", "R$ 38,40", "R$ 39,90", "45.678.900", "1,8× a média"; `comparacao-manha-PETR4` com "Coerente"; VALE3 → "Não coerente"; MGLU3 → "Inconclusivo"; WEGE3 → sem `comparacao-manha-WEGE3`; abertura PETR4 → sem `pregao-PETR4`.
  - `preço`: PETR4 da abertura mostra "Semana: +2,10%" e "Mês: −3,40%".
  - `tipos errados` (Review Focus 3): ativo montado de mapa com `pregao: "x"`, `especialistas: {previsoes: {}, mudancasRecentes: "y"}` → monta sem exceção e sem `pregao-*`, `previsoes-*`, `mudancas-*`.
  - `v1 igual`: fixture 26/11 → nenhum `consenso-*`, `previsao-*`, `regua-*`, `previsoes-*`, `pregao-*`; o campo continua com o título novo "O que dizem os especialistas" onde antes era "Especialistas" (atualizar o `vista_relatorio_test.dart` se ele procurar 'Especialistas').
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/app/telas/relatorios/cartao_ativo_v2_test.dart`. Esperado: FAIL.
- [ ] **Step 3: Implementar** os widgets acima. A régua é uma `Row`/`Stack` com a faixa min–máx, um marcador do preço e um do alvo médio, com os rótulos "Último preço", "Alvo médio" e "Faixa dos alvos" e o potencial em selo (positivo → `Leitura.positiva`, negativo → `negativa`).
- [ ] **Step 4: Rodar e ver passar.** `flutter test --exclude-tags golden,vivo` e `flutter analyze`. Esperado: PASS; sem overflow com o cartão a 360 px.
- [ ] **Step 5: Commit.** "Relatórios: selos de consenso e previsão, especialistas com régua, previsões e pregão no cartão".

### Task R.2: Vista: painéis, fechamento, agenda e glossário

**Files:**
- Create: `app/lib/app/telas/relatorios/paineis_relatorio.dart`, `app/lib/app/telas/relatorios/fechamento_relatorio.dart`
- Modify: `app/lib/app/telas/relatorios/vista_relatorio.dart:75-200,225-262`
- Test: `app/test/app/telas/relatorios/vista_relatorio_test.dart`, `app/test/app/goldens/telas_golden_test.dart` (só código)

**Interfaces:**
- Consumes: modelo v2, `abrirAtivo` (assinatura atual), `ordenarParaExibicao`, os selos da Task R.1.
- Produces:
  - `paineis_relatorio.dart`: `class PaineisRelatorio` (chave `secao-paineis`; recebe `PainelEspecialistas?`, `PainelPrevisoes?`, a lista ordenada de ativos e `void Function(int indice) aoAbrir`; chip de ticker com a chave `painel-<grupo>-<ticker>`, ex.: `painel-compra-PETR4`, `painel-subida-PETR4`); `class AgendaRelatorio` (chave `secao-agenda`); `Future<void> abrirGlossario(BuildContext context, List<TermoGlossario> termos)` (diálogo no PC, folha no celular; conteúdo com a chave `glossario`).
  - `fechamento_relatorio.dart`: `class PlacarRadar` (chave `secao-placar-radar`; barra com a chave `barra-<ticker>`); `class IbovespaFechamento` (chave `secao-ibovespa`); `class AposFechamento` (chave `secao-apos-fechamento`).
  - `_Cabecalho`: selo do tipo ("Abertura" / "Fechamento", `rotuloTipo(r.tipo)`) e `BotaoIcone` `glossario-abrir` (`Icons.help_outline`, dica "Glossário"), só com `r.glossario.isNotEmpty`. O aviso `versao-nova` já segue `versaoNova`.
  - Ordem dos blocos: spec, item 9. Construtor de `VistaRelatorio` sem mudança.
  - `telas_golden_test.dart`: `_visaoRelatorios({bool guia = false, bool v2 = false, bool fechamento = false})`; com `v2`, hoje `2026-12-01` e os itens F01, A01, A30, F27, A27, com `atual` sendo a fixture de fechamento (ou de abertura, com `fechamento: false`). Variantes novas: `('fechamento', 'secao-placar-radar')`, `('cartao_fechamento', 'grade-PETR4')` (sobre a visão de fechamento) e `('cartao_v2', 'grade-PETR4')` (sobre a abertura v2), nos 4 temas exceto `moderno` (regra atual) e nos 2 tamanhos. **Não gerar PNG nesta frente.**
- [ ] **Step 1: Escrever os testes que falham** (`vista_relatorio_test.dart`):
  - `abertura v2`: `secao-paineis` com `painel-compra-PETR4`, `painel-venda-VALE3`, `painel-subida-PETR4`; grupo vazio (Manter) sem título; tocar `painel-compra-PETR4` abre o ativo PETR4 (`relatorio-ativo` com "PETR4"), e ‹ › navegam pela lista da grade sem filtros; `secao-agenda` com "Agenda de hoje" e "Decisão do Copom"; sem `secao-placar-radar`; `glossario-abrir` presente e, ao tocar, `glossario` com "Preço-alvo"; selo "Abertura" no cabeçalho.
  - `fechamento v2`: `secao-placar-radar` com as 5 barras na ordem PETR4, ITUB4, WEGE3, MGLU3, VALE3 (posição vertical crescente); `barra-PETR4` mais larga que `barra-ITUB4`; `secao-ibovespa` com "Maiores altas do Ibovespa", "EMBR3", "Maiores baixas do Ibovespa", "CSNA3"; `secao-apos-fechamento` com o texto; "Agenda do próximo pregão" e "IPCA-15"; sem `glossario-abrir` (glossário vazio); `secao-paineis` só com o consenso (o painel de previsões é null).
  - `ordem`: `secao-paineis` abaixo de `secao-e` e acima de `secao-f`; `secao-placar-radar` acima de `secao-f`; `secao-agenda` acima de `secao-h`.
  - `versão`: fixture de fechamento com `schemaVersion: 3` → `versao-nova` presente e `secao-placar-radar` presente; `schemaVersion: 2` → sem `versao-nova` (o teste atual da linha 542 passa a usar 3).
  - `tipos errados` (Review Focus 3): fechamento com `destaques.placarRadar: [{"ticker": "X", "variacao": "n/d"}]` → a linha de X aparece só com o texto, sem `barra-X`, e sem exceção.
  - `v1 igual`: fixture 26/11 → nenhuma das chaves novas; os testes atuais da vista continuam passando.
- [ ] **Step 2: Rodar e ver falhar.** `flutter test test/app/telas/relatorios/vista_relatorio_test.dart`. Esperado: FAIL.
- [ ] **Step 3: Implementar** os blocos e a ordem. As barras do placar usam `percentual` e `corDirecao`; Ibovespa lado a lado com `expandido(context)` e empilhado no celular.
- [ ] **Step 4: Rodar e ver passar.** `flutter test --exclude-tags golden,vivo` e `flutter analyze`. Esperado: PASS. Conferir que `flutter test test/app/goldens/telas_golden_test.dart --tags golden --plain-name relatorios_` só falha por diferença de imagem (nada de exceção ou overflow) e **não** commitar PNG.
- [ ] **Step 5: Commit.** "Relatórios: painéis, placar do Radar, Ibovespa, depois do fechamento, agenda e glossário na vista".

---

## Integração e release

### Task I.1: Merges P → R → A (integrador)
- [ ] Merge de `wt-rel-push` na `migracao-flutter`; `flutter test --exclude-tags golden,vivo`, `flutter analyze`, `node --test web_servidor/test/*.test.js`: PASS. Revisão rápida de integração (`revisor`).
- [ ] Merge de `wt-rel-vista`; mesma suíte; revisão rápida.
- [ ] Merge de `wt-rel-aba`; mesma suíte; revisão rápida, com foco no fluxo completo: pasta com A01/F01, seletor, histórico, faixa, notificação de fechamento, Ver no Radar e deslizar entre ativos.
- [ ] Commit de merge de cada um (nenhum arquivo da lista proibida).

### Task I.2: Goldens
- [ ] `flutter test test/app/goldens/telas_golden_test.dart --tags golden --update-goldens --plain-name relatorios_` em `app/`.
- [ ] `conferidor-visual` nos PNGs `relatorios_*` novos e alterados, com este checklist: seletor do dia visível; histórico com os selos por dia no PC; selos de consenso legíveis nos temas escuros (sem texto escuro sobre fundo escuro); "Sem recomendação" com contorno; barras do placar sem estouro a 360 px; nada cortado sem reticências; cores fixas do Claro iguais às do pedido.
- [ ] `flutter test --tags golden` inteiro: PASS (só `relatorios_*` mudaram; `git status` confirma).
- [ ] Commit "Goldens: relatórios v2 (abertura, fechamento, histórico)".

### Task I.3: Revisão final (opus)
- [ ] `revisor` (opus) na branch inteira contra o spec, com os 5 itens do Review Focus e as duas plataformas; aplicar as correções (implementador), com a suíte depois.

### Task I.4: Release 2.18.0 (lancador)
- [ ] `git ls-remote --tags origin` sem `2.18.0` (se existir, subir a versão).
- [ ] `app/lib/versao.dart` → `'2.18.0'`; testes que citam a versão; goldens da Conta; `docs/release/2.18.0.md` com: relatório de fechamento na aba, seletor do dia, histórico agrupado com filtro por tipo, blocos novos (especialistas, previsões, pregão, comparação com a manhã, placar do Radar, Ibovespa, agenda, glossário), push do fechamento no Android ("depois que o script do Drive for atualizado"); quem está na 2.17 continua recebendo só o aviso da abertura.
- [ ] Tag, CI até publicar, página da release aberta no Chrome, aviso no celular (`SendUserFile`, `status: "proactive"`), incluindo o pedido ao dono da seção "Depende do dono" do spec (colar o `.gs` e executar `inicializarPorTipo`).
