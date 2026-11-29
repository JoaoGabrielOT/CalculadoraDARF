// Camada Plataforma: a única que usa plugins (url_launcher, notificações,
// instalador, área de transferência). Roda na thread da interface, nunca no
// isolate de serviços.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:url_launcher/url_launcher.dart';

import 'instalador.dart';
import 'notificacoes.dart';
import 'pastas.dart';
import 'segundo_plano.dart'
    if (dart.library.js_interop) 'segundo_plano_web.dart';

abstract interface class Plataforma {
  bool get windows;

  /// Rodando no navegador (sem atualizador, backup nem isolates).
  bool get web;

  /// Nem Windows nem Web: tarefa de fundo, push e permissão de notificação.
  bool get android;

  /// Áreas que o navegador do celular reserva (entalhe, barra de gestos),
  /// somadas ao `MediaQuery` do app; `null` fora da Web.
  ValueListenable<EdgeInsets>? get areasSeguras;

  /// Dispara quando o navegador devolve a página do cache de ida e volta
  /// (`pageshow` com `persisted`); `null` fora da Web.
  SinalPlataforma? get paginaRestaurada;

  /// Abre no navegador externo; false quando não abriu.
  Future<bool> abrirUrl(Uri url);

  /// [aoTocar] recebe o link da notificação tocada (vazio no resumo).
  Future<void> iniciarNotificacoes(void Function(String link) aoTocar);

  /// Android 13+; no Windows devolve true.
  Future<bool> pedirPermissaoNotificacoes();

  Future<void> notificar(int id, String titulo, String corpo, String link);

  /// Android: liga ou cancela a tarefa de notícias com o app fechado
  /// (`workmanager`, 15 min, só com rede). Windows e Web: nada.
  Future<void> agendarNoticiasSegundoPlano(bool ligado, {String? pastaDados});

  Future<void> instalarAtualizacao(String caminho);

  /// Põe [texto] na área de transferência.
  Future<void> copiarTexto(String texto);

  // --- push dos relatórios (só Android; no Windows e na Web não faz nada)

  /// Entra no tópico do relatório novo (true) ou sai dele e apaga o token
  /// (false). Lança quando o Firebase não está disponível (APK sem
  /// `google-services.json`, aparelho sem Play Services).
  Future<void> inscreverRelatorios(bool inscrito);

  /// Relatório da notificação que abriu o app a frio (uma vez), ou null.
  Future<String?> relatorioDaPartida();

  /// [aoRelatorioNovo]: push recebido com o app visível; [aoTocarRelatorio]:
  /// toque na notificação com o app vivo.
  void ouvirPush({
    required void Function(String nome) aoRelatorioNovo,
    required void Function(String nome) aoTocarRelatorio,
  });
}

/// Aviso sem valor vindo da plataforma; [disparar] avisa os ouvintes.
class SinalPlataforma extends ChangeNotifier {
  void disparar() => notifyListeners();
}

class PlataformaReal implements Plataforma {
  PlataformaReal({
    bool? windows,
    AdaptadorNotificacoes? adaptador,
    this.iniciarProcesso = iniciarDestacado,
    this.sair = exit,
    this.pastaDados = _pastaDadosDoApp,
  }) : windows = windows ?? Platform.isWindows,
       _adaptador = adaptador ?? AdaptadorNotificacoesReal();

  @override
  final bool windows;

  @override
  bool get web => false;

  @override
  bool get android => !windows;

  @override
  ValueListenable<EdgeInsets>? get areasSeguras => null;

  @override
  SinalPlataforma? get paginaRestaurada => null;

  final AdaptadorNotificacoes _adaptador;

  /// Trocáveis nos testes do instalador.
  final IniciarProcesso iniciarProcesso;
  final void Function(int codigo) sair;

  /// Pasta de dados mandada ao Kotlin, que lê nela o índice dos relatórios
  /// (trocável nos testes).
  final Future<String> Function() pastaDados;

  @override
  Future<bool> abrirUrl(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> iniciarNotificacoes(void Function(String link) aoTocar) async {
    await _adaptador.iniciar(aoTocar);
    final partida = await _adaptador.payloadDaPartida();
    if (partida != null && partida.isNotEmpty) aoTocar(partida);
  }

  @override
  Future<bool> pedirPermissaoNotificacoes() async {
    if (windows) return true;
    return _adaptador.pedirPermissao();
  }

  @override
  Future<void> notificar(int id, String titulo, String corpo, String link) =>
      _adaptador.mostrar(id, titulo, corpo, link);

  @override
  Future<void> agendarNoticiasSegundoPlano(
    bool ligado, {
    String? pastaDados,
  }) async {
    if (windows) return;
    // a mesma fonte da pasta que vai ao push
    await agendarNoticias(
      ligado,
      pastaDados: pastaDados ?? await this.pastaDados(),
    );
  }

  @override
  Future<void> instalarAtualizacao(String caminho) => executarInstalador(
    caminho,
    windows: windows,
    iniciarProcesso: iniciarProcesso,
    sair: sair,
  );

  @override
  Future<void> copiarTexto(String texto) =>
      Clipboard.setData(ClipboardData(text: texto));

  @override
  Future<void> inscreverRelatorios(bool inscrito) async {
    if (windows) return;
    await canalPlataforma.invokeMethod<void>('inscreverRelatorios', {
      'inscrito': inscrito,
      'pastaDados': await pastaDados(),
    });
  }

  @override
  Future<String?> relatorioDaPartida() async {
    if (windows) return null;
    return canalPlataforma.invokeMethod<String>('relatorioDaPartida');
  }

  @override
  void ouvirPush({
    required void Function(String nome) aoRelatorioNovo,
    required void Function(String nome) aoTocarRelatorio,
  }) {
    if (windows) return;
    canalPlataforma.setMethodCallHandler((chamada) async {
      final nome = chamada.arguments;
      if (nome is! String) return;
      switch (chamada.method) {
        case 'relatorioNovo':
          aoRelatorioNovo(nome);
        case 'tocouRelatorio':
          aoTocarRelatorio(nome);
      }
    });
  }
}

Future<String> _pastaDadosDoApp() async => (await pastasDoApp()).dados;
