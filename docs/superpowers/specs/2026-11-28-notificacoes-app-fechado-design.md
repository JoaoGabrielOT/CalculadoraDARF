# Notificações com o app fechado (relatório novo e notícias) — design

Data: 28/11/2026. Base: app Flutter 2.12.0 (branch `migracao-flutter`). Foco: Android. Windows e Web mantêm o comportamento atual.

## Intenção
Avisar no celular, mesmo com o app fechado:
1. **Relatório de abertura novo** em até cerca de 1 minuto depois que a automação grava o arquivo no Drive (push FCM).
2. **Notícias relevantes do radar**: a mesma regra de hoje, verificada a cada 15 minutos por uma tarefa periódica do Android.

## Decisões do dono (não reabrir)
- "Quero que o app mande notificação assim que tiver um relatório novo, sem demora"; "faça como achar melhor"; "as notificações com o app fechado devem funcionar pras notificações de notícias também".
- Gatilho do relatório: Google Apps Script na conta do dono, gatilho de tempo de 1 minuto, que faz POST num endpoint novo do `web_servidor` com segredo compartilhado; o endpoint envia FCM HTTP v1 para um tópico.
- Notícias: tarefa periódica do Android (`workmanager`) a cada 15 min, só com rede, respeitando a opção "Notificar notícias relevantes".
- Dependências novas permitidas: Firebase (FCM) e `workmanager`.

## Metas
- Relatório novo: notificação no Android com o app fechado, em ~1 min (1 min do gatilho + entrega FCM), uma vez por relatório, só para quem acessa a pasta (dono e amigos).
- Tocar na notificação abre o app na aba Relatórios, com aquele relatório aberto.
- App aberto (em primeiro plano): sem notificação de relatório; só a faixa "Novo relatório de abertura" que já existe.
- Notícias: notificação com o app fechado usando a mesma regra de relevância (`aplicarBusca`/`textosNotificacao`), sem repetir o que o app aberto já avisou e vice-versa.
- Nenhuma credencial no repositório; nenhum dado pessoal no payload além do nome do relatório.

## Não-metas
- Windows e Web: nada muda (sem push, sem tarefa periódica; a Web não tem notificações).
- iOS.
- Chave própria para ligar/desligar a notificação de relatório: quem não quiser desliga o canal "Relatórios" nas configurações do Android.
- Garantir entrega com o app forçado a parar ou em aparelho sem Google Play Services (limitação documentada).
- Disparar verificação de notícias a partir do push de relatório (avaliado abaixo: não vale).
- Mudar a automação externa que grava os relatórios.

## Anti-metas (o que não pode acontecer)
- Guardar tokens de aparelho, e-mails ou qualquer dado de usuário no servidor.
- Colocar a chave da conta de serviço, o segredo do push ou o `google-services.json` no repositório.
- Notificação duplicada (push repetido, app e tarefa avisando a mesma notícia, faixa + notificação com o app aberto).
- Quebrar ou deixar mais lento o build do Windows ou da Web.
- Duplicar a regra de relevância das notícias fora do núcleo.

## Abordagens consideradas
**Relatório**
1. *Apps Script do dono vigia a pasta e chama o `web_servidor`, que envia FCM para um tópico* — escolhida (decisão do dono). A credencial do Firebase fica só no Vercel; o script guarda apenas um segredo revogável; o endpoint é testável com `node --test`.
2. *Servidor vigia o Drive* (cron do Vercel ou `changes.watch`) — descartada: o servidor precisaria de credencial de leitura da pasta (refresh token do dono) e o cron gratuito do Vercel é diário; `changes.watch` exige canal renovado e domínio verificado.
3. *Apps Script chama o FCM direto* — descartada: a chave da conta de serviço ficaria nas propriedades do script, fora do controle de versão e sem teste.
4. *App consulta o Drive em segundo plano* (sem push) — descartada: mínimo de 15 min e precisa do token do Google no isolate de fundo; não atende "sem demora".

**Integração FCM no Android**
1. *Plugins `firebase_core` + `firebase_messaging`* — descartada por bloqueio real: `firebase_core` tem implementação para Windows e o CMake dele baixa o Firebase C++ SDK em todo build limpo do Windows (`firebase_cpp_sdk_windows_14.2.0.zip`, 957 MB, conferido em `packages/firebase_core/firebase_core/windows/CMakeLists.txt` e pelo `Content-Length` do download) e liga essas bibliotecas ao executável. Não existe forma de excluir uma plataforma de um plugin no `pubspec`. Isso pesaria no CI do Windows e no build local do dono, contra "Windows: nada muda".
2. *Ponte nativa em Kotlin com a biblioteca Android `com.google.firebase:firebase-messaging`* — **escolhida**. Só o Gradle do Android a vê; Windows e Web não mudam. O app já tem um `MethodChannel` próprio em `MainActivity.kt` (`calculadoradarf/plataforma`, usado pelo instalador de APK), e este design segue o mesmo padrão. O lado Kotlin é pequeno (receber, filtrar repetição, mostrar, encaminhar toque) e a decisão de inscrição fica no Dart, testável.

**Notícias com o app fechado**
1. *`workmanager` periódico de 15 min* — escolhida (decisão do dono).
2. *Serviço em primeiro plano* — descartado: notificação fixa permanente, restrições do Android 14 para tipos de serviço e gasto de bateria.
3. *Servidor guarda o radar de cada usuário e manda push de notícia* — descartado: guardaria dados pessoais no servidor e duplicaria a regra de relevância em JavaScript.

