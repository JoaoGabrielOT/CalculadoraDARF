# Relatórios v3: foco em day trade e swing trade — design

Pedido do dono: "leia o prompt.md sobre as atualizações de relatório e altere o app se necessário para adaptar; quero também que remova completamente da aba relatórios a parte de 'resumo por ativo', ela não é mais necessária visto que os relatórios estão em cards e de fácil acesso", com autorização para ir até a release sem novas perguntas. O requisito é o `prompt.md` da automação (schemaVersion 3, "foco": "day_trade_swing_trade"), que complementa o da v2 (`2026-12-01-relatorios-v2-design.md`, já na release 2.18.0). As decisões abaixo foram tomadas pelo arquiteto dentro desse mandato; as cinco primeiras vieram do dono e valem como dadas.

## Intenção
Os relatórios de abertura e de fechamento passam a trazer, por ativo e para o Radar inteiro, dados de operação de curto prazo (último pregão, indicadores, pivôs, níveis de analistas, alertas, catalisadores) e um resumo escrito para o trader. A aba Relatórios precisa mostrar isso primeiro (trading antes de notícias e especialistas), ler os schemas 1, 2 e 3 sem quebrar e, junto, perder a tabela "Resumo por ativo", que os cards já substituem. Nada do que a v2 já faz (aba, histórico, seletor do dia, push, listagem do Drive) muda.

## Decisões do dono (dadas)
a) "Resumo por ativo" (a tabela `_TabelaResumo`, a versão em linhas do celular `_LinhaResumo` e tudo o que só existe para elas) sai por completo da vista, em qualquer schema.
b) A "Lista de ativos" do item 2e do prompt é a **grade de cards existente**, enriquecida: ticker, fechamento, variação colorida ▲/▼, selo de tendência (alta/baixa/lateral), IFR com cor (verde abaixo de 30, vermelho acima de 70, cinza no meio) e quantidade de alertas; ordenação selecionável (posição no Radar, variação, volume relativo, IFR). Não se cria uma segunda lista.
c) Sem `trading`/`radarTrading` (v1 e v2) a tela mantém o layout v2, menos o resumo por ativo. `schemaVersion` maior que 3 mostra o aviso "formato mais novo que o app".
d) Painéis de especialistas e de previsões ficam mais abaixo e recolhíveis; no ativo, especialistas e previsões são recolhíveis.
e) As cores dos chips de alerta por código são definidas aqui, legíveis nos 4 temas (a Carteira é o padrão).

## Objetivos
- Modelo do schema 3 completo e tolerante a null, tipo trocado, lista vazia e campo parcial.
- Tela do relatório e tela do ativo na ordem do prompt, com Radar de trading (chips de alerta e rankings), cards enriquecidos com ordenação, régua de preços, medidor de IFR, níveis e resumo técnico, catalisadores e liquidez.
- Remoção do resumo por ativo sem deixar chave, texto ou teste órfão.
- Funções puras testáveis para tudo o que decide número ou posição (ordenação, régua, faixa de IFR, rankings), para os widgets só desenharem.

## Não objetivos
- Nenhuma mudança em push (Apps Script, servidor, Kotlin), pasta do Drive, cache, seletor do dia, histórico, faixa de relatório novo, nomes de arquivo ou chave de ordem. O `relatorios_local.dart` só ganha duas chaves na lista `_camposRelatorio` (`foco`, `radarTrading`).
- Nenhum gráfico novo de candle; a aba "Gráficos" do cartão continua como é.
- Nenhum cálculo do app sobre os dados: pivôs, IFR, médias e alertas vêm prontos no JSON; o app só posiciona e colore.
- Nada de recomendação de compra ou venda: a legenda da régua e a leitura do IFR dizem isso.

