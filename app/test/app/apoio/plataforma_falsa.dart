// Plataforma falsa para os testes de tela: grava URLs abertas, notificações,
// instalações e textos copiados; a resposta de `abrirUrl` é programável.

import 'package:calculadoradarf/app/plataforma/plataforma.dart';
import 'package:flutter/widgets.dart';

class NotificacaoGravada {
  const NotificacaoGravada(this.id, this.titulo, this.corpo, this.link);

  final int id;
  final String titulo;
  final String corpo;
  final String link;
}

class PlataformaFalsa implements Plataforma {
  PlataformaFalsa({this.windows = true, this.web = false});

  @override
  final bool windows;

  @override
  final bool web;

  @override
  bool get android => !windows && !web;

  @override
  ValueNotifier<EdgeInsets>? areasSeguras;

  @override
  late final SinalPlataforma? paginaRestaurada = web ? SinalPlataforma() : null;

  /// Simula o navegador devolvendo a página do cache de ida e volta.
  void restaurarPagina() => paginaRestaurada?.disparar();

  final List<Uri> urlsAbertas = [];
  final List<NotificacaoGravada> notificacoes = [];
  final List<String> instalacoes = [];

  /// Textos enviados à área de transferência.
  final List<String> copias = [];

  /// Resposta de `abrirUrl` (false = o navegador não abriu).
  bool respostaAbrirUrl = true;

  /// Resposta de `pedirPermissaoNotificacoes`.
  bool permissaoNotificacoes = true;

  /// Quando preenchido, os métodos de notificação e o instalador lançam isto
  /// (falha de plugin).
  Object? falhaPlugin;

  /// Quantas vezes `iniciarNotificacoes` foi chamado.
  int notificacoesIniciadas = 0;

  /// Quantas vezes `pedirPermissaoNotificacoes` foi chamado.
  int pedidosPermissao = 0;

  void Function(String link)? aoTocar;

  /// Simula o toque do usuário numa notificação.
  void tocar(String link) => aoTocar?.call(link);

  @override
  Future<bool> abrirUrl(Uri url) async {
    urlsAbertas.add(url);
    return respostaAbrirUrl;
  }

  @override
  Future<void> iniciarNotificacoes(void Function(String link) aoTocar) async {
    notificacoesIniciadas++;
    this.aoTocar = aoTocar;
    if (falhaPlugin != null) throw falhaPlugin!;
  }

  /// Quando preenchido, cada `pedirPermissaoNotificacoes` espera isto (o
  /// usuário diante do diálogo do sistema).
  Future<void> Function()? esperaPermissao;
  bool _pedindoPermissao = false;

  /// Como o plugin, um pedido com outro em curso falha.
  @override
  Future<bool> pedirPermissaoNotificacoes() async {
    pedidosPermissao++;
    if (falhaPlugin != null) throw falhaPlugin!;
    if (_pedindoPermissao) throw Exception('PERMISSION_REQUEST_IN_PROGRESS');
    _pedindoPermissao = true;
    try {
      await esperaPermissao?.call();
    } finally {
      _pedindoPermissao = false;
    }
    return permissaoNotificacoes;
  }

  @override
  Future<void> notificar(
    int id,
    String titulo,
    String corpo,
    String link,
  ) async {
    if (falhaPlugin != null) throw falhaPlugin!;
    notificacoes.add(NotificacaoGravada(id, titulo, corpo, link));
  }

  /// `ligado` de cada `agendarNoticiasSegundoPlano`, em ordem.
  final List<bool> agendamentosNoticias = [];

  /// Quando preenchido, `agendarNoticiasSegundoPlano` lança isto.
  Object? falhaAgendamento;

  /// Quando preenchido, cada `agendarNoticiasSegundoPlano` espera isto antes
  /// de gravar o pedido (imita o plugin lento).
  Future<void> Function()? esperaAgendamento;

  /// Maior número de `agendarNoticiasSegundoPlano` em curso ao mesmo tempo.
  int agendamentosSimultaneos = 0;
  int _agendando = 0;

  @override
  Future<void> agendarNoticiasSegundoPlano(
    bool ligado, {
    String? pastaDados,
  }) async {
    _agendando++;
    if (_agendando > agendamentosSimultaneos) {
      agendamentosSimultaneos = _agendando;
    }
    try {
      await esperaAgendamento?.call();
      agendamentosNoticias.add(ligado);
      if (falhaAgendamento != null) throw falhaAgendamento!;
    } finally {
      _agendando--;
    }
  }

  @override
  Future<void> instalarAtualizacao(String caminho) async {
    if (falhaPlugin != null) throw falhaPlugin!;
    instalacoes.add(caminho);
  }

  @override
  Future<void> copiarTexto(String texto) async => copias.add(texto);

  // --- push dos relatórios

  /// Pedidos de `inscreverRelatorios`, na ordem (true = entrar no tópico).
  final List<bool> inscricoes = [];

  /// Quando preenchido, `inscreverRelatorios` e `relatorioDaPartida` lançam
  /// isto (sem `google-services.json`, sem Play Services).
  Object? falhaPush;

  /// Relatório da notificação que abriu o app a frio; entregue uma vez.
  String? relatorioPartida;

  void Function(String nome)? _aoRelatorioNovo;
  void Function(String nome)? _aoTocarRelatorio;

  /// Simula um push de relatório com o app visível.
  void pushRelatorioNovo(String nome) => _aoRelatorioNovo?.call(nome);

  /// Simula o toque na notificação de relatório com o app vivo.
  void tocarRelatorio(String nome) => _aoTocarRelatorio?.call(nome);

  @override
  Future<void> inscreverRelatorios(bool inscrito) async {
    inscricoes.add(inscrito);
    if (falhaPush != null) throw falhaPush!;
  }

  @override
  Future<String?> relatorioDaPartida() async {
    if (falhaPush != null) throw falhaPush!;
    final nome = relatorioPartida;
    relatorioPartida = null;
    return nome;
  }

  @override
  void ouvirPush({
    required void Function(String nome) aoRelatorioNovo,
    required void Function(String nome) aoTocarRelatorio,
  }) {
    _aoRelatorioNovo = aoRelatorioNovo;
    _aoTocarRelatorio = aoTocarRelatorio;
  }
}