## Arquitetura

### Visão geral
```
Automação externa ──grava──> Pasta do Drive (dono)
                                   │ (lista a cada 1 min)
                     Apps Script (conta do dono)
                                   │ POST /api/push/relatorio  (Bearer segredo)
                     web_servidor (Vercel) ──JWT RS256──> oauth2.googleapis.com/token
                                   │ FCM HTTP v1 (tópico "relatorios", data-only, HIGH)
                     Android: ServicoPush (Kotlin, FirebaseMessagingService)
                         ├─ app visível ─> MethodChannel "relatorioNovo" ─> EstadoApp lista a pasta (faixa)
                         └─ app fechado/oculto ─> filtra repetição ─> notificação canal "relatorios"
                                                     toque ─> MainActivity (extra) ─> "tocouRelatorio" ─> aba Relatórios

WorkManager (15 min, com rede) ─> isolate de fundo Dart ─> núcleo de notícias ─> flutter_local_notifications
```

### Arquivos novos
| Arquivo | Conteúdo |
|---|---|
| `ferramentas/apps_script/relatorios_push.gs` | Script do gatilho (abaixo). Funções puras (`novosRelatorios`) separadas das que usam `DriveApp`/`UrlFetchApp`. |
| `ferramentas/apps_script/LEIA-ME.md` | Passo a passo de implantação e de troca do segredo (os mesmos passos manuais deste spec). |
| `web_servidor/api/push/relatorio.js` | Endpoint `POST`, `criarRota({ exigirOrigem: false, limite: 30 })`, `criar(dep)` como as outras rotas. |
| `web_servidor/api/_lib/fcm.js` | `lerContaServico(env)`, `assinarJwt(conta, agora)` (RS256 com `node:crypto` `createSign('RSA-SHA256')`), `tokenAcesso(dep)` com cache em memória até `exp - 60 s`, `enviarTopico(dep, topico, data)`. |
| `web_servidor/test/push.test.js` | Testes do endpoint e do JWT com `fetchFalso` (padrão de `test/auxiliar.js`). |
| `web_servidor/test/apps_script.test.js` | Carrega `relatorios_push.gs` com `node:vm` e testa `novosRelatorios`. |
| `app/android/app/src/main/kotlin/.../ServicoPush.kt` | `FirebaseMessagingService`: valida a mensagem, decide entre encaminhar ao Dart e notificar, grava `relatorios/notificado.json`. |
| `app/android/app/src/main/kotlin/.../PushRelatorios.kt` | Inscrição no tópico (`subscribeToTopic`/`unsubscribeFromTopic` + `deleteToken`), canal "relatorios", montagem da notificação e do `PendingIntent`, leitura dos JSON com `org.json`. |
| `app/lib/app/plataforma/segundo_plano.dart` | Android: `@pragma('vm:entry-point') despacharSegundoPlano()` (callback do `workmanager`), `agendarNoticias(ligado, pastaDados)`. |
| `app/lib/app/plataforma/segundo_plano_web.dart` | Stub sem `workmanager` (import condicional `if (dart.library.js_interop)`, como `executor.dart` e `entrada.dart`). |
| `app/lib/app/servicos/locais/noticias_segundo_plano.dart` | `verificarNoticiasEmSegundoPlano(...)` sem `package:flutter`: lê config e radar, aplica a regra existente com a trava e devolve os textos a notificar. Testável com fakes. |
| `app/lib/nucleo/trava_arquivo.dart` | `TravaArquivo`: exclusão mútua entre isolates e engines do mesmo processo (detalhes em Concorrência). |

