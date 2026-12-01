# Relatórios v2: abertura e fechamento — design

Pedido do dono: `prompt.md` (raiz do repositório principal), "leia prompt.md e atualize o app para as mudanças de relatório", com autorização para ir até a release sem novas perguntas. As decisões abaixo foram tomadas pelo arquiteto dentro desse mandato.

## Intenção
A automação externa passou a gerar dois relatórios por dia útil na pasta "Calculadora DARF - Relatórios" (`1pIy2wYGucMq_1Jitg96yWy8Bxu4ytn5B`): `relatorio-abertura-AAAA-MM-DD.json` (~7h53) e `relatorio-fechamento-AAAA-MM-DD.json` (~18h37), os dois no schema 2. Hoje o app só conhece a abertura e o schema 1. A aba Relatórios precisa mostrar os dois tipos (hoje no topo, histórico agrupado por dia), ler o schema 2 inteiro, desenhar os campos novos e avisar por push os dois tipos, sem perder nada do que já funciona.

## Objetivos
- Listar, guardar em cache, abrir e avisar os dois tipos em Windows, Android e Web.
- Topo da aba com Abertura e Fechamento do dia à vista; "Fechamento disponível após ~18h40" quando o de hoje ainda não saiu.
- Histórico agrupado por data, com selos "Abertura" e "Fechamento" clicáveis e filtro Todos / Abertura / Fechamento, somado ao filtro de período que já existe.
- Modelo do schema 2 completo e tolerante a null, tipo errado e lista vazia.
- Blocos novos no cartão do ativo e na vista (especialistas, previsões, pregão, comparação com a manhã, placar do Radar, Ibovespa, depois do fechamento, painéis, agenda, glossário).
- Compatibilidade com o schema 1 (sem tipo vale abertura) e aviso discreto só para `schemaVersion > 2`.
- Push do fechamento ponta a ponta (Apps Script, servidor, Android), sem notificação repetida nem colisão de id no mesmo dia.

## Não objetivos
- Nenhuma mudança de escopo OAuth nem de pasta (continua `drive.readonly`).
- Nenhum relatório na versão Python (não existe lá).
- Sem push no Windows e na Web (como hoje: eles veem a faixa ao listar a pasta).
- Sem comparação automática entre a abertura e o fechamento além do que o JSON traz em `comparacaoManha`.
- Sem mudar o formato do payload FCM (`{tipo:'relatorio', v:'1', nome}`).

## O que foi verificado no código e o que é suposição
- **Verificado:** o prefixo `relatorio-abertura-` está fixo em 5 lugares (`ferramentas/apps_script/relatorios_push.gs:6` e `:48`, `web_servidor/api/push/relatorio.js:6`, `PushRelatorios.kt:30`, `app/lib/nucleo/relatorios/selecao.dart:8`, `app/lib/integracoes/google/relatorios.dart:10`). `avisado` (índice), `notificado.json` (Kotlin) e `ULTIMO_NOME` (Apps Script) são comparados por texto do nome; como `"relatorio-abertura-…" < "relatorio-fechamento-…"`, a ordem do texto não é a ordem do tempo entre tipos. O id da notificação é `AAAAMMDD` (`PushRelatorios.kt:132`). `Relatorio.versaoNova` é `schemaVersion > 1` (`relatorio.dart:506`). `Relatorio.tipo` é `String?` e só o teste usa. A ponte Dart do push (`plataforma.dart:180-195`, `estado_app.dart:840-875`) só repassa o nome e não depende do prefixo. A paleta do relatório já tem exatamente as cores pedidas (`paleta_relatorio.dart:12-19`: `#1B7F3B`, `#B3261E`, `#B06000`, `#5F6368`) e já troca para as cores do tema nos temas escuros (`corLeitura`). Dos 4 temas dos goldens, só o Claro é `Brightness.light`; Carteira, Terminal e Moderno são escuros (`temas.dart:197-220`). O app antigo (2.17) descarta em silêncio um push cujo nome não casa com o regex dele (`ServicoPush.kt:18`).
- **Suposição:** os JSON reais v2 seguem o `prompt.md`, mas o tipo de alguns campos não está dito (`variacao`, `alvoMedio`, `niveis`, `proximosEventos`, campos do `pregao`): o modelo aceita texto e número. O servidor (`web_servidor`) é publicado junto com a release, porque o `release.yml` monta o `web_servidor` na saída da Web (`:418`) e confere Vercel e Render (`:502`).

