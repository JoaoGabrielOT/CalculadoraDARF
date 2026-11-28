// Gatilho de push dos relatórios de abertura (Calculadora DARF).
// Roda na conta dona da pasta do Drive, com gatilho de tempo de 1 minuto.
// Funções puras no topo (testadas em Node); as que usam serviços do Google embaixo.

var PASTA_RELATORIOS = '1pIy2wYGucMq_1Jitg96yWy8Bxu4ytn5B';
var PADRAO_NOME = /^relatorio-abertura-(\d{4})-(\d{2})-(\d{2})\.json$/;

// true só para um nome com data real do calendário.
function nomeValido(nome) {
  var m = typeof nome === 'string' ? PADRAO_NOME.exec(nome) : null;
  if (!m) return false;
  var a = Number(m[1]), mes = Number(m[2]), d = Number(m[3]);
  var data = new Date(Date.UTC(a, mes - 1, d));
  return data.getUTCFullYear() === a && data.getUTCMonth() === mes - 1 && data.getUTCDate() === d;
}

// Maior nome válido (a data está no nome, então a ordem do texto é a da data), ou ''.
function maiorNome(nomes) {
  var maior = '';
  for (var i = 0; i < nomes.length; i++) {
    if (nomeValido(nomes[i]) && nomes[i] > maior) maior = nomes[i];
  }
  return maior;
}

// Nomes válidos maiores que `ultimo`, sem repetição, em ordem crescente.
// Sem `ultimo` (primeira execução) devolve [] para não disparar avisos antigos.
function novosRelatorios(nomes, ultimo) {
  if (!ultimo) return [];
  var vistos = {};
  var novos = [];
  for (var i = 0; i < nomes.length; i++) {
    var nome = nomes[i];
    if (nomeValido(nome) && nome > ultimo && !vistos[nome]) {
      vistos[nome] = true;
      novos.push(nome);
    }
  }
  novos.sort();
  return novos;
}

// ---- Serviços do Google (não testados em Node) ----

function nomesRecentes() {
  var desde = new Date(Date.now() - 3 * 24 * 3600 * 1000).toISOString();
  var consulta = "'" + PASTA_RELATORIOS + "' in parents and trashed = false" +
    " and title contains 'relatorio-abertura-' and modifiedDate > '" + desde + "'";
  var arquivos = DriveApp.searchFiles(consulta);
  var nomes = [];
  while (arquivos.hasNext()) nomes.push(arquivos.next().getName());
  return nomes;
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
    var ultimo = props.getProperty('ULTIMO_NOME');
    if (!ultimo) {
      // Primeira execução: só marca o ponto de partida.
      props.setProperty('ULTIMO_NOME', maiorNome(nomes) || 'relatorio-abertura-0000-00-00.json');
      return;
    }
    var novos = novosRelatorios(nomes, ultimo);
    for (var i = 0; i < novos.length; i++) {
      var resposta = UrlFetchApp.fetch(url, {
        method: 'post',
        contentType: 'application/json',
        headers: { Authorization: 'Bearer ' + segredo },
        payload: JSON.stringify({ nome: novos[i] }),
        muteHttpExceptions: true
      });
      var codigo = resposta.getResponseCode();
      if (codigo === 204) {
        props.setProperty('ULTIMO_NOME', novos[i]);
      } else if (codigo === 400) {
        // Repetir não adianta: avança e registra.
        console.error('Servidor recusou o nome ' + novos[i] + ' (400).');
        props.setProperty('ULTIMO_NOME', novos[i]);
      } else {
        console.error('Envio falhou com ' + codigo + '; tenta no próximo minuto.');
        return;
      }
    }
  } finally {
    trava.releaseLock();
  }
}