## O que foi verificado no código e o que é suposição
**Verificado** (worktree `migracao-flutter`, HEAD 15ab256, release 2.18.0):
- O modelo v2 está em `app/lib/nucleo/relatorios/relatorio.dart` (1103 linhas): `versaoSchemaConhecida = 2`, `Relatorio.versaoNova => schemaVersion > versaoSchemaConhecida`, `Relatorio.tipo` já é `TipoRelatorio`, `valorDe`, e os auxiliares privados `_texto`, `_mapa`, `_lista`, `_inteiro`, `_numero`, `_textoOuNumero`, `_variacao`, `_volumeVsMedia`, `_volume`. `AtivoRelatorio` não tem `trading`; `PrecoExterior` não tem `preMercado`; `ComparacaoManha` não tem `pivosManha`.
- A tabela está em `app/lib/app/telas/relatorios/vista_relatorio.dart`: `_TabelaResumo` (linha 616), `_LinhaResumo` (750), `_EstrelaTabela` (807), chamada em `build` na linha 184, seção com chave `secao-g` e título "Resumo por ativo". `_EstrelaTabela` e `_LinhaResumo` só são usadas por ela. O texto "Nenhum ativo neste relatório." usa também a chave `secao-g`.
- Testes que citam a tabela: `app/test/app/telas/relatorios/vista_relatorio_test.dart` (chaves `secao-g`, `linha-resumo-*`, `estrela-tabela-*`, título "Resumo por ativo" nas linhas 297, 613-677, 736, 800-845, 1330-1386, 1454-1464). Também o comentário de `barra_filtros_relatorio.dart:1`. Notas de release antigas e specs antigos citam o texto e **não** se editam.
- A grade (`grade_ativos.dart`): 3 colunas no celular, quantas couberem no PC com mínimo de 200 px, linhas preguiçosas, `_CardAtivo` com chave `grade-<ticker>`, ★ de destaque, faixa lateral na cor da leitura, `Semantics` com rótulo único. Variação hoje vem de `preco.variacao`.
- O cartão do ativo (`cartao_ativo.dart`) tem as abas "Relatório | Gráficos" (`Segmentado`), campos em `_Campo` e a ordem da v2; `ativo_aberto.dart` tem `abrirAtivo(context, ativos:, indice:, aoAbrirLink:, aoVerNoRadar:)`, `PageView` por ativo e ‹ › na ordem recebida.
- Cores: `corLeitura`/`corDirecao` (fixas no Claro, cores do tema nos escuros), `CoresApp` com `alta`, `queda`, `aviso`, `textoSuave`, `destaque`, `cartao`, `linha`. A Carteira, o Terminal e o Moderno são escuros; só o Claro é `Brightness.light`.
- O cache só confere que o JSON tem alguma chave de `_camposRelatorio`; `radarTrading` e `trading` passam sem mudança (a lista ganha as duas chaves por consistência).
- Os goldens `relatorios_*` (PNG em `app/test/app/goldens/arquivos`) serão todos alterados pela remoção da tabela; o harness é `telas_golden_test.dart` (laço de variantes na linha ~620).
- Os dois arquivos reais v2 (`relatorio-abertura-2026-12-02.json`, `relatorio-fechamento-2026-12-01.json`, 23 ativos cada, `schemaVersion: 2`, sem `trading` nem `radarTrading`) têm as mesmas chaves de primeiro nível do v2 e UTF-8 válido.

**Suposição** (o `prompt.md` não diz; o modelo tolera as duas formas):
- `radarTrading.*[].valor` pode ser número ou texto ("+4,2%", "1,8x").
- `trading.indicadores.ifr14` é número, mas pode vir como texto ("55,2"); `precoVsMedias` é texto; `pivos.base` é texto (descrição da base do cálculo).
- `volume.relacao` é razão (1,8 = 1,8 vez a média), como o `volumeVsMedia` da v2.
- `alertas[].codigo` é inteiro de 1 a 9, mas pode vir como texto; código fora de 1–9 é mantido e pintado de neutro.
- `niveisAnalistas[].valor` pode ser número, texto com "R$" ou null (nível só em texto).
- O primeiro v3 real (fechamento de 02/12) pode diferir das fixtures sintéticas; quando existir entra como fixture nova (follow-up, fora desta release).

## Decisões

### 1. Modelo v3 (tolerante)
Mesma regra da v2: campo ausente, null ou de tipo errado vira null ou lista vazia; enum desconhecido vira o valor neutro (ou null se o campo é opcional); campos extras são ignorados; texto é sempre texto puro. `versaoSchemaConhecida = 3`; o aviso (chave `versao-nova`, texto de hoje) só para `schemaVersion > 3`.

