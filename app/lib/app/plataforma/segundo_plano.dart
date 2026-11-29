// Tarefa de notícias com o app fechado (Android, `workmanager`): agenda a cada
// 15 min, só com rede, e roda num engine Flutter separado criado pelo
// WorkManager. Na Web entra `segundo_plano_web.dart` (sem o plugin).

import 'dart:developer' as developer;
import 'dart:ui' show DartPluginRegistrant;

import 'package:http/http.dart' as http;
import 'package:workmanager/workmanager.dart';

import '../../nucleo/armazenamento_arquivos.dart';
import '../servicos/locais/noticias_segundo_plano.dart';
import 'notificacoes.dart';
import 'pastas.dart';

/// Nome único e nome da tarefa no WorkManager (não mudar: a versão seguinte
/// precisa cancelar por ele).
const tarefaNoticias = 'noticias_radar';

typedef Textos = List<(String, String, String)>;

/// Callback do WorkManager, chamado no engine de fundo.
@pragma('vm:entry-point')
void despacharSegundoPlano() {
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask(executarTarefa);
}

/// Uma rodada. Devolve sempre `true` (sucesso), mesmo com erro: a próxima
/// rodada de 15 min tenta de novo, sem acumular *backoff*. Falhas só vão para
/// o log.
Future<bool> executarTarefa(
  String tarefa,
  Map<String, dynamic>? dados, {
  http.Client? cliente,
  Future<void> Function(Textos textos) notificar = notificarEmSegundoPlano,
  Future<Textos> Function(String pastaDados)? verificar,
}) async {
  final pasta = dados?['pastaDados'];
  if (tarefa != tarefaNoticias || pasta is! String || pasta.isEmpty) {
    return true;
  }
  final c = cliente ?? http.Client();
  try {
    final textos = await (verificar ?? (p) => _verificar(p, c))(pasta);
    if (textos.isNotEmpty) await notificar(textos);
  } catch (e, pilha) {
    developer.log(
      'falha na tarefa de notícias',
      name: 'segundo_plano',
      error: e,
      stackTrace: pilha,
    );
  } finally {
    if (cliente == null) c.close();
  }
  return true;
}

Future<Textos> _verificar(String pasta, http.Client cliente) =>
    verificarNoticiasEmSegundoPlano(
      disco: ArmazenamentoArquivos(pasta),
      cliente: cliente,
      trava: TravaArquivo(pasta),
    );

bool _iniciado = false;

/// Liga ([ligado]) ou cancela a tarefa. Sem [pastaDados], usa a pasta do app.
Future<void> agendarNoticias(bool ligado, {String? pastaDados}) async {
  final wm = Workmanager();
  if (!_iniciado) {
    await wm.initialize(despacharSegundoPlano);
    _iniciado = true;
  }
  if (!ligado) {
    await wm.cancelByUniqueName(tarefaNoticias);
    return;
  }
  await wm.registerPeriodicTask(
    tarefaNoticias,
    tarefaNoticias,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    inputData: {'pastaDados': pastaDados ?? (await pastasDoApp()).dados},
  );
}