## Decisões

### 1. Identidade e ordem
- **Identidade de um relatório = (data, tipo)**, tirada do nome do arquivo pelo regex `^relatorio-(abertura|fechamento)-(\d{4}-\d{2}-\d{2})\.json$` com data real do calendário. O nome continua sendo a chave do cache, do índice, da notificação e do pedido de abertura.
- **Ordem:** por data e, no mesmo dia, abertura antes de fechamento (`TipoRelatorio.abertura.index = 0`, `fechamento = 1`). A lista do app é a ordem inversa: fechamento de D, abertura de D, fechamento de D−1…
- **Chave de ordem** para comparar dois nomes sem depender do prefixo: `"AAAA-MM-DD#0"` (abertura) ou `"AAAA-MM-DD#1"` (fechamento); nome fora do padrão vale `""`. A mesma chave existe em Dart (`chaveOrdem`), Kotlin (`PushRelatorios.chaveOrdem`) e Apps Script (`chaveDoNome`).
- **"Avisado" e "notificado"** continuam guardando um nome de arquivo (o índice antigo da 2.17 continua válido), mas toda comparação passa pela chave: `maisNovosQue` (Dart), `repetido` e `gravarNotificado` (Kotlin).
- **Conferência pelo JSON:** o tipo e a data do nome mandam. Se o JSON trouxer `tipo` ou `data` diferentes, o app registra no log (como já faz com o termômetro divergente) e abre mesmo assim. Os blocos de fechamento aparecem pelo conteúdo (ex.: `pregao` não nulo), não pelo tipo, então um JSON trocado nunca esconde dados.

### 2. Cache por nome
- O conteúdo continua em `relatorios/<nome>.json` (Web: `darf:relatorios/<nome>.json`); abertura e fechamento do mesmo dia nunca colidem.
- `limiteConteudo` fica em 10 (agora cerca de 5 dias com os dois tipos), para não estourar o `localStorage` na Web: os JSON v1 já chegam a 97 KB e os v2 tendem a ser maiores. O índice continua guardando o termômetro de todos, então o histórico mostra tudo.
- Os relatórios de hoje (os dois) e o último aberto nunca saem do cache.
- `_camposRelatorio` ganha as chaves novas de primeiro nível (`agenda`, `glossario`, `painelEspecialistas`, `painelPrevisoes`, `destaques`).

### 3. Listagem do Drive
`'<pasta>' in parents and trashed = false and (name contains 'relatorio-abertura-' or name contains 'relatorio-fechamento-')`. Os nomes fora do padrão continuam ignorados com log.

### 4. "Hoje" e o seletor do dia
- **Relatório aberto por padrão:** o mais recente de hoje (o fechamento quando já saiu, senão a abertura). Sem nenhum de hoje, o mais recente da pasta (o dia útil mais recente). É o `escolherRelatorio` de hoje, com a ordem nova.
- **Seletor do dia** (acima da vista, no lugar das faixas do topo): vale para o dia do relatório aberto, então também serve quando se abre um dia antigo pelo histórico.
  - Dia com os dois tipos: `Segmentado` "Abertura | Fechamento" (chave `seletor-dia`, opções `seletor-abertura` e `seletor-fechamento`); trocar abre o outro relatório do mesmo dia.
  - Dia com um tipo só: o selo do tipo presente. Se o dia é hoje e falta o fechamento, ao lado aparece "Fechamento disponível após ~18h40" (chave `fechamento-pendente`). Num dia antigo que só tem um tipo, nada além do selo.
  - O seletor mostra o título "Relatórios de hoje" quando o dia é hoje; senão, a data por extenso.