Valores numéricos de preço, percentual, volume e razão usam um tipo pequeno `Medida { String? texto; double? valor }`: `texto` é o que a tela mostra (texto do JSON como veio; número formatado como na v2) e `valor` é o número lido por `valorDe` (null se ilegível). Construtores nomeados: `Medida.preco` ("38,50"), `Medida.percentual` (com sinal, "+2,40%"), `Medida.amplitude` (sem sinal, "4,20%"), `Medida.volume` ("12.345.678"), `Medida.razao` ("1,8× a média"). Todos devolvem null quando não há texto nem número. Assim a régua, a ordenação e os selos usam `valor`, e a tela usa `texto`.

Estrutura (nomes exatos no plano, Task 0.1): `Relatorio.foco`, `Relatorio.radarTrading` (`RadarTrading`: oito listas `ParRanking{ticker, bruto}`, `alertas: List<AlertaRadar{ticker, codigo, texto}>`, `observacao`); `AtivoRelatorio.trading` (`Trading`: `resumoTrader`, `ultimoPregao`, `variacoes`, `volume`, `volatilidade`, `indicadores`, `pivos`, `niveisAnalistas`, `resumoTecnicoTerceiros`, `alertas`, `catalisadoresCurtoPrazo`, `liquidez`); `PrecoExterior.preMercado`; `ComparacaoManha.pivosManha`. `trading` sem nenhum conteúdo, `radarTrading` sem nada e `pivos` sem nenhum nível viram null. Um nível de analista sem valor numérico é mantido (aparece na lista, não na régua).

Regra do layout (única, usada pelas duas frentes): `Relatorio.temTrading` = `radarTrading` não vazio **ou** algum ativo com `trading`. O Radar de trading aparece só com `radarTrading` não vazio; o seletor de ordem, o chip "Com alertas" e os cards enriquecidos só com `temTrading`; o ativo com `trading` usa o layout de trading e o sem `trading` usa o da v2, mesmo dentro de um relatório v3.

### 2. Ordem exata da tela do relatório (layout de trading)
Chaves de seção entre parênteses (as existentes continuam):
1. Mensagens da aba (`topo`), como hoje.
2. Cabeçalho (tipo, data, ícone do glossário) e avisos/alertas do topo (`avisosTopo`, `alertas`).
3. Indicadores do mercado (cartões) e Resumo (`secao-e`).
4. **Radar de trading** (`secao-radar-trading`): observação, alertas por ticker, rankings.
5. Agenda (`AgendaRelatorio`). No fechamento, em seguida: Placar do Radar (`secao-placar-radar`), Maiores altas e baixas do Ibovespa, Depois do fechamento.
6. **Ativos** (`secao-h`): barra de filtros (com o chip novo "Com alertas"), "Ordenar por", grade de cards.
7. Recolhível "Leitura das notícias" (id `leitura`): a legenda das cores de leitura, o termômetro e "Sinais mais favoráveis" (`secao-destaques`), exatamente os widgets da v2.
8. Recolhível "Especialistas e previsões das casas" (id `paineis`): a explicação do preço-alvo (quando há guia) e os painéis "Consenso das casas" e "Previsões das casas".
9. Recolhível "Glossário" (id `glossario`, só com termos), Educação de risco, aviso e fontes do cenário. O ícone de ajuda do cabeçalho continua abrindo o glossário.

Os recolhíveis nascem **fechados**, com uma linha de resumo ao lado do título (ex.: o texto do termômetro). O layout v2 (sem trading) mantém a ordem atual, sem recolhíveis, sem a tabela e sem o seletor de ordem.

