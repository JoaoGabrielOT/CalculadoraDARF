// Notificações do sistema. O plugin fica atrás de [AdaptadorNotificacoes]
// para os testes trocarem por um falso.

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../nucleo/noticias/estado.dart' show idNotificacao;

/// Canal das notícias do radar (android/main.py:43, 120).
const canalNoticias = 'noticias_radar';
const nomeCanalNoticias = 'Notícias do radar';

/// Identificação do app nas notificações do Windows (calculadora_darf.py:41).
const aumid = 'JoaoGabrielOT.CalculadoraDARF';

/// GUID fixo do app para o Windows (gerado uma vez; não mudar).
const guidNotificacoes = '493A1730-6D62-4281-B97C-2C3FDEB64E9D';

/// As mesmas no app e no engine da tarefa de segundo plano.
const _configuracoes = InitializationSettings(
  android: AndroidInitializationSettings('ic_notificacao'),
  windows: WindowsInitializationSettings(
    appName: 'Calculadora DARF',
    appUserModelId: aumid,
    guid: guidNotificacoes,
  ),
);

NotificationDetails _detalhes(String corpo) => NotificationDetails(
  android: AndroidNotificationDetails(
    canalNoticias,
    nomeCanalNoticias,
    styleInformation: BigTextStyleInformation(corpo),
  ),
  windows: const WindowsNotificationDetails(),
);

/// Engine da tarefa de segundo plano (Android): mostra os [textos] (título,
/// texto, link) com [idNotificacao], o mesmo id do app aberto. Sem `aoTocar`:
/// o toque cai no app (`payloadDaPartida` ou o `iniciar` do engine principal).
Future<void> notificarEmSegundoPlano(
  List<(String, String, String)> textos,
) async {
  if (textos.isEmpty) return;
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(settings: _configuracoes);
  for (final (titulo, corpo, link) in textos) {
    await plugin.show(
      id: idNotificacao(titulo, link),
      title: titulo,
      body: corpo,
      notificationDetails: _detalhes(corpo),
      payload: link,
    );
  }
}

abstract interface class AdaptadorNotificacoes {
  /// Prepara o plugin; tocar numa notificação chama [aoTocar] com o payload
  /// (o link da notícia, ou vazio no resumo).
  Future<void> iniciar(void Function(String payload) aoTocar);

  /// Link da notificação que abriu o app já fechado (partida a frio), ou
  /// null/vazio quando a partida foi normal (android/main.py:119-127).
  /// Chamado depois de [iniciar].
  Future<String?> payloadDaPartida();

  /// Android 13+: pede a permissão; devolve se ela está concedida.
  Future<bool> pedirPermissao();

  Future<void> mostrar(int id, String titulo, String corpo, String payload);
}

class AdaptadorNotificacoesReal implements AdaptadorNotificacoes {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  @override
  Future<void> iniciar(void Function(String payload) aoTocar) async {
    await _plugin.initialize(
      settings: _configuracoes,
      onDidReceiveNotificationResponse: (resposta) =>
          aoTocar(resposta.payload ?? ''),
    );
  }

  @override
  Future<String?> payloadDaPartida() async {
    final detalhes = await _plugin.getNotificationAppLaunchDetails();
    if (detalhes == null || !detalhes.didNotificationLaunchApp) return null;
    return detalhes.notificationResponse?.payload;
  }

  @override
  Future<bool> pedirPermissao() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> mostrar(int id, String titulo, String corpo, String payload) {
    return _plugin.show(
      id: id,
      title: titulo,
      body: corpo,
      notificationDetails: _detalhes(corpo),
      payload: payload,
    );
  }
}