### Arquivos alterados
| Arquivo | Mudança |
|---|---|
| `app/android/settings.gradle.kts` | `id("com.google.gms.google-services") version "<fixar>" apply false`. |
| `app/android/app/build.gradle.kts` | `if (file("google-services.json").exists()) apply(plugin = "com.google.gms.google-services")`; `implementation(platform("com.google.firebase:firebase-bom:<fixar>"))` + `implementation("com.google.firebase:firebase-messaging")`. Sem o arquivo o build continua, só sem push. |
| `app/android/app/src/main/AndroidManifest.xml` | `<service android:name=".ServicoPush" android:exported="false">` com `com.google.firebase.MESSAGING_EVENT`; `<meta-data android:name="firebase_messaging_auto_init_enabled" android:value="false"/>` (só gera token quem se inscreve) e `firebase_analytics_collection_deactivated=true`. |
| `app/android/app/src/main/kotlin/.../MainActivity.kt` | No canal `calculadoradarf/plataforma`: métodos `inscreverRelatorios {inscrito, pastaDados}` e `relatorioDaPartida`; marca `visivel` em `onStart`/`onStop`; `onNewIntent` com o extra do relatório chama `tocouRelatorio` no Dart; guarda o canal num campo estático (limpo em `cleanUpFlutterEngine`) para o `ServicoPush` encaminhar `relatorioNovo`. |
| `app/pubspec.yaml` | `workmanager: <versão exata>` (o projeto fixa versões exatas). Sem Firebase no `pubspec`. |
| `app/lib/main.dart` | Nada além de garantir que `despacharSegundoPlano` é alcançável (fica em `segundo_plano.dart`, importado por `plataforma.dart`). |
| `app/lib/app/plataforma/plataforma.dart` | Na interface: `inscreverRelatorios(bool, {pastaDados})`, `agendarNoticiasSegundoPlano(bool, {pastaDados})`, `relatorioDaPartida()`, `ouvirPush({aoRelatorioNovo, aoTocarRelatorio})`. `PlataformaReal`: no Android usa o canal e o `workmanager`; no Windows não faz nada. |
| `app/lib/app/plataforma/plataforma_web.dart` e `test/app/apoio/plataforma_falsa.dart` | Implementações vazias / que registram as chamadas. |
| `app/lib/app/plataforma/notificacoes.dart` | Inicialização reutilizável no isolate de fundo (sem `aoTocar`); ids estáveis em vez do contador. |
| `app/lib/nucleo/noticias/estado.dart` | `idNotificacao(titulo, link)`: FNV-1a de 32 bits de `link` (ou `titulo` no resumo) com `& 0x7fffffff`, nunca 0 (o Python usava `abs(hash(link or titulo)) % 2_000_000_000`). O app aberto e a tarefa usam o mesmo id, e uma corrida que escapasse da trava substituiria a notificação em vez de duplicar. |
| `app/lib/integracoes/noticias/servico.dart` | `ServicoNoticias` recebe `Trava trava` (padrão `TravaNula`); o trecho `lerEstado → aplicarBusca → gravarEstado` passa a rodar dentro de `await trava.com(() { ... })`, ainda sem `await` dentro. |
| `app/lib/app/servicos/locais/noticias_local.dart` | `marcarNoticiasLidas` dentro da mesma trava. |
| `app/lib/app/servicos/servicos_isolate.dart` (`criarServicosLocais`) | Cria `TravaArquivo(p.pastaDados)` e passa ao `ServicoNoticias`. |
| `app/lib/app/estado/estado_app.dart` | Inscrição no tópico, push com o app aberto, toque na notificação, agendamento da tarefa (detalhes abaixo); `_notificarNoticias` usa `idNotificacao`. |
| `app/lib/app/telas/relatorios/controle_relatorios.dart` | Consome `estado.tomarRelatorioPedido()` ao entrar na aba (e quando o pedido muda com a aba aberta): depois do `atualizar`, `_abrir(nome, escolha: true)` e, se o nome estava em `relatoriosNovos`, `dispensarRelatoriosNovos()`. |
| `app/lib/app/telas/conta/tela_conta.dart`, `app/lib/app/telas/noticias/tela_noticias.dart` | Texto curto sobre a bateria, só no Android (textos abaixo). |
| `.github/workflows/release.yml` (job `android`) | Grava `app/android/app/google-services.json` a partir do segredo `GOOGLE_SERVICES_JSON`, com conferência. |
| `app/ci/conferir_apk.sh` | Novo item: `string/google_app_id` presente no `aapt2 dump resources` (garante que a release saiu com push). |
| `.gitignore` (raiz do app) | `android/app/google-services.json`. |

### Relatório: fluxo no app (Dart)
**Inscrição no tópico** (`EstadoApp`, thread da interface; a decisão fica no Dart, testável):
- Ao aplicar uma `VisaoRelatorios` (tanto de `_conferirRelatoriosNovos` quanto da aba, via `aplicarRelatoriosNovos`, que passa a receber a visão inteira ou a situação):
  - `situacao == ok` e `itens` não vazio → inscrever. A consulta é `'<pasta>' in parents`, e quem não tem acesso recebe lista vazia (200), não erro. Lista não vazia prova o acesso.
  - `ok` e `itens` vazio, `semConta` ou `novoLogin` → sair do tópico.
  - `semConexao` → não muda nada.
- `EventoConta` com outro e-mail ou queda da sessão por "Sair" → sair do tópico; a próxima listagem decide de novo.
- Na partida, a primeira listagem já reafirma o estado (inscrever é idempotente e cobre a troca de token do FCM).
- Guarda em memória o último estado pedido para não chamar o canal a cada listagem. Falha do canal (sem `google-services.json`, sem Play Services) é engolida e registrada no log, sem aviso ao usuário.
- Ao inscrever pela primeira vez na sessão: `pedirPermissaoNotificacoes()` (hoje só é pedida com "Notificar notícias" ligado). O Android só mostra o pedido enquanto ele não foi negado.
- `pastaDados` segue junto em `inscreverRelatorios` e o Kotlin guarda em `SharedPreferences` para ler os JSON. Assim o Kotlin não adivinha o caminho do `path_provider`.

**Push com o app visível** (`relatorioNovo(nome)` vindo do Kotlin): `unawaited(_conferirRelatoriosNovos())`. A listagem do Drive traz o relatório e a faixa aparece. Sem notificação.

**Toque na notificação**: `tocouRelatorio(nome)` (app vivo) ou `relatorioDaPartida()` (partida a frio, lido uma vez em `_iniciarNotificacoes`). Os dois chamam `abrirRelatorioDaNotificacao(nome)`, que grava `relatorioPedido = nome` e faz `irPara(Aba.relatorios)`. O controle da aba lista, abre o relatório e dispensa a faixa se ele estava nela.