### 3. Radar de trading
- Título "Radar de trading". Observação (`radarTrading.observacao`) sempre exibida quando existe, em texto suave, logo abaixo do título (chave `radar-observacao`).
- **Alertas por ticker** (`radar-alertas`): um bloco por ticker que tem alerta, na ordem da lista de ativos (tickers fora da lista por último, na ordem de aparição), com o ticker em negrito e um chip por código (ordem crescente, repetidos descartados). O chip mostra o rótulo curto do código; o texto completo vai na dica e no `Semantics`. O bloco todo abre o ativo (ticker fora da lista vira bloco sem toque). Chaves `radar-alertas-<ticker>` e `radar-chip-<ticker>-<codigo>`.
- **Rankings em abas** (`radar-rankings`): chips de seleção única, rolagem horizontal no celular: "Altas", "Baixas", "Volume", "Amplitude", "IFR", "52 semanas" (chaves `radar-aba-altas|baixas|volume|amplitude|ifr|semanas52`), padrão "Altas". Conteúdo: lista de linhas `n. TICKER valor` (chave `radar-item-<aba>-<ticker>`), tocar abre o ativo. "IFR" tem dois grupos, "Sobrevendidos (IFR abaixo de 30)" e "Sobrecomprados (IFR acima de 70)"; "52 semanas" tem "Perto da máxima de 52 semanas" e "Perto da mínima de 52 semanas". Grupo vazio mostra "Nenhum ativo neste ranking". Se as oito listas e os alertas estiverem vazios, só a observação aparece.
- Texto do valor (`textoRanking`): texto do JSON como veio; número formatado pela aba: Altas e Baixas "+4,20%"/"-2,40%", Amplitude "4,20%", Volume "1,8×", IFR "27,8", 52 semanas "2,1%".
- Rótulos e cores dos códigos de alerta (item 8 abaixo): 1 IFR, 2 Volume, 3 Gap, 4 Variação, 5 52 semanas, 6 Média, 7 Nível, 8 Evento, 9 BDR; outro código: "Alerta".

### 4. Cards da grade (decisão b)
Com `temTrading` e o ativo com `trading`, o card mostra, de cima para baixo: ★ e ticker; fechamento (`R$ 38,50`); variação do dia colorida (`▲ +1,20%`); selo de tendência (`↗ Alta`, `↘ Baixa`, `→ Lateral`); `IFR 27,8` na cor da faixa; `2 alertas` / `1 alerta` / sem linha quando 0. No PC (`detalhado`) continuam a empresa e o consenso; o selo da leitura (notícias) sai do card de trading (a faixa lateral continua na cor da leitura e o rótulo de leitura segue no `Semantics`). Ativo sem `trading` (ou relatório v1/v2) mantém o card de hoje.
- Fechamento: `trading.ultimoPregao.fechamento`, senão `preco.texto`. Variação: `trading.variacoes.dia`, senão `trading.ultimoPregao.variacao`, senão `preco.variacao`. Direção pelo sinal do número (maior que 0 alta, menor que 0 queda, senão neutra).
- IFR (`faixaIfr`): menor que 30 sobrevendido (verde, `corLeitura` positiva); maior que 70 sobrecomprado (vermelho, negativa); de 30 a 70 inclusive neutro (cinza). Sem IFR a linha some.
- Tendência vem de `indicadores.tendenciaMedias`; sem ela o selo some.
- **Ordenação** ("Ordenar por", chips de seleção única, chaves `ordem-radar|variacao|volume|ifr`, e botão `ordem-inverter` com a dica "Inverter a ordem"): "Posição no Radar" (padrão; `posicao` crescente), "Variação" (maior alta primeiro), "Volume relativo" (maior primeiro; `volume.relacao`, senão `volume.dia / volume.media20`), "IFR" (menor primeiro, isto é, sobrevendidos antes). Inverter troca a direção; ativos sem o dado ficam sempre no fim, na ordem da posição. A lista ordenada, já filtrada, é a de ‹ › no ativo aberto e dos toques do Radar de trading; o filtro e a busca da v2 continuam e valem junto.
- Filtro novo: chip "Com alertas" (`FiltroAtivos.soComAlertas`, só com `temTrading`).