- **Hoje sem nenhum relatório:** continua o cartão `_HojeIndisponivel`, com texto novo: "Os relatórios de hoje ainda não estão disponíveis (a abertura sai por volta de 8h em dias de pregão)" e "Mostrando os relatórios de <data por extenso>". Sai o "9h30".

### 5. Histórico agrupado
- Título "Histórico" (antes "Relatórios anteriores"); o botão do celular passa de "Anteriores" para "Histórico". Ficam o Atualizar (`relatorios-atualizar`), os chips de período (7 / 30 / 90 / Todos) e a folha inferior no celular.
- Novo filtro de tipo abaixo do período: `Segmentado<TipoRelatorio?>` compacto "Todos | Abertura | Fechamento" (chave `tipo-relatorios`, opções `tipo-todos`, `tipo-abertura`, `tipo-fechamento`), padrão Todos. O estado fica no `ControleRelatorios`, como o período.
- Cada linha é um dia (chave `item-relatorio-<data>`, a mesma de hoje): data por extenso; selos "Abertura" e "Fechamento" dos tipos presentes (chaves `selo-relatorio-<data>-abertura` e `-fechamento`), cada um abre aquele relatório; o selo do relatório aberto fica marcado; embaixo, o termômetro do relatório principal do dia (o fechamento quando existe, senão a abertura). Tocar fora dos selos abre o principal. Com o filtro de um tipo, só aparecem os dias que têm aquele tipo e só o selo dele.
- Vazio: "Nenhum relatório neste período" (como hoje, só período); com tipo, "Nenhum relatório de abertura neste período" / "Nenhum relatório de fechamento neste período", e sem período "Nenhum relatório de abertura" / "Nenhum relatório de fechamento". Mesma chave `periodo-vazio`.
- Continua tudo o que já funciona: faixa de novo relatório, pedido vindo da notificação, Ver no Radar, deslizar entre ativos (‹ › e gesto), filtros da vista, carteira.

### 6. Faixa de relatório novo
Texto por tipo: "Novo relatório de abertura: <data>, gerado às HH:MM" ou "Novo relatório de fechamento: …". A faixa mostra o mais recente dos novos (pela ordem nova, o fechamento vem antes da abertura do mesmo dia); "Abrir" e "Dispensar" continuam marcando todos como avisados.

### 7. Modelo v2 (tolerante)
- Mesmo modelo para os dois tipos. Campo ausente, null ou de tipo errado vira null ou lista vazia; enum desconhecido vira o valor neutro do enum (ou null, quando o campo é opcional); campos extras são ignorados. Texto é sempre texto puro (nada de HTML ou Markdown).
- `schemaVersion` ausente vale 1. `versaoNova` passa a ser `schemaVersion > 2` (constante `versaoSchemaConhecida = 2`). O aviso continua o de hoje (chave `versao-nova`): "Este relatório usa um formato mais novo que esta versão do app; algumas partes podem não aparecer."
- `tipo`: `TipoRelatorio` do JSON quando é `abertura` ou `fechamento`; senão o do nome; senão abertura (v1 sem tipo vale abertura).
- Campo que pode vir como texto ou número (`variacao`, `alvoMedio`, `alvoMin`, `alvoMax`, `precoReferencia`, campos do `pregao`): texto fica como veio; número vira texto com vírgula decimal e 2 casas (`38.5` → `"38,50"`), e `volume` inteiro ganha ponto de milhar (`12345678` → `"12.345.678"`). Quando a tela precisa do número (régua dos alvos, barras do placar), usa `valorDe`, que lê número JSON ou texto pt-BR (`"R$ 1.234,56"` → 1234.56, `"+18,9%"` → 18.9, `"−2,3%"` com o sinal U+2212 → −2.3).
- Os nomes, tipos e assinaturas exatos estão no plano (Task 0.1).

