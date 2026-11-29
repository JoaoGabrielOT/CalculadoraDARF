// Rodada da tarefa de notícias com o app fechado (Android, `workmanager`).
// Sem `package:flutter` e sem os serviços do app: monta só o necessário sobre
// o disco, com a mesma regra de relevância do app (`aplicarBusca` e
// `textosNotificacao`, via `ServicoNoticias.atualizar`).

import 'package:http/http.dart' as http;

import '../../../integracoes/integracoes.dart';
import '../../../nucleo/nucleo.dart';
import '../../../nucleo/trava_arquivo.dart';

/// Busca as notícias do radar e devolve os textos (título, texto, link) a
/// notificar. Nada a fazer (opção desligada, radar vazio, config ilegível ou
/// busca há menos de 10 min) devolve vazio. Só lê a config e nunca grava
/// `noticias_detalhes.json` (as prévias ficam para o app aberto).
Future<List<(String, String, String)>> verificarNoticiasEmSegundoPlano({
  required Armazenamento disco,
  required http.Client cliente,
  Trava trava = const TravaNula(),
  Executar executar = executarEmIsolate,
}) async {
  final Config cfg;
  try {
    cfg = Repositorio(disco).lerConfigParaGravar();
  } on ErroValidacao {
    return const [];
  }
  // padrão ligado, como em `servicos_locais.dart` e no Python
  if (cfg.extras['noticias_notificar'] == false) return const [];
  final radar = [for (final r in cfg.radar) (r.ticker, r.nome)];
  if (radar.isEmpty || !precisaAtualizar(lerEstado(disco))) return const [];
  final servico = ServicoNoticias(
    cliente: cliente,
    armazenamento: disco,
    executar: executar,
    trava: trava,
  );
  final (_, novas) = await servico.atualizar(radar);
  return textosNotificacao(novas);
}