### Relatório: fluxo nativo (Kotlin, `ServicoPush.onMessageReceived`)
1. Aceita só `data.tipo == "relatorio"`, `data.v == "1"` e `data.nome` que case com `^relatorio-abertura-(\d{4})-(\d{2})-(\d{2})\.json$` com data real. O resto é ignorado.
2. App visível (`MainActivity.visivel` e canal presente): posta `relatorioNovo` no canal (thread principal), grava `notificado` e termina.
3. Filtro de repetição, lendo `<pastaDados>/relatorios/indice.json` (campo `avisado`, gravado por `marcarRelatoriosAvisados`/primeira listagem) e `<pastaDados>/relatorios/notificado.json`. Não notifica se `nome <= avisado` ou `nome <= ultimo`. Como o nome é determinado só pela data ISO, a comparação de texto equivale a `maisNovosQue`. Arquivo ausente ou ilegível vale como vazio.
4. `NotificationManagerCompat.areNotificationsEnabled()` falso (permissão negada): não mostra e não grava `notificado`. A faixa aparece na próxima abertura do app, que lista a pasta.
5. Mostra no canal `relatorios` com id `AAAAMMDD` (ex.: 20261128; um repost substitui, não duplica), `ic_notificacao`, `PendingIntent` imutável para `MainActivity` com `action = "<applicationId>.ABRIR_RELATORIO"` e extra `relatorio = nome`. Depois grava `notificado.json` (`{"ultimo": nome}`, escrita em `.tmp` + rename, como `ArmazenamentoArquivos`).

`notificado.json` só é escrito pelo Kotlin. O `indice.json` é só lido (o Dart grava com rename atômico, então a leitura nunca pega arquivo pela metade). No Android o `limpar()` do sair não apaga `relatorios/notificado.json` (o disco lista só a raiz), e tudo bem: a pasta é a mesma para todas as contas.

### Notícias com o app fechado
**Agendamento** (`EstadoApp`, só Android): depois de `aplicarInicial` e a cada `definirNotificar(v)`, chama `plataforma.agendarNoticiasSegundoPlano(v, pastaDados)`. Isso faz:
- `Workmanager().initialize(despacharSegundoPlano)` uma vez;
- ligado: `registerPeriodicTask('noticias_radar', 'noticias_radar', frequency: 15 min, constraints: Constraints(networkType: connected), existingWorkPolicy: update, inputData: {'pastaDados': ...})`;
- desligado: `cancelByUniqueName('noticias_radar')`.

A opção já vem ligada por padrão (`noticias_notificar` padrão `true`, como no Python). Com a versão nova, a tarefa fica agendada para todos os usuários Android que não desligaram a opção.

**Execução** (`despacharSegundoPlano` → `Workmanager().executeTask`), num engine Flutter separado criado pelo WorkManager, no mesmo processo do app quando ele está vivo:
1. `DartPluginRegistrant.ensureInitialized()`. `pastaDados` vem do `inputData` (sem `path_provider`).
2. `ArmazenamentoArquivos(pastaDados)` + `Repositorio(disco)`. Lê `config.json` com `lerConfigParaGravar` (config ilegível → termina com sucesso, sem notificar). Só lê, nunca grava a config.
3. Opção `noticias_notificar == false` ou radar vazio → termina.
4. `precisaAtualizar(lerEstado(disco))` falso (busca há menos de 10 min, feita pelo app ou pela tarefa) → termina. É a mesma porta do `NoticiasLocal.atualizarNoticias`.
5. `ServicoNoticias(cliente: http.Client(), armazenamento: disco, trava: TravaArquivo(pastaDados)).atualizar(radar, detalhes: false)`. É o mesmo código do app: `aplicarBusca` marca `vistos`, e só o que não estava visto vira "nova". Sem `detalhes`, a tarefa não escreve `noticias_detalhes.json` (as prévias ficam para o app aberto).
6. `textosNotificacao(novas)` → `flutter_local_notifications` (inicializado no engine de fundo com as mesmas configurações e o canal `noticias_radar`), com `idNotificacao`. O payload é o link, como hoje. O toque cai no fluxo existente: `payloadDaPartida` a frio, `onDidReceiveNotificationResponse` com o app vivo.
7. Devolve `true` (sucesso) mesmo com erro de rede. A próxima rodada de 15 min tenta de novo, sem acumular *backoff*.

O passo 2–6 fica em `verificarNoticiasEmSegundoPlano` (sem Flutter, com dependências injetadas) e o despachante só cola os plugins.

**Como o isolate de fundo acessa armazenamento e serviços.** Ele não usa `ServicosIsolate` nem `ServicosLocais`: eles montam sincronização, Google, timers e Yahoo, e um segundo `Repositorio` "dono" violaria a regra de um só dono por isolate. A tarefa monta só o necessário, com as mesmas classes puras do núcleo e das integrações (`ArmazenamentoArquivos`, `Repositorio` só para leitura, `ServicoNoticias`, `lerEstado`/`aplicarBusca`/`textosNotificacao`). Nenhuma delas depende de `package:flutter` nem de plugins. O `executarEmIsolate` (parse do RSS) funciona no engine de fundo. **Não há bloqueio aqui.**