### 8. Cartão do ativo
- **Cabeçalho:** ticker, selo da leitura das notícias (o de hoje), **selo do consenso das casas** e **selo da previsão das casas**, ★ de destaque.
  - Consenso: "Compra", "Manter", "Venda", "Dividido", "Sem recomendação". Os rótulos seguem o padrão de caixa dos selos que já existem ("Compra", "Manter" e "Venda" no `seloVoto`); as caixas altas do pedido servem para nomear as cores. O selo só aparece quando o ativo tem algum dado de especialistas (consenso, placar ou itens), para os relatórios v1 sem nada disso não ganharem "Sem recomendação" em todo ativo.
  - Previsão: "▲ Subida", "▼ Queda", "■ Estável", "Previsões divididas"; sem previsão (`sem_dados` ou ausente), sem selo.
  - Leitores de tela: "Consenso das casas: Compra", "Previsão das casas: subida".
- **Aba Relatório, de cima para baixo:** explicação; no fechamento, "Pregão de hoje" (fechamento, variação, mínima, máxima, volume com o volume contra a média, "Motivo: …") e "Comparação com a manhã" (selo "Coerente", "Não coerente" ou "Inconclusivo", com a explicação e, quando houver, a leitura e o consenso da manhã e a variação do dia); quem é dono; preço (agora com "Semana: …" e "Mês: …" quando houver); notícias; **"O que dizem os especialistas"** (título novo do campo Especialistas); **"Previsões dos analistas"**; "Próximos eventos"; riscos; fontes.
- **"O que dizem os especialistas":** o `guiaLeigo` em destaque (a caixa azul de hoje); **régua** com o último preço, o alvo médio (potencial em selo colorido: verde se positivo, vermelho se negativo) e a faixa min–máx dos alvos, desenhada quando preço, mínimo, médio e máximo viram número e mínimo ≤ máximo, e no lugar da comparação em texto de hoje (que continua quando falta algum número); um sub-cartão por casa (os de hoje, mais o analista e a seta da `direcaoEsperada`); `mudancasRecentes` numa caixa âmbar, como lista, com o título "Mudanças recentes"; ainda o placar e o `consensoTexto`/`fontePlacar` em texto suave.
- **"Previsões dos analistas":** uma linha por previsão com a seta da direção (▲ ▼ ■), o tipo ("Preço-alvo", "Análise técnica", "Projeção de resultado", "Comentário"), o horizonte, os níveis de preço, o texto, a data e o link (só `http`/`https`). Sempre com o rótulo "Previsão de terceiros, não garantia." no topo do bloco. Sem previsões, o bloco não aparece (o rótulo também não).

### 9. Vista do relatório
Ordem: cabeçalho (com o selo do tipo e o ícone de ajuda do glossário), explicação do preço-alvo, avisos e alertas, legenda, indicadores, resumo, **painéis** (consenso e previsões das casas), **no fechamento: Placar do Radar, Maiores altas do Ibovespa, Maiores baixas do Ibovespa, Depois do fechamento**, termômetro, sinais favoráveis, **agenda**, filtros, tabela, grade, educação de risco, aviso, fontes.
- **Glossário:** `BotaoIcone` com `Icons.help_outline` e a dica "Glossário" no cabeçalho, só quando há termos; abre um diálogo no PC e uma folha inferior no celular com termo em negrito e explicação.
- **Painéis:** "Consenso das casas" (grupos Compra, Manter, Venda, Dividido, Sem recomendação) e "Previsões das casas" (▲ Subida, ▼ Queda, ■ Estável, Divididas, Sem previsão), como grupos de chips de ticker; grupo vazio some, painel todo vazio some. O toque no chip abre o ativo como a grade abre (mesma navegação ‹ ›, a lista na ordem de exibição sem filtros); ticker que não está em `ativos` vira chip sem toque.
- **Placar do Radar:** uma barra horizontal por ticker, na ordem do JSON (da maior alta à maior queda), comprimento proporcional a |variação| sobre a maior |variação|, cor da direção, ticker à esquerda e a variação em texto à direita. Sem número legível, só a linha de texto.
- **Maiores altas / baixas do Ibovespa:** duas listas curtas de ticker e variação colorida; lado a lado no PC (≥ 840) e uma embaixo da outra no celular.
- **Depois do fechamento:** lista de textos.
- **Agenda:** "Agenda de hoje" na abertura e "Agenda do próximo pregão" no fechamento; linha com horário, evento e chips dos ativos.
- **Rodapé:** educação de risco e aviso, como hoje.