### 5. Remoção do resumo por ativo (decisão a)
Sai do `build` a chamada, `_TabelaResumo`, `_LinhaResumo`, `_EstrelaTabela`, a chave `secao-g` da tabela e os testes dela. O texto "Nenhum ativo neste relatório." fica sem chave de seção (ganha `Key('sem-ativos')`). `especialistas.resumo` continua no cartão do ativo (não era só da tabela). `textoPreco`, `SeloLeitura` e `PaletaRelatorio.fundoDestaque` continuam (outros usos); se `fundoDestaque` ficar sem uso, a frente V confere com `flutter analyze` e remove só se estiver órfão. A barra de filtros continua acima da grade; o comentário do arquivo passa a dizer "antes dos ativos". As notas de release e os specs antigos não mudam.

### 6. Ordem exata da tela do ativo (layout de trading)
Cabeçalho do cartão (ticker, selos de leitura, consenso e previsão, ★), abas "Relatório | Gráficos" e, na aba Relatório:
1. **Resumo do trader** (`trading-resumo-<tk>`): `resumoTrader` na caixa azul de destaque (a mesma do guia/explicação) e, logo abaixo, os alertas do ativo (`trading-alertas-<tk>`, chips de `trading.alertas`; sem alertas, a linha "Nenhum alerta para este ativo").
2. **Último pregão** (`ultimo-pregao-<tk>`): data, abertura, máxima, mínima, fechamento, variação (pílula), amplitude, gap de abertura; "Volume": dia, média de 20 e a relação; "ATR(14)": valor, percentual e o texto da volatilidade. Campo ausente: some.
3. **Régua de preços** (`regua-<tk>`), item 7 abaixo.
4. **Indicadores** (`indicadores-<tk>`): medidor de IFR (item 9), "Médias": MM9, MM21, MM200 com a posição do preço (`acima (+1,3%)`, `abaixo (-2,0%)`, `na média`), `precoVsMedias`, "Tendência das médias" (selo), "Variações" (Dia, Semana, Mês, Ano em pílulas), "Fonte: …" e "Referência: DD/MM/AAAA".
5. **Níveis dos analistas** (`niveis-analistas-<tk>`): uma linha por nível com tipo, valor, fonte, data, texto e link; **Resumo técnico de terceiros** (`resumo-tecnico-<tk>`): fonte, prazo, resumo, link. Links só `http`/`https` (`linkSeguro`). Os dois só com itens.
6. **Catalisadores de curto prazo** (`catalisadores-<tk>`): "data · evento"; **Liquidez** (`liquidez-<tk>`): o texto. Cada um só com conteúdo.
7. No fechamento: **Pregão de hoje** (só o `motivo`, porque o resto está no Último pregão; sem `trading.ultimoPregao`, o bloco inteiro como na v2) e **Comparação com a manhã** (selo de coerência, explicação e, no fim, "Pivôs da manhã: …" de `pivosManha`).
8. Explicação, notícias, riscos, próximos eventos, quem é dono e o bloco "Preço" da v2 (com semana, mês e a ação nos EUA; `preMercado` aparece nele como "Pré-mercado (EUA): …" na abertura e "After-hours (EUA): …" no fechamento).
9. **Especialistas e previsões** (`secao-especialistas-<tk>`, recolhível, fechado): dentro, "O que dizem os especialistas" e "Previsões dos analistas" exatamente como na v2.
10. Fontes.

Ativo sem `trading` mantém a ordem da v2 (sem recolhível). `CartaoAtivo` e `AtivoAberto` recebem `tipoRelatorio` (padrão abertura) só para o rótulo do pré-mercado.