### Concorrência (dois escritores de `noticias.json`)
Escritores: o isolate de serviços do app (`atualizar` e `marcarLidas`) e o engine da tarefa. Os dois rodam no mesmo processo Android quando o app está vivo. Sem coordenação, os dois leriam o mesmo `vistos`, e cada um notificaria a mesma notícia. A gravação tardia de um também desfaria o `lidasAte` do outro (o selo de não lidas voltaria).
- `File.lock()` do Dart usa `fcntl`, que é por processo, e não protege dois isolates do mesmo processo. Por isso a trava é por **criação exclusiva de arquivo**: `TravaArquivo.com(secao)` cria `<pastaDados>/noticias.trava` com `File.createSync(exclusive: true)` (conteúdo: hora), executa `secao` (síncrona, milissegundos) e apaga o arquivo no `finally`. Ocupada: tenta de novo a cada 50 ms por até 10 s. Uma trava com mais de 30 s é considerada órfã (engine morto no meio) e é removida. Esgotado o tempo, lança, e quem chamou trata como falha de rodada.
- Ficam dentro da trava: `lerEstado → aplicarBusca → gravarEstado` (`ServicoNoticias.atualizar`) e `marcarLidas`. A busca de rede fica fora (o trecho protegido continua curto). Quem entra por segundo já vê os `vistos` do primeiro e não recebe "novas" repetidas.
- `noticias_detalhes.json` continua com um só escritor (o app). `config.json` só é escrito pelo app. O `.tmp` fixo de `ArmazenamentoArquivos` não colide porque as duas gravações de `noticias.json` estão dentro da trava.
- Web: `TravaNula` (o `servicos_web` tem um só escritor).
- Com o app vivo, a tarefa e o timer de 60 s do app podem rodar juntos. A porta de 10 min e a trava garantem uma busca útil e zero duplicatas. O selo do app só reflete o que a tarefa gravou no próximo evento de notícias ou ao abrir a aba (aceitável).

### Push de relatório dispara verificação de notícias?
Não vale. O relatório sai uma vez por dia, então o ganho é no máximo uma verificação adiantada por dia. Para isso o Kotlin precisaria enfileirar uma tarefa do `workmanager`, que guarda o *callback handle* e as chaves do `inputData` em detalhes internos do plugin, e esse acoplamento quebra em atualização de versão. A tarefa de 15 min já cobre.

### Limitações (documentadas)
- **Forçar parada** (Configurações → Forçar parada): o Android cancela os trabalhos do WorkManager e não entrega FCM até o app ser aberto de novo.
- **Economia de bateria / Doze / buckets de standby**: a tarefa periódica pode atrasar bastante (em apps pouco usados, até uma vez por dia). O push de alta prioridade costuma furar o Doze, mas o FCM pode rebaixar a prioridade de apps que recebem push de alta prioridade sem mostrar notificação. Por isso o push só não mostra notificação quando o app está visível.
- Aparelho sem Google Play Services: sem push. A tarefa de notícias funciona.
- Fabricantes com gerenciadores agressivos (Xiaomi, Samsung "suspensão") podem matar a tarefa. Não há o que fazer além do texto de aviso.

## Formatos

### Tópico FCM
`relatorios` (um só, para todos que acessam a pasta). Só o servidor envia (exige a conta de serviço). Qualquer instância do app pode se inscrever, e quem extrair a config do APK público também. O que vaza é só "existe o relatório da data X". O conteúdo continua protegido pela permissão da pasta no Drive. Risco aceito.

### Payload FCM (servidor → FCM)
```json
{
  "message": {
    "topic": "relatorios",
    "data": { "tipo": "relatorio", "v": "1", "nome": "relatorio-abertura-2026-11-28.json" },
    "android": { "priority": "HIGH", "ttl": "86400s", "collapse_key": "relatorios" }
  }
}
```
Só `data` (sem `notification`), para o `ServicoPush` rodar com o app fechado e decidir. TTL de 24 h: relatório mais antigo que isso não é novidade, e a faixa do app cobre. `collapse_key`: aparelho offline recebe só o último.

### Endpoint `POST /api/push/relatorio`
- Cabeçalho `Authorization: Bearer <PUSH_SEGREDO>`; corpo `application/json` `{"nome":"relatorio-abertura-AAAA-MM-DD.json"}`, até 1 KB, sem outros campos.
- Respostas: `204` enviado; `401 {"erro":"segredo"}`; `400 {"erro":"nome"}` (formato, data inexistente, campo extra, corpo grande); `405` outro método; `429` limite; `500 {"erro":"configuracao"}` (variáveis ausentes ou inválidas); `502 {"erro":"fcm"}` (token ou envio falhou; o script tenta de novo). Tudo com `cache-control: no-store`.
- Segredo: `timingSafeEqual(sha256(recebido), sha256(PUSH_SEGREDO))`. O hash iguala os tamanhos e não revela o comprimento. `PUSH_SEGREDO` com menos de 32 caracteres é tratado como configuração inválida (500).
- O endpoint não registra o segredo nem o corpo em log.

### Variáveis de ambiente do Vercel
| Nome | Conteúdo |
|---|---|
| `PUSH_SEGREDO` | 32 bytes aleatórios em base64url (o dono gera). |
| `FIREBASE_CONTA_SERVICO_B64` | JSON da conta de serviço em base64 (evita problema com as quebras de linha da `private_key`). Usados: `project_id`, `client_email`, `private_key`. |

JWT: cabeçalho `{"alg":"RS256","typ":"JWT"}`; claims `iss = client_email`, `scope = "https://www.googleapis.com/auth/firebase.messaging"`, `aud = "https://oauth2.googleapis.com/token"`, `iat`, `exp = iat + 3600`. Troca: `POST https://oauth2.googleapis.com/token` com `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=<jwt>`. Envio: `POST https://fcm.googleapis.com/v1/projects/<project_id>/messages:send`. Só `fetch` e `node:crypto` do Node 22, sem dependências npm.

