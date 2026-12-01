# Push dos relatórios, abertura e fechamento (Apps Script)

O script `relatorios_push.gs` roda na conta dona da pasta do Drive, a cada minuto. Quando aparece um `relatorio-abertura-AAAA-MM-DD.json` ou `relatorio-fechamento-AAAA-MM-DD.json` novo, ele faz `POST` em `/api/push/relatorio` do `web_servidor` (segredo compartilhado), e o servidor envia o FCM para o tópico `relatorios`.

Nenhum segredo fica no repositório: o segredo e a chave da conta de serviço ficam só nas variáveis do Vercel e nas propriedades do script.

## Passos (depois do Firebase e do `google-services.json`, que são os passos 1 a 4 do spec)

5. **Conta de serviço**: no Google Cloud, IAM, Contas de serviço, criar `push-relatorios` só com o papel "Firebase Cloud Messaging API Admin". Gerar uma chave JSON e converter para base64:
   `[Convert]::ToBase64String([IO.File]::ReadAllBytes('chave.json'))`
   Apagar o arquivo da chave depois.
6. **Segredo**: gerar com
   `node -e "console.log(require('crypto').randomBytes(32).toString('base64url'))"`
7. **Vercel** (projeto do `web_servidor`), Settings, Environment Variables (Production): `PUSH_SEGREDO` (o segredo) e `FIREBASE_CONTA_SERVICO_B64` (a chave em base64). Reimplantar.
8. **Apps Script**, logado na conta dona da pasta: em script.google.com, criar o projeto "Calculadora DARF – push" e colar `relatorios_push.gs`. Em Configurações do projeto, Propriedades do script, criar:
   - `URL_PUSH`: `https://<domínio do Vercel>/api/push/relatorio`
   - `SEGREDO_PUSH`: o mesmo valor de `PUSH_SEGREDO`
   - `ULTIMO_ABERTURA` e `ULTIMO_FECHAMENTO` não precisa criar: o script mantém (um por tipo).
9. Executar `inicializarPorTipo` uma vez à mão e autorizar os escopos pedidos: Drive (leitura), conexão externa e propriedades. Ela só grava `ULTIMO_ABERTURA` e `ULTIMO_FECHAMENTO` com o maior nome atual de cada tipo, sem enviar nada.
10. Em Acionadores, adicionar `verificarRelatorios`, baseado em tempo, a cada minuto, com notificação de falha "diariamente".
11. **Teste ponta a ponta**: nas propriedades do script, ponha em `ULTIMO_FECHAMENTO` (ou `ULTIMO_ABERTURA`) o nome do penúltimo relatório daquele tipo e execute `verificarRelatorios`. O push do último relatório chega no celular. A busca olha só os arquivos modificados nos últimos 3 dias: se o gatilho ficar parado mais de 3 dias, os relatórios desse período não geram aviso.

## Trocar o segredo
Gerar outro (passo 6), atualizar `PUSH_SEGREDO` no Vercel (e reimplantar) e `SEGREDO_PUSH` no script. Alguns minutos sem push, sem dano.

## Parar o push na hora
Desativar o acionador do Apps Script, ou apagar `PUSH_SEGREDO` no Vercel (o endpoint passa a responder 500).

## Comportamento
- Só nomes no padrão (abertura ou fechamento) e com data real contam. Reescrever um arquivo existente não envia de novo.
- O controle é por tipo: cada tipo compara o nome com o último do próprio tipo (`ULTIMO_ABERTURA`, `ULTIMO_FECHAMENTO`). Os novos dos dois tipos saem juntos, em ordem de data e depois tipo. Um tipo sem propriedade só grava o ponto de partida naquela execução, sem enviar nada daquele tipo.
- Resposta `204` avança a propriedade do tipo do nome; `400` avança e registra no log; qualquer outra resposta para e tenta no minuto seguinte (entrega pelo menos uma vez; o app filtra repetição).
- Os testes das funções puras (`novosRelatorios`, `maiorNome`, `chaveDoNome`) rodam em Node: `node --test` em `web_servidor`.

## Atualizar da 2.17 para a 2.18 (quem já tinha o script só da abertura)
1. **Colar o novo script** só depois que a release 2.18.0 publicar o servidor, e **fora das janelas 7h45–8h05 e 18h30–18h50**, para nenhum relatório sair no meio da troca. Em script.google.com, abrir o projeto "Calculadora DARF – push" (logado na conta dona da pasta), abrir o arquivo do script, apagar todo o conteúdo, colar o `ferramentas/apps_script/relatorios_push.gs` do repositório (versão da tag 2.18.0) e salvar.
2. **Inicializar as propriedades por tipo, sem disparar push antigo:** no editor, escolher a função `inicializarPorTipo` e clicar em Executar (se pedir autorização, aceitar os mesmos escopos de antes). Ela só grava `ULTIMO_ABERTURA` e `ULTIMO_FECHAMENTO`. Conferir em Configurações do projeto, Propriedades do script, que as duas existem; `ULTIMO_NOME` pode ser apagado (não é mais lido depois da migração).
3. **Não mexer no acionador:** `verificarRelatorios` a cada minuto continua igual.
4. **Opcional, teste ponta a ponta:** pôr em `ULTIMO_FECHAMENTO` o nome do fechamento anterior ao último e executar `verificarRelatorios`; o push "Novo relatório de fechamento" deve chegar no celular com a 2.18.0.

Até o script novo ser colado, o push da abertura continua funcionando e o fechamento aparece só pela faixa ao abrir o app.
