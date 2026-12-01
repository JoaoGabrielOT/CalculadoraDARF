// Gatilho de push dos relatórios (abertura e fechamento) da Calculadora DARF.
// Roda na conta dona da pasta do Drive, com gatilho de tempo de 1 minuto.
// Funções puras no topo (testadas em Node); as que usam serviços do Google embaixo.
// O controle é por tipo: ULTIMO_ABERTURA e ULTIMO_FECHAMENTO guardam o último nome
// enviado de cada tipo (dentro de um tipo, a ordem do texto é a da data).

var PASTA_RELATORIOS = '1pIy2wYGucMq_1Jitg96yWy8Bxu4ytn5B';
var PADRAO_NOME = /^relatorio-(abertura|fechamento)-(\d{4})-(\d{2})-(\d{2})\.json$/;
var TIPOS = ['abertura', 'fechamento'];

// 'abertura', 'fechamento' ou null (nome fora do padrão ou com data inexistente).
function tipoDoNome(nome) {
  var m = typeof nome === 'string' ? PADRAO_NOME.exec(nome) : null;
  if (!m) return null;
  var a = Number(m[2]), mes = Number(m[3]), d = Number(m[4]);
  var data = new Date(Date.UTC(a, mes - 1, d));
  var real = data.getUTCFullYear() === a && data.getUTCMonth() === mes - 1 && data.getUTCDate() === d;
  return real ? m[1] : null;
}

// true só para um nome com data real do calendário.
function nomeValido(nome) {
  return tipoDoNome(nome) !== null;
}

// 'AAAA-MM-DD#0' (abertura) ou 'AAAA-MM-DD#1' (fechamento); '' para nome inválido.
function chaveDoNome(nome) {
  var tipo = tipoDoNome(nome);
  if (tipo === null) return '';
  var m = PADRAO_NOME.exec(nome);
  return m[2] + '-' + m[3] + '-' + m[4] + '#' + (tipo === 'fechamento' ? '1' : '0');
}

// Maior nome válido do tipo (a data está no nome, então a ordem do texto é a da data), ou ''.
function maiorNome(nomes, tipo) {
  var maior = '';
  for (var i = 0; i < nomes.length; i++) {
    if (tipoDoNome(nomes[i]) === tipo && nomes[i] > maior) maior = nomes[i];
  }
  return maior;
}

// Nomes novos de cada tipo (maiores que o último do próprio tipo), sem repetição,
// em ordem de chave (data e depois tipo). `ultimos` = {abertura, fechamento}; tipo
// sem último (primeira execução) não contribui, para não disparar avisos antigos.
function novosRelatorios(nomes, ultimos) {
  var vistos = {};
  var novos = [];
  for (var i = 0; i < nomes.length; i++) {
    var nome = nomes[i];
    var tipo = tipoDoNome(nome);
    if (tipo === null || vistos[nome]) continue;
    var ultimo = ultimos ? ultimos[tipo] : null;
    if (ultimo && nome > ultimo) {
      vistos[nome] = true;
      novos.push(nome);
    }
  }
  novos.sort(function (a, b) {
    var ca = chaveDoNome(a), cb = chaveDoNome(b);
    return ca < cb ? -1 : ca > cb ? 1 : 0;
  });
  return novos;
}

function propriedadeDoTipo(tipo) {
  return tipo === 'fechamento' ? 'ULTIMO_FECHAMENTO' : 'ULTIMO_ABERTURA';
}

function sentinela(tipo) {
  return 'relatorio-' + tipo + '-0000-00-00.json';
}

// ---- Serviços do Google (não testados em Node) ----

function nomesRecentes() {
  var desde = new Date(Date.now() - 3 * 24 * 3600 * 1000).toISOString();
  var consulta = "'" + PASTA_RELATORIOS + "' in parents and trashed = false" +
    " and (title contains 'relatorio-abertura-' or title contains 'relatorio-fechamento-')" +
    " and modifiedDate > '" + desde + "'";
  var arquivos = DriveApp.searchFiles(consulta);
  var nomes = [];
  while (arquivos.hasNext()) nomes.push(arquivos.next().getName());
  return nomes;
}

// Lê os últimos por tipo. Migração: sem ULTIMO_ABERTURA e com o ULTIMO_NOME antigo
// (só havia abertura), o ULTIMO_NOME vira o ULTIMO_ABERTURA.
function lerUltimos(props) {
  var antigo = props.getProperty('ULTIMO_NOME');
  if (!props.getProperty('ULTIMO_ABERTURA') && antigo) {
    props.setProperty('ULTIMO_ABERTURA', antigo);
  }
  var ultimos = {};
  for (var i = 0; i < TIPOS.length; i++) {
    ultimos[TIPOS[i]] = props.getProperty(propriedadeDoTipo(TIPOS[i])) || null;
  }
  return ultimos;
}

// Rodar à mão uma vez: grava nas duas propriedades o maior nome atual de cada tipo,
// sem enviar nada.
function inicializarPorTipo() {
  var trava = LockService.getScriptLock();
  if (!trava.tryLock(5000)) return;
  try {
    var props = PropertiesService.getScriptProperties();
    var nomes = nomesRecentes();
    for (var i = 0; i < TIPOS.length; i++) {
      var tipo = TIPOS[i];
      props.setProperty(propriedadeDoTipo(tipo), maiorNome(nomes, tipo) || sentinela(tipo));
    }
  } finally {
    trava.releaseLock();
  }
}

function verificarRelatorios() {
  var trava = LockService.getScriptLock();
  if (!trava.tryLock(5000)) return; // execução anterior ainda rodando
  try {
    var props = PropertiesService.getScriptProperties();
    var url = props.getProperty('URL_PUSH');
    var segredo = props.getProperty('SEGREDO_PUSH');
    if (!url || !segredo) {
      console.error('Faltam URL_PUSH e SEGREDO_PUSH nas propriedades do script.');
      return;
    }
    var nomes = nomesRecentes();
    var ultimos = lerUltimos(props);
    for (var t = 0; t < TIPOS.length; t++) {
      if (!ultimos[TIPOS[t]]) {
        // Primeira execução deste tipo: só marca o ponto de partida, sem enviar.
        props.setProperty(propriedadeDoTipo(TIPOS[t]), maiorNome(nomes, TIPOS[t]) || sentinela(TIPOS[t]));
      }
    }
    var novos = novosRelatorios(nomes, ultimos);
    for (var i = 0; i < novos.length; i++) {
      var propriedade = propriedadeDoTipo(tipoDoNome(novos[i]));
      var resposta = UrlFetchApp.fetch(url, {
        method: 'post',
        contentType: 'application/json',
        headers: { Authorization: 'Bearer ' + segredo },
        payload: JSON.stringify({ nome: novos[i] }),
        muteHttpExceptions: true
      });
      var codigo = resposta.getResponseCode();
      if (codigo === 204) {
        props.setProperty(propriedade, novos[i]);
      } else if (codigo === 400) {
        // Repetir não adianta: avança e registra.
        console.error('Servidor recusou o nome ' + novos[i] + ' (400).');
        props.setProperty(propriedade, novos[i]);
      } else {
        console.error('Envio falhou com ' + codigo + '; tenta no próximo minuto.');
        return;
      }
    }
  } finally {
    trava.releaseLock();
  }
}