### Apps Script (`relatorios_push.gs`)
Propriedades do script (`PropertiesService.getScriptProperties()`):
| Chave | Valor |
|---|---|
| `URL_PUSH` | `https://<domínio do Vercel>/api/push/relatorio` |
| `SEGREDO_PUSH` | o mesmo `PUSH_SEGREDO` |
| `ULTIMO_NOME` | maior nome já enviado com sucesso (o script mantém) |

Comportamento de `verificarRelatorios()` (gatilho de tempo `everyMinutes(1)`):
1. `LockService.getScriptLock().tryLock(5000)`. Se falhar, sai (uma execução anterior ainda está rodando).
2. `DriveApp.searchFiles("'1pIy2wYGucMq_1Jitg96yWy8Bxu4ytn5B' in parents and trashed = false and title contains 'relatorio-abertura-' and modifiedDate > '<agora − 3 dias, RFC 3339>'")`. A janela mantém a execução barata.
3. `novosRelatorios(nomes, ultimo)` (função pura): nomes que casam com o padrão e data real, maiores que `ultimo`, em ordem crescente. **Primeira execução** (`ULTIMO_NOME` ausente): grava o maior nome encontrado e não envia nada (não dispara avisos antigos).
4. Para cada novo, em ordem: `UrlFetchApp.fetch(URL_PUSH, {method: 'post', contentType: 'application/json', headers: {Authorization: 'Bearer ' + segredo}, payload: JSON.stringify({nome}), muteHttpExceptions: true})`. Com `204`, grava `ULTIMO_NOME = nome`. Com outro status, para e tenta no próximo minuto (entrega pelo menos uma vez; o app filtra repetição). Com `400`, avança `ULTIMO_NOME` assim mesmo e registra no log (repetir não adianta).
5. Reescrita de um arquivo já existente (mesmo nome, `modifiedTime` novo) não é relatório novo e não envia.

## Segurança
- **Segredo compartilhado** só nas propriedades do script e no Vercel. Comparação em tempo constante. Troca: gerar outro, atualizar os dois lados (alguns minutos sem push, sem dano).
- **Conta de serviço dedicada** com só o papel "Firebase Cloud Messaging API Admin" (`roles/firebasecloudmessaging.admin`), em vez da `firebase-adminsdk` padrão (papéis amplos). A chave fica só na variável do Vercel. Se vazar, revogar a chave no Google Cloud.
- **Payload** sem dado pessoal: só o nome do arquivo (que é uma data). Nada de e-mail, conteúdo ou link do Drive.
- **Servidor sem estado de usuário**: não guarda tokens nem lista de aparelhos (tópico).
- **`google-services.json` fora do repositório.** O Firebase diz que o arquivo não é secreto (a chave de API vai dentro do APK de qualquer jeito), mas o repositório é público:
  - a varredura de segredos do GitHub alerta chaves `AIza…`;
  - forks compilariam apps registrados no nosso projeto Firebase;
  - mantém o padrão já usado para `assets/google/credentials.json`, que vem do segredo `GOOGLE_CREDENTIALS` no CI.

  Fica no segredo `GOOGLE_SERVICES_JSON` e no `.gitignore`. Além disso, o dono restringe a chave de API no Google Cloud ao app Android (pacote `io.github.joaogabrielot.calculadoradarf` + SHA-1 do certificado de release) e às APIs "Firebase Installations" e "FCM Registration".
- **Auto-init do FCM desligado**: só gera token quem acessa a pasta e se inscreve. Ao sair do tópico também chama `deleteToken()`.
- **Endpoint sem CORS útil** (`exigirOrigem: false`, chamado de servidor a servidor), com limite por IP de `criarRota` e erro genérico em exceção.

## CI de release
- Job `android`, passo "Preparar versão e credencial": se `GOOGLE_SERVICES_JSON` estiver vazio ou não contiver `"package_name": "io.github.joaogabrielot.calculadoradarf"`, gera `::error::Segredo GOOGLE_SERVICES_JSON ausente ou de outro pacote` e para. Senão grava em `app/android/app/google-services.json` (UTF-8 sem BOM: `Set-Content -Encoding utf8` no pwsh 7 já não põe BOM, mas conferir).
- `conferir_apk.sh`: `string/google_app_id` presente.
- Jobs `testes` (Windows), `windows` e `web` não mudam. `flutter build windows` e `flutter build web` não veem Firebase (está só no Gradle). O `workmanager` não tem implementação Windows e, na Web, só é importado pelo arquivo `io` do import condicional. Conferir na primeira execução que o tempo do job Windows não mudou.
- Testes do servidor (`node --test` no job `web`) pegam os arquivos novos de `web_servidor/test` sem mudar o workflow.

## Textos da interface (exatos)
- Canal de relatórios (Kotlin): id `relatorios`, nome **"Relatórios"**, descrição **"Aviso de relatório de abertura novo"**, importância padrão (`IMPORTANCE_DEFAULT`).
- Notificação de relatório: título **"Novo relatório de abertura"**, texto **"Relatório de 28/11/2026. Toque para abrir."** (data `DD/MM/AAAA` tirada do nome).
- Canal de notícias: o atual (`noticias_radar`, "Notícias do radar"); títulos e textos de `textosNotificacao`, sem mudança.
- Aba Notícias, celular (subtítulo de `_Notificar`, hoje "Com o app aberto ou em segundo plano"): no Android passa a **"Também com o app fechado; pode atrasar em economia de bateria"**. No Windows continua "Com o app aberto ou em segundo plano".
- Conta → Configurações, abaixo de "Notificar notícias relevantes", só no Android, em fonte 11 e `textoSuave` (como em `_Notificar`): **"Também com o app fechado; pode atrasar em economia de bateria"**.
- Nenhum texto novo de erro para o usuário: falhas do push e da tarefa só vão para o log.