### 7. Régua de preços
Barra horizontal com o preço atual (`ultimoPregao.fechamento.valor`, senão `preco.valor`), os pivôs, os níveis de analistas como marcadores sobrepostos e a máxima e a mínima de 52 semanas **nas pontas**. Algoritmo (puro, em `regua_precos.dart`):
1. Pontos válidos: números finitos e maiores que 0. Pivôs: S2, S1, Pivô, R1, R2 (cada um que existir). Analistas: `niveisAnalistas` com `valor.valor` (suporte, resistência, alvo técnico, stop citado, outro). Preço. Máx e mín de 52 semanas.
2. **Conjunto da escala**: com algum pivô, {pivôs, analistas, preço}; sem pivô e com analistas, {analistas, preço}; sem os dois e com as duas pontas de 52 semanas, {52 semanas, preço}; só o preço (ou nada), **sem régua** (a seção inteira some, inclusive a legenda). A faixa de 52 semanas só entra na escala no terceiro caso porque costuma ser larga demais e achataria os pivôs.
3. **Domínio**: de `min` a `max` do conjunto, ampliado em 8% da amplitude para cada lado; amplitude 0 amplia 1% do valor (0,5 se o valor for 0). `posicao = (valor - dominioMin) / (dominioMax - dominioMin)`, entre 0 e 1.
4. **Pontas**: as pontas visuais da barra mostram "Mín. 52s R$ x" à esquerda e "Máx. 52s R$ y" à direita (com a distância `distanciaMin52s`/`distanciaMax52s` quando existir). Quando um extremo de 52 semanas cai **dentro** do domínio (preço perto da máxima, novo topo), vira também um marcador "Mín. 52s"/"Máx. 52s" na posição certa.
5. **Camadas**: três faixas. O preço é uma linha vertical destacada com o rótulo "Preço R$ x" em cima. Os pivôs (e os extremos de 52 semanas dentro do domínio) ficam **abaixo** da barra; os níveis de analistas, **acima**. Dentro de cada lado, em ordem de posição, cada marcador vai para a primeira linha cuja última posição seja menor ou igual a `posicao - espacoMinimo` (padrão 0,12 da largura); sem linha livre, abre uma nova. O widget calcula `espacoMinimo` como largura do rótulo sobre a largura da barra.
6. Cores: S1 e S2 verde (alta), R1 e R2 vermelho (queda), Pivô neutro (texto), preço texto forte; analistas: suporte verde, resistência vermelho, alvo técnico azul, stop citado âmbar, outro cinza (os mesmos tons dos alertas, item 8).
7. **Pivô nulo** (`pivos == null`): só os níveis disponíveis (analistas, preço, pontas de 52 semanas), sem linha vazia nem texto de erro. Pivôs parciais: só os que existem.
8. Texto de apoio (`descricao`): "Preço R$ 38,50, entre Pivô R$ 38,00 e R1 R$ 38,80", usando o marcador mais próximo abaixo e acima do preço (excluindo o próprio preço); só um lado: "Preço R$ x, acima de …" ou "abaixo de …"; nenhum: "Preço R$ x". É também o `Semantics` da régua.
9. Legenda fixa, sempre abaixo da barra: "Níveis de referência calculados por fórmula ou citados por analistas; não são sinais de compra ou venda."

### 8. Cores dos chips de alerta por código (decisão e)
Sete tons, mapeados por código: **1 âmbar, 2 azul, 3 roxo, 4 cinza, 5 verde, 6 ciano, 7 vermelho, 8 azul, 9 roxo** (8 repete o 2 e 9 repete o 3 por serem do mesmo tipo de aviso; todo chip traz o rótulo, então a cor não é o único sinal). Código desconhecido: cinza.
- Chip em contorno (fundo transparente, borda de 1 px e texto na cor do tom, 12 px, negrito), como o "Sem recomendação" da v2. O contraste medido é o do tom contra `cartao`.
- Claro (e Automático em claro), cores fixas: âmbar `#B06000`, azul `#174EA6`, roxo `#6A3FA0`, cinza `#5F6368`, verde `#1B7F3B`, ciano `#00677C`, vermelho `#B3261E` (as quatro primeiras e as duas últimas já são da paleta).
- Escuros (Carteira, Terminal, Moderno): âmbar = `aviso`, cinza = `textoSuave`, verde = `alta`, vermelho = `queda` do tema; azul `#8AB4F8`, roxo `#C9A3F0`, ciano `#7FD7EB`.
- Garantia: a função `garantirContraste(cor, fundo, minimo: 4.5)` clareia (tema escuro) ou escurece (claro) a cor até passar; um teste percorre os 7 tons nos 4 temas e exige razão de contraste de pelo menos 4,5:1 contra `cartao`. Os mesmos tons colorem os marcadores da régua.
- Tendência e IFR usam `corLeitura` (nenhum tom novo).