### 10. Cores dos selos e os 4 temas
- No tema Claro (e no Automático em modo claro) os selos usam as cores fixas do pedido, que já são as da paleta: Compra e subida `#1B7F3B`, Manter e estável `#5F6368`, Venda e queda `#B3261E`, Dividido `#B06000`. "Sem recomendação" é contorno de 1 px em `#5F6368` com fundo transparente.
- Nos temas escuros (Carteira, Terminal, Moderno) o texto escuro da paleta não passa no contraste (por exemplo, `#1B7F3B` sobre o cartão da Carteira `#241912` dá cerca de 3,4:1). Por isso vale a mesma troca que o `corLeitura` já faz: compra/subida = `alta`, venda/queda = `queda`, dividido = `aviso`, manter/estável/sem recomendação = `textoSuave` do tema. As cores da Carteira já têm contraste conferido no `temas.dart` (alta 6,7:1, queda 4,6:1, aviso 6,7:1, suave 6,1:1).
- O mapeamento é o mesmo `Leitura` → cor de hoje: compra = positiva, manter = neutra, venda = negativa, dividido = mista. Nenhuma cor nova entra na paleta.

### 11. Push
- **Apps Script** (`relatorios_push.gs`): controle por tipo, com as propriedades `ULTIMO_ABERTURA` e `ULTIMO_FECHAMENTO`. Dentro de um tipo, a ordem do texto é a da data, então cada tipo compara o nome com o último do próprio tipo. Os novos dos dois tipos saem juntos, em ordem de chave (data e depois tipo). Propriedade de um tipo ausente: aquela execução só grava o maior nome existente daquele tipo (ou a sentinela `relatorio-<tipo>-0000-00-00.json`), sem enviar nada. Migração automática: sem `ULTIMO_ABERTURA` e com o `ULTIMO_NOME` antigo, o `ULTIMO_NOME` vira o `ULTIMO_ABERTURA`. A busca passa a ser `(title contains 'relatorio-abertura-' or title contains 'relatorio-fechamento-')`, ainda nos últimos 3 dias. 204 e 400 avançam a propriedade do tipo do nome; qualquer outra resposta para e tenta no minuto seguinte. Função nova `inicializarPorTipo()`, para rodar à mão uma vez: grava nas duas propriedades o maior nome atual de cada tipo, sem enviar nada.
- **Servidor** (`/api/push/relatorio`): o regex aceita os dois prefixos (com data real). O corpo continua só `{nome}` e o payload FCM continua `{tipo:'relatorio', v:'1', nome}`. Subir o `v` faria o app antigo descartar também o push da abertura. Com `v:'1'` o app antigo recebe a abertura como hoje e ignora o fechamento sem erro.
- **Android** (`ServicoPush.kt`, `PushRelatorios.kt`): `idDoNome` aceita os dois prefixos; `repetido` e `gravarNotificado` comparam `chaveOrdem`. Notificação por tipo: título "Novo relatório de abertura" ou "Novo relatório de fechamento"; texto "Relatório de DD/MM/AAAA. Toque para abrir." (o mesmo); descrição do canal "Aviso de relatório novo (abertura e fechamento)". **Id da notificação e `requestCode` do `PendingIntent` = `AAAAMMDD * 10 + (0 abertura | 1 fechamento)`** (ex.: 202612011, que cabe em `Int`), então os dois do mesmo dia convivem. O toque abre exatamente o nome, como hoje.
- **Dart:** a ponte não muda (o nome atravessa como texto). O `estado_app` e a casca seguem iguais; um teste novo confirma que um nome de fechamento passa do canal ao pedido da aba.