## Testes
**Dart (`flutter test`, rodam no Windows e no CI)**
- `TravaArquivo` (pasta temporária): exclusão (segunda chamada espera a primeira); trava órfã > 30 s é removida; tempo esgotado lança; `finally` apaga mesmo com exceção na seção.
- `ServicoNoticias.atualizar` com trava e cliente HTTP falso: duas chamadas concorrentes com a mesma notícia relevante → uma devolve a notícia, a outra devolve vazio; `marcarLidas` concorrente não perde `lidasAte`.
- `verificarNoticiasEmSegundoPlano`: opção desligada; radar vazio; config ilegível; porta de 10 min; devolve os mesmos textos de `textosNotificacao`; não grava `noticias_detalhes.json`. E o cenário cruzado: a tarefa notifica e depois o `NoticiasLocal` do app não emite as mesmas `novas`, e o contrário também.
- `idNotificacao`: estável, positivo, nunca 0, link vazio usa o título.
- `EstadoApp` com `PlataformaFalsa`: `ok`+itens → inscreve uma vez e pede permissão; `ok` vazio, `semConta`, `novoLogin` → sai; `semConexao` → nada; troca de e-mail e sair → sai; `relatorioNovo` → nova listagem, sem notificação; `tocouRelatorio`/`relatorioDaPartida` → aba Relatórios e `relatorioPedido`; `definirNotificar` agenda e cancela a tarefa; erro do canal não vira aviso.
- `ControleRelatorios`: com relatório pedido, abre aquele (mesmo não estando no cache antes da listagem) e dispensa a faixa se ele estava nela.
- Widgets: o texto da bateria aparece com plataforma Android e não aparece no Windows nem na Web (Conta e Notícias, celular). Os goldens afetados são atualizados, conferidos com `conferidor-visual`.

**Node (`node --test` em `web_servidor`)**
- `push.test.js`: `GET` → 405; sem `Authorization`, segredo errado e segredo de outro tamanho → 401 sem chamar `fetch`; nomes inválidos (`../x`, `relatorio-abertura-2026-02-30.json`, sem `.json`, campo extra, corpo > 1 KB, JSON inválido) → 400; sem variáveis ou `PUSH_SEGREDO` curto → 500; sucesso → `fetch` chamado para o token e para `messages:send` com a URL do `project_id` e o corpo exato do payload; JWT verificado com um par RSA gerado no teste (`generateKeyPairSync`): assinatura, `iss`, `scope`, `aud`, `exp - iat == 3600`; o segundo envio reaproveita o token em cache, e o token vencido é renovado (`agora` falso); FCM 4xx/5xx → 502; resposta sem o segredo.
- `apps_script.test.js`: `novosRelatorios` com lista vazia, primeira execução, nomes fora do padrão, data inexistente, ordem crescente e mesmo nome reescrito.

**Só em aparelho (roteiro manual, Android 13+ e um Android 10)**
1. App fechado (removido dos recentes): criar um relatório de teste na pasta → notificação em ≤ ~1 min; tocar → abre em Relatórios no relatório (partida a frio).
2. App em segundo plano, vivo: o mesmo, e o toque cai no `onNewIntent`.
3. App visível: nenhuma notificação; a faixa aparece.
4. Permissão negada: nada aparece; ao abrir o app, a faixa aparece.
5. Push repetido (rodar o script de novo com `ULTIMO_NOME` anterior): uma notificação só.
6. Conta sem acesso à pasta: não se inscreve (enviar push de teste → nada).
7. Sair da conta → push de teste não chega.
8. Notícias: ligar a opção, fechar o app e forçar a tarefa com `adb shell cmd jobscheduler run -f io.github.joaogabrielot.calculadoradarf <id>` (ou esperar 15 min) → notificação; abrir o app → a mesma notícia não é avisada de novo; desligar a opção → a tarefa some (`adb shell dumpsys jobscheduler`).
9. Forçar parada → nada chega até abrir o app (confirma a limitação).
10. Build sem `google-services.json` (local): o app abre normalmente, sem push e sem aviso.