### 9. Medidor de IFR
Barra horizontal de 0 a 100 em três faixas: 0–30 verde, 30–70 cinza, 70–100 vermelho (cores de `corLeitura`, com opacidade 0,35 na barra e cor cheia no ponteiro), marcas de texto "30" e "70" sob a barra, ponteiro (triângulo mais linha) na posição `valor / 100` (limitado a 0..1; o número escrito é o real), valor grande ("IFR(14): 27,8") e a leitura: o `ifrLeitura` do JSON quando existe, senão o texto da faixa: "Sobrevendido (abaixo de 30)", "Neutro (entre 30 e 70)", "Sobrecomprado (acima de 70)". Sem `ifr14`, o medidor some (as médias e o resto continuam). `Semantics`: "IFR 27,8, sobrevendido". Nada de "compre" ou "venda": a leitura é descritiva.

### 10. Cores gerais e temas
Verde, vermelho e cinza da leitura: `corLeitura` (nos temas escuros as cores do tema). Os chips de seleção (ordem, abas dos rankings) usam o `ChipFiltro` que já existe. Nenhuma outra cor nova.

### 11. Textos exatos
Títulos: "Radar de trading", "Alertas", "Ordenar por", "Posição no Radar", "Variação", "Volume relativo", "IFR", "Com alertas", "Inverter a ordem", "Altas", "Baixas", "Volume", "Amplitude", "52 semanas", "Leitura das notícias", "Especialistas e previsões das casas", "Glossário", "Resumo do trader", "Último pregão", "Régua de preços", "Indicadores", "Níveis dos analistas", "Resumo técnico de terceiros", "Catalisadores de curto prazo", "Liquidez", "Pregão de hoje", "Comparação com a manhã", "Pivôs da manhã: …", "Especialistas e previsões", "Nenhum alerta para este ativo", "Nenhum ativo neste ranking", "Pré-mercado (EUA): …", "After-hours (EUA): …". Legenda da régua e leituras do IFR como acima. Aviso de versão: o de hoje ("Este relatório usa um formato mais novo que esta versão do app; algumas partes podem não aparecer.").

### 12. O que não muda
Push e Apps Script, servidor, `PushRelatorios.kt`; listagem do Drive e cache; seletor do dia, histórico agrupado, filtro por tipo e período, faixa de relatório novo, pedido vindo da notificação; "Ver no Radar", ‹ › e gesto de deslizar; carteira e filtros da vista; painéis, placar, Ibovespa, agenda e glossário da v2 (só mudam de lugar no layout de trading); a aba Gráficos; a identidade (data, tipo) e a chave de ordem.

## Testes
- Fixtures: a v1 e as v2 sintéticas ficam; os **dois arquivos reais v2** entram em `tests/fixtures/real-v2-abertura-2026-12-02.json` e `real-v2-fechamento-2026-12-01.json` (nomes com prefixo para não colidir com a sintética `relatorio-fechamento-2026-12-01.json`); fixtures sintéticas v3 `relatorio-abertura-2026-12-03.json` e `relatorio-fechamento-2026-12-03.json` com os casos do prompt (pivôs null, indicadores parciais, ativo sem alertas, BDR com `preMercado`, fundo com liquidez baixa) mais tipos trocados.
- Núcleo (sem Flutter): parsing v1/v2/v3 (incluindo os reais), ordenação e filtros, faixa de IFR, rankings, alertas por ticker, cartão de trading, régua (com e sem pivôs, fora da faixa, sobreposição), contraste dos tons nos 4 temas.
- Widget: Radar de trading, ordem dos cards, ausência do resumo por ativo, recolhíveis, abertura e fechamento v3, v2 real sem seções de trading, cartão do ativo (ordem das seções, régua, medidor, links, recolhível), `schemaVersion` 4.
- Goldens: variantes novas só no código (Etapa 0) e PNGs regenerados uma vez, na integração, com conferência visual.

## Depende do dono
Nada. Não há mudança de servidor, Apps Script nem permissão. Quando o primeiro v3 real existir (fechamento de 02/12), basta pô-lo em `tests/fixtures/` e rodar o teste de parsing; fica como follow-up.