### 12. Textos que mudam
| Onde | Antes | Depois |
|---|---|---|
| `textoHojeIndisponivel` | "O relatório de hoje ainda não está disponível (fica pronto até 9h30 em dias de pregão)" | "Os relatórios de hoje ainda não estão disponíveis (a abertura sai por volta de 8h em dias de pregão)" |
| `_HojeIndisponivel` | "Mostrando o relatório de <data>" | "Mostrando os relatórios de <data>" |
| Faixa | "Novo relatório de abertura: …" | "Novo relatório de abertura: …" ou "Novo relatório de fechamento: …" |
| Lista | "Relatórios anteriores" / botão "Anteriores" | "Histórico" / botão "Histórico" |
| Seletor | — | "Relatórios de hoje", "Abertura", "Fechamento", "Fechamento disponível após ~18h40" |
| Campo do cartão | "Especialistas" | "O que dizem os especialistas" |
| Notificação | título fixo "Novo relatório de abertura" | título por tipo |
| Canal Android | "Aviso de relatório de abertura novo" | "Aviso de relatório novo (abertura e fechamento)" |
| Comentários e LEIA-ME | "relatórios de abertura" | "relatórios (abertura e fechamento)" |

## Testes
- Fixtures: a v1 `tests/fixtures/relatorio-abertura-2026-11-26.json` fica (e as de 27/11 também). Fixtures sintéticas v2 novas: `tests/fixtures/relatorio-abertura-2026-12-01.json` e `tests/fixtures/relatorio-fechamento-2026-12-01.json`, com campos null, listas vazias, ativo sem especialistas, fechamento sem `comparacaoManha` e as variações de tipo citadas no item 7. Quando os primeiros arquivos reais v2 aparecerem na pasta, eles entram como fixtures novas.
- Parsing v1 e v2 (e v3 com aviso); nomes, chave de ordem, agrupamento por data e tipo, filtro por tipo, `maisNovosQue` entre tipos; listagem e cache com os dois tipos; Apps Script, servidor (Node); widget da aba (seletor, histórico, faixa) e da vista e do cartão na abertura e no fechamento; goldens regenerados nos 4 temas, com variantes novas de fechamento.

## Depende do dono (depois da release 2.18.0)
1. **Colar o novo `relatorios_push.gs`** no projeto do Apps Script "Calculadora DARF – push", logado na conta dona da pasta: abrir script.google.com, o projeto, o arquivo do script, apagar todo o conteúdo e colar o `ferramentas/apps_script/relatorios_push.gs` do repositório (versão da tag 2.18.0); salvar. Fazer isso **depois** que a release 2.18.0 publicar o servidor e **fora das janelas 7h45–8h05 e 18h30–18h50**, para nenhum relatório sair no meio da troca.
2. **Inicializar as propriedades por tipo, sem disparar push antigo:** no editor, escolher a função `inicializarPorTipo` e clicar em Executar (se pedir autorização, aceitar os mesmos escopos de antes: Drive leitura, conexão externa, propriedades). Ela só grava `ULTIMO_ABERTURA` e `ULTIMO_FECHAMENTO` com o maior nome atual de cada tipo e não envia nada. Conferir em Configurações do projeto, Propriedades do script, que as duas existem; `ULTIMO_NOME` pode ser apagado (não é mais lido depois da migração).
3. **Não mexer no acionador:** `verificarRelatorios` a cada minuto continua igual.
4. **Opcional, teste ponta a ponta:** pôr em `ULTIMO_FECHAMENTO` o nome do fechamento anterior ao último e executar `verificarRelatorios`; o push "Novo relatório de fechamento" deve chegar no celular com a 2.18.0.
Até o dono colar o script, o push da abertura continua funcionando e o fechamento aparece só pela faixa ao abrir o app.