## Passos manuais do dono
1. **Firebase**: em console.firebase.google.com, criar o projeto (pode ser no mesmo projeto do Google Cloud do OAuth) e desligar o Google Analytics.
2. Adicionar o app Android com o pacote `io.github.joaogabrielot.calculadoradarf` e o SHA-1 da keystore de release (`keytool -list -v -keystore upload.jks -alias calculadoradarf`). Baixar o `google-services.json`.
3. No GitHub, em Settings → Secrets → Actions, criar `GOOGLE_SERVICES_JSON` com o conteúdo do arquivo. Para build local, copiar o arquivo para `app/android/app/` (ignorado pelo git).
4. No Google Cloud do projeto: conferir que a "Firebase Cloud Messaging API (V1)" está ativada. Em Credenciais, restringir a chave de API criada pelo Firebase a "Apps Android" (pacote + SHA-1) e às APIs "Firebase Installations API" e "FCM Registration API".
5. **Conta de serviço**: IAM → Contas de serviço → criar `push-relatorios`, só com o papel "Firebase Cloud Messaging API Admin". Gerar uma chave JSON e convertê-la para base64 (`[Convert]::ToBase64String([IO.File]::ReadAllBytes('chave.json'))`). Apagar o arquivo da chave depois.
6. **Segredo**: gerar com `node -e "console.log(require('crypto').randomBytes(32).toString('base64url'))"`.
7. **Vercel** (projeto do `web_servidor`), em Settings → Environment Variables (Production): `PUSH_SEGREDO` e `FIREBASE_CONTA_SERVICO_B64`. Reimplantar.
8. **Apps Script**, logado na conta dona da pasta: em script.google.com, criar o projeto "Calculadora DARF – push" e colar `ferramentas/apps_script/relatorios_push.gs`. Em Configurações do projeto → Propriedades do script, criar `URL_PUSH` e `SEGREDO_PUSH`.
9. Executar `verificarRelatorios` uma vez à mão e autorizar os escopos pedidos: Drive (leitura), conexão externa e propriedades. Essa primeira execução só grava `ULTIMO_NOME`.
10. Em Acionadores, adicionar `verificarRelatorios`, baseado em tempo, a cada minuto, com notificação de falha "diariamente".
11. Teste ponta a ponta: apagar `ULTIMO_NOME` (ou pôr o nome do penúltimo relatório) e executar → push no celular.

## Rollback
- **Parar o push na hora**: desativar o acionador do Apps Script (ou apagar `PUSH_SEGREDO` no Vercel, e o endpoint passa a responder 500). Os apps continuam funcionando, só sem a notificação de relatório.
- **Endpoint**: reverter o commit e reimplantar no Vercel. Nada mais depende dele.
- **App**: a versão de reversão deve **manter** o `workmanager` e chamar `cancelByUniqueName('noticias_radar')` na partida, e manter o serviço FCM declarado, sem inscrever e saindo do tópico. Remover o plugin direto deixaria trabalhos agendados apontando para uma classe inexistente (erros no log do WorkManager, sem efeito para o usuário, mas sujeira). Numa versão seguinte, os dois podem sair.
- **Dados**: os arquivos novos (`noticias.trava`, `relatorios/notificado.json`) são ignoráveis por versões antigas.

## Riscos
| Risco | Mitigação |
|---|---|
| Cota do Apps Script em conta gratuita: 90 min/dia de execução de acionadores; 1.440 execuções × ~1–2 s ≈ 24–48 min/dia. | Busca com janela de 3 dias, sem baixar conteúdo; se a cota apertar, limitar o acionador ao horário em que a automação grava (o log do script mostra o horário real). |
| FCM rebaixa a prioridade se o app recebe push alto sem mostrar notificação. | O push só não notifica com o app visível, ou quando é repetido (caso raro). |
| Corrida entre a tarefa e o app (dois isolates no mesmo processo). | `TravaArquivo` por criação exclusiva (`fcntl` não serve) + porta de 10 min + ids estáveis. |
| Trava órfã se o engine morrer dentro da seção. | Seção curta e síncrona; trava com mais de 30 s é removida. |
| `minSdk` exigido pela BoM do Firebase maior que o `flutter.minSdkVersion`. | Conferir na implementação; se for preciso, fixar `minSdk` explícito no `build.gradle.kts` e anotar nas notas da release. |
| Tamanho do APK (+1–2 MB do `firebase-messaging`/Play Services). | Aceito. |
| A automação externa muda o padrão de nome. | O script e o app ignoram nomes fora do padrão; a aba continua listando como hoje. |
| Usuário com a opção de notícias ligada (padrão) passa a receber avisos com o app fechado sem ter pedido. | O texto novo explica; a opção continua desligando tudo. Registrar nas notas da release. |
| O caminho de `pastaDados` muda entre versões. | O app manda o caminho a cada inscrição/agendamento (`inputData` e `SharedPreferences`), sem caminho fixo no Kotlin. |

## O que foi verificado no código e o que é suposição
- **Verificado**:
  - `aplicarBusca` marca `vistos` e é a única fonte das "novas".
  - `textosNotificacao` e os ids por contador (`_proximaNotificacao`) estão em `estado_app.dart`.
  - `ArmazenamentoArquivos` grava em `.tmp` fixo + rename.
  - `config.json` é JSON puro (`noticias_notificar`, padrão `true`).
  - O índice dos relatórios tem `avisado` com a semântica de `maisNovosQue`.
  - A listagem do Drive é uma consulta `in parents` (sem acesso → lista vazia).
  - `MainActivity.kt` já tem o canal `calculadoradarf/plataforma`.
  - O CI grava `credentials.json` a partir de segredo.
  - O `web_servidor` não tem dependências, e `criarRota` aceita `exigirOrigem: false`.
  - O CMake do `firebase_core` para Windows baixa o SDK de 957 MB.
- **Suposições a confirmar na implementação**:
  - a versão do `workmanager` compatível com Flutter 3.47.9 e o nome exato da API (`existingWorkPolicy`/`ExistingPeriodicWorkPolicy`);
  - o `minSdk` da BoM do Firebase;
  - o `executarEmIsolate` funcionando no engine do WorkManager (esperado; senão usar `executarSemIsolate` na tarefa);
  - o horário real em que a automação grava (afeta só a mitigação de cota).
