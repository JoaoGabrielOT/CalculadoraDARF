# Notificações com o app fechado + grade de relatórios — Plano

> Execução: frentes em paralelo, cada uma com seu implementador numa worktree própria (pedido do dono). Merge uma frente de cada vez em `migracao-flutter`, com a suíte rodando a cada merge. Revisão por frente em paralelo; depois uma revisão final da branch; depois a release.

**Specs:**
- `docs/superpowers/specs/2026-11-28-notificacoes-app-fechado-design.md` (frentes A, C1 e C2)
- `docs/superpowers/specs/2026-11-28-relatorios-grade-ativos-design.md` (frente B)

## Restrições globais
- **Commits:** `app/lib/nucleo/armazenamento_chave_valor.dart` e `app/test/app/telas/formularios/form_saldo_test.dart` têm mudanças alheias. Não tocar, não incluir.
- **Dependências e versões:** versões exatas no `pubspec`. Sem Firebase no `pubspec`. Única dependência Flutter nova: `workmanager`. No `web_servidor`, sem dependências npm.
- **Textos e segurança:** textos exatos e passos de segurança conforme o spec. Nenhum segredo nem `google-services.json` no repositório.
- **Telas:** controles da repaginada (kit `controles.dart`); 40 px no PC e 48 px no celular; sem cor nova.
- **Verificação:** `flutter analyze`, `flutter test --exclude-tags vivo` e `node --test` (em `web_servidor`) passando.

## Frente A — servidor de push e Apps Script
**Dono de:** `web_servidor/api/push/**`, `web_servidor/api/_lib/fcm.js`, `web_servidor/test/push.test.js`, `web_servidor/test/apps_script.test.js`, `ferramentas/apps_script/**`.
**Spec:** "Arquivos novos" (linhas do servidor e do Apps Script), "Formatos" (tópico, payload, endpoint, variáveis, Apps Script), "Segurança", e os testes de "Testes › Node".
**Pronto quando:** `node --test` passa com os casos listados no spec, e o LEIA-ME tem os passos manuais 5 a 11.

## Frente C1 — push no Android e integração no app
**Dono de:**
- Android: `app/android/**`, incluindo os Kotlin `ServicoPush.kt` e `PushRelatorios.kt`, o `MainActivity`, o `AndroidManifest` e o Gradle;
- `.github/workflows/release.yml` (job android) e `app/ci/conferir_apk.sh`;
- o `.gitignore` do app;
- em `app/lib/app/plataforma/plataforma.dart`, `plataforma_web.dart` e `test/app/apoio/plataforma_falsa.dart`: só os métodos de push (`inscreverRelatorios`, `relatorioDaPartida`, `ouvirPush`);
- em `estado_app.dart`: inscrição no tópico, push com o app aberto, toque na notificação e `tomarRelatorioPedido`;
- em `app/lib/app/telas/relatorios/controle_relatorios.dart`: só o consumo de `tomarRelatorioPedido`, mudança mínima, porque a frente B mexe nas telas de Relatórios.

**Spec:** "Relatório: fluxo no app (Dart)", "Relatório: fluxo nativo (Kotlin)", "Arquivos alterados" (linhas de Android, plataforma, estado_app, controle_relatorios, CI e .gitignore), "CI de release", textos do canal e da notificação de relatório, e os testes de "Testes › Dart" (EstadoApp, ControleRelatorios).
**Pronto quando:**
- os testes Dart do push passam;
- `flutter build apk --release` passa localmente sem `google-services.json` (o build continua, só sem push);
- o CI confere o segredo.

## Frente C2 — notícias com o app fechado (WorkManager)
**Dono de:**
- `app/pubspec.yaml` (`workmanager`);
- `app/lib/app/plataforma/segundo_plano.dart` e `segundo_plano_web.dart`;
- `app/lib/app/servicos/locais/noticias_segundo_plano.dart`;
- `app/lib/nucleo/trava_arquivo.dart`;
- `app/lib/app/plataforma/notificacoes.dart`;
- `app/lib/nucleo/noticias/estado.dart` (`idNotificacao`);
- `app/lib/integracoes/noticias/servico.dart` (trava);
- `app/lib/app/servicos/locais/noticias_local.dart`;
- `servicos_isolate.dart` (`criarServicosLocais`);
- os textos de bateria em `tela_conta.dart` e `tela_noticias.dart`;
- em `plataforma.dart`, `plataforma_web.dart` e `plataforma_falsa.dart`: só `agendarNoticiasSegundoPlano`;
- em `estado_app.dart`: só o agendamento em `definirNotificar`/início e `_notificarNoticias` com `idNotificacao`.

**Spec:** "Notícias com o app fechado", "Concorrência", "Limitações", textos da bateria, e os testes de "Testes › Dart" (TravaArquivo, ServicoNoticias com trava, verificarNoticiasEmSegundoPlano, idNotificacao, widgets do texto de bateria).
**Pronto quando:** os testes listados passam e os goldens afetados de Conta e Notícias estão atualizados.

## Frente B — grade de cards dos relatórios
**Dono de:** telas de Relatórios (`vista_relatorio.dart`, `cartao_ativo.dart` e arquivos novos da grade), com seus testes e os goldens `relatorios_*`.
**Spec:** design da grade.

## Ordem de merge
B → A → C2 → C1. As frentes C1 e C2 tocam `plataforma*` e `estado_app` em métodos diferentes; o conflito, se houver, é resolvido no merge. Depois:
1. regenerar todos os goldens e conferir com o `conferidor-visual`;
2. revisão final da branch;
3. passos manuais do dono (Firebase, segredo no GitHub, Vercel, Apps Script);
4. versão 2.13.0 e release.
