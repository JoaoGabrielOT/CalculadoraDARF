# Push dos relatórios de abertura (Apps Script)

O script `relatorios_push.gs` roda na conta dona da pasta do Drive, a cada minuto. Quando aparece um `relatorio-abertura-AAAA-MM-DD.json` novo, ele faz `POST` em `/api/push/relatorio` do `web_servidor` (segredo compartilhado), e o servidor envia o FCM para o tópico `relatorios`.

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
   - `ULTIMO_NOME` não precisa criar: o script mantém.
9. Executar `verificarRelatorios` uma vez à mão e autorizar os escopos pedidos: Drive (leitura), conexão externa e propriedades. Essa primeira execução só grava `ULTIMO_NOME`, sem enviar nada.
10. Em Acionadores, adicionar `verificarRelatorios`, baseado em tempo, a cada minuto, com notificação de falha "diariamente".
11. **Teste ponta a ponta**: nas propriedades do script, ponha em `ULTIMO_NOME` o nome do penúltimo relatório e execute `verificarRelatorios`. O push do último relatório chega no celular. A busca olha só os arquivos modificados nos últimos 3 dias: se o gatilho ficar parado mais de 3 dias, os relatórios desse período não geram aviso.

## Trocar o segredo
Gerar outro (passo 6), atualizar `PUSH_SEGREDO` no Vercel (e reimplantar) e `SEGREDO_PUSH` no script. Alguns minutos sem push, sem dano.

## Parar o push na hora
Desativar o acionador do Apps Script, ou apagar `PUSH_SEGREDO` no Vercel (o endpoint passa a responder 500).

## Comportamento
- Só nomes no padrão e com data real contam. Reescrever um arquivo existente não envia de novo.
- Resposta `204` avança `ULTIMO_NOME`; `400` avança e registra no log; qualquer outra resposta para e tenta no minuto seguinte (entrega pelo menos uma vez; o app filtra repetição).
- Os testes de `novosRelatorios` rodam em Node: `node --test` em `web_servidor`.
