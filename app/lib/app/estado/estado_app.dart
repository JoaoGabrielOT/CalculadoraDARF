// Estado global do app: preferências, conta, visão de amigo, mês, aba e
// avisos. Fala só com `ServicosApp` e `Plataforma`; sem IO nem plugins.

import 'dart:async';
import 'dart:developer' as developer;
import 'dart:ui' show AppLifecycleState;

import 'package:flutter/foundation.dart';

import '../../integracoes/integracoes.dart';
import '../../nucleo/nucleo.dart';
import '../plataforma/plataforma.dart';
import '../regras/textos.dart';
import '../servicos/api.dart';
import '../servicos/eventos.dart';
import '../tema/tema_visual.dart';

enum Aba { apuracao, caixa, radar, noticias, relatorios, conta }

class EstadoApp extends ChangeNotifier {
  /// [verificarAtualizacaoAutomatica]: só o executável final procura versão
  /// nova sozinho (atualizador.py:26-28); a verificação manual da Conta vale
  /// sempre.
  EstadoApp(
    this._servicos,
    this._plataforma, {
    this.verificarAtualizacaoAutomatica = kReleaseMode,
    this.conferirRelatoriosAoIniciar = true,
  }) {
    // Assina logo: o proxy só guarda os 256 últimos eventos até a primeira
    // assinatura.
    _assinatura = _servicos.eventos.listen(
      _aoEvento,
      onError: (Object e) => avisar('Erro inesperado', textoErro(e)),
      onDone: _aoFecharEventos,
    );
  }

  final ServicosApp _servicos;
  final Plataforma _plataforma;
  final bool verificarAtualizacaoAutomatica;

  /// Lista a pasta de relatórios ao iniciar e ao trocar de conta, para o selo
  /// da aba aparecer sem abri-la.
  final bool conferirRelatoriosAoIniciar;
  late final StreamSubscription<EventoServico> _assinatura;

  Preferencias preferencias = const Preferencias();
  EstadoConta conta = const EstadoConta();

  /// A primeira leitura da conta já chegou (ou falhou): antes dela o portão
  /// de login da Web não decide nada.
  bool contaCarregada = false;

  /// Na Web, a pessoa pediu para sair: a queda da sessão que vem em seguida
  /// não vira o aviso de sessão expirada.
  bool saidaPedida = false;

  /// E-mail do amigo cujos dados estão na tela; null = meus dados.
  String? amigo;
  bool carregandoAmigo = false;
  String mes = ambiente.hoje().substring(0, 7);
  int naoLidas = 0;

  /// Relatórios novos ainda não abertos nem dispensados (mais recente
  /// primeiro): o selo da aba Relatórios e a faixa no topo dela.
  List<ResumoRelatorio> relatoriosNovos = const [];

  /// Preenchido quando o `config.json` está ilegível.
  String? erroConfig;
  String textoSaldo = 'Saldo: —';
  Aba aba = Aba.apuracao;

  /// Sobe a cada `EventoDadosMudaram`: as telas recarregam quando muda.
  int versaoDados = 0;

  /// Nova versão achada pela verificação automática; a casca a oferece uma
  /// vez e [tomarAtualizacao] a entrega.
  InfoAtualizacao? atualizacao;

  /// Metas ativas, para o "· N ativas" do cabeçalho.
  int metasAtivas = 0;

  /// Fila consumida pela casca.
  final List<EventoAviso> avisos = [];

  /// Verdadeiro até o estado inicial chegar: a casca mostra o carregamento
  /// em vez de piscar com as preferências padrão.
  bool carregando = true;

  /// Motivo da falha de `servicos.iniciar()`; a casca oferece "Tentar de novo".
  String? falhaInicial;

  /// O isolate de serviços morreu sem o app pedir (faixa fixa na casca).
  bool servicosEncerrados = false;

  bool _iniciado = false;
  bool _iniciando = false;
  bool _inicialAplicado = false;
  bool _conferindo = false;
  bool _reconferir = false;

  /// E-mail do amigo cuja carga está em voo.
  String? _pedido;
  bool _descartado = false;
  Timer? _timerAtualizacao;
  bool _avisouNotificacao = false;
  int _geracaoVisao = 0;

  @override
  void notifyListeners() {
    if (!_descartado) super.notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    _timerAtualizacao?.cancel();
    unawaited(_assinatura.cancel());
    super.dispose();
  }

  /// Chamado uma única vez na vida do app: uma segunda chamada reenviaria o
  /// link da partida a frio (`iniciarNotificacoes`).
  ///
  /// Se `servicos.iniciar()` falha, vira [falhaInicial] e uma nova chamada
  /// tenta de novo; o resto só roda depois que ele dá certo.
  Future<void> iniciar() async {
    if (_iniciado || _iniciando) return;
    _iniciando = true;
    if (!_inicialAplicado) {
      if (falhaInicial != null) {
        falhaInicial = null;
        carregando = true;
        notifyListeners();
      }
      try {
        aplicarInicial(await _servicos.iniciar());
      } catch (e) {
        falhaInicial = textoFalha(e);
        carregando = false;
        _iniciando = false;
        notifyListeners();
        return;
      }
    }
    _iniciado = true;
    _iniciando = false;
    await Future.wait([
      _atualizarConta(),
      atualizarSaldo(),
      _atualizarNaoLidas(),
      _atualizarMetas(),
      _iniciarNotificacoes(),
      _agendarNoticias(),
      _iniciarPush(),
    ]);
    // sem login não há pasta; e a partida não espera o Drive
    if (conferirRelatoriosAoIniciar && _comSessao(conta)) {
      unawaited(_conferirRelatoriosNovos());
    }
    // 3 s depois de abrir, para não competir com a carga inicial (py:1273);
    // descartado no meio do iniciar(), não sobra timer
    if (verificarAtualizacaoAutomatica && !_descartado) {
      _timerAtualizacao = Timer(
        const Duration(seconds: 3),
        () => unawaited(_verificarAtualizacao()),
      );
    }
  }

  /// Aplica o resultado de `servicos.iniciar()`. `iniciarApp` chama antes do
  /// `runApp`, para o primeiro quadro já sair com o tema gravado; nesse caso
  /// [iniciar] não chama os serviços de novo.
  void aplicarInicial(EstadoInicial inicial) {
    preferencias = inicial.preferencias;
    mes = inicial.mesInicial;
    erroConfig = inicial.erroConfig;
    falhaInicial = null;
    carregando = false;
    _inicialAplicado = true;
    notifyListeners();
  }

  /// O fim do stream sem o app ter descartado o estado é a morte do isolate
  /// (o app não tem encerramento normal que feche o stream antes).
  void _aoFecharEventos() {
    if (_descartado) return;
    servicosEncerrados = true;
    notifyListeners();
  }

  void irPara(Aba nova) {
    if (nova == aba) return;
    aba = nova;
    // o pedido "Ver no Radar" que o Radar não abriu não volta depois
    if (nova != Aba.radar) radarPedido = null;
    notifyListeners();
  }

  /// Ticker pelo qual a aba Notícias está filtrada (vem do gráfico do ativo).
  String? filtroNoticias;

  /// Abre Notícias filtrada pelo [ticker] (py:3098; android:403).
  void verNoticias(String ticker) {
    filtroNoticias = ticker;
    aba = Aba.noticias;
    notifyListeners();
  }

  /// A tela de Notícias já aplicou o filtro, ou o usuário o tirou.
  void limparFiltroNoticias() {
    if (filtroNoticias == null) return;
    filtroNoticias = null;
    notifyListeners();
  }

  /// Ativo pedido pelo relatório aberto ("Ver no Radar") que o Radar ainda
  /// não abriu; [nome] é o do relatório, para quando o radar não o tem.
  ({String ticker, String? nome})? radarPedido;

  /// Abre a aba Radar, e nela a página de [ticker] como o toque na lista. O
  /// relatório é meu: com um amigo aberto, volta antes aos meus dados (se não
  /// voltar, o aviso de erro já saiu e o pedido não vale).
  Future<void> abrirNoRadar(String ticker, {String? nome}) async {
    irPara(Aba.radar);
    if (amigo != null || carregandoAmigo) {
      await trocarVisao(null);
      if (amigo != null || aba != Aba.radar) return;
    }
    radarPedido = (ticker: ticker, nome: nome);
    notifyListeners();
  }

  /// O ativo pedido ao Radar, uma só vez.
  ({String ticker, String? nome})? tomarRadarPedido() {
    final pedido = radarPedido;
    radarPedido = null;
    return pedido;
  }

  // --- notícias (a busca é do estado: acontece também com a aba fechada)

  /// Sobe a cada mudança que a tela de Notícias deve reler: evento dos
  /// serviços, fim de uma busca ou alteração do radar.
  int versaoNoticias = 0;

  /// Texto do último erro de busca; null quando a última busca deu certo.
  String? erroNoticias;

  int _buscasNoticias = 0;

  bool get buscandoNoticias => _buscasNoticias > 0;

  /// Busca as notícias do radar (calculadora_darf.py:2299-2311). A falha vira
  /// [erroNoticias] e devolve null.
  Future<VisaoNoticias?> atualizarNoticias({bool forcar = false}) async {
    _buscasNoticias++;
    notifyListeners();
    try {
      final visao = await _servicos.atualizarNoticias(forcar: forcar);
      erroNoticias = null;
      return visao;
    } catch (e) {
      final texto = textoErro(e);
      final corte = texto.runes.length > 120
          ? String.fromCharCodes(texto.runes.take(120))
          : texto;
      erroNoticias = 'Não foi possível buscar notícias: $corte';
      return null;
    } finally {
      _buscasNoticias--;
      versaoNoticias++;
      notifyListeners();
    }
  }

  /// O radar mudou: [buscar] (adicionou ou importou) busca as notícias dos
  /// ativos novos (py:2488, 2502, 2519); sem ele (removeu) só a tela relê o
  /// que já existe (py:2528).
  void radarMudou({required bool buscar}) {
    versaoNoticias++;
    notifyListeners();
    if (buscar) unawaited(atualizarNoticias());
  }

  /// Zera o selo: a aba Notícias foi vista (py:1789; android:681).
  Future<void> marcarNoticiasLidas() async {
    try {
      await _servicos.marcarNoticiasLidas();
      naoLidas = 0;
      notifyListeners();
    } catch (_) {
      // o selo corrige no próximo evento de notícias
    }
  }

  int _geracaoRelatorios = 0;

  /// Lista a pasta de relatórios com a aba fechada, para o selo aparecer.
  Future<void> _conferirRelatoriosNovos() async {
    final geracao = ++_geracaoRelatorios;
    try {
      final visao = await _servicos.atualizarRelatorios();
      if (geracao == _geracaoRelatorios) aplicarVisaoRelatorios(visao);
    } catch (_) {
      // o controle da aba lista de novo ao abrir
    }
  }

  /// Nomes que o usuário já abriu ou dispensou: uma listagem que estava em
  /// voo não os traz de volta.
  final _avisados = <String>{};

  /// A visão de relatórios chegou (daqui ou da aba): decide a inscrição no
  /// push e atualiza os novos.
  void aplicarVisaoRelatorios(VisaoRelatorios visao) {
    switch (visao.situacao) {
      case SituacaoRelatorios.semConexao:
        break;
      // a consulta é `in parents`: sem acesso à pasta a lista vem vazia
      case SituacaoRelatorios.ok:
        _inscreverPush(visao.itens.isNotEmpty);
      case SituacaoRelatorios.semConta || SituacaoRelatorios.novoLogin:
        _inscreverPush(false);
    }
    aplicarRelatoriosNovos(visao.novos);
  }

  /// Os novos de uma visão de relatórios.
  void aplicarRelatoriosNovos(List<ResumoRelatorio> recebidos) {
    final novos = [
      for (final r in recebidos)
        if (!_avisados.contains(r.nome)) r,
    ];
    if (novos.length == relatoriosNovos.length &&
        novos.indexed.every((p) => p.$2.nome == relatoriosNovos[p.$1].nome)) {
      return;
    }
    relatoriosNovos = novos;
    notifyListeners();
  }

  /// Abriu ou dispensou o aviso: os novos viram avisados.
  Future<void> dispensarRelatoriosNovos() async {
    final geracao = ++_geracaoRelatorios;
    final nomes = [for (final r in relatoriosNovos) r.nome];
    try {
      await _servicos.marcarRelatoriosAvisados();
    } catch (_) {
      return; // o aviso fica; o usuário tenta de novo
    }
    if (geracao != _geracaoRelatorios) return;
    _avisados.addAll(nomes);
    aplicarRelatoriosNovos(const []);
  }

  void avisar(String titulo, String texto) {
    avisos.add(EventoAviso(titulo, texto));
    notifyListeners();
  }

  /// Avisa o que uma verificação de metas executou, invalidou ou deixou para
  /// ajuste manual (py:2625-2637), num diálogo só.
  void avisarRelatorioMetas(RelatorioMetas relatorio) {
    final aviso = avisoRelatorioMetas(relatorio);
    if (aviso != null) avisar(aviso.$1, aviso.$2);
  }

  /// Próximo aviso da fila (a casca o mostra), ou null.
  EventoAviso? proximoAviso() => avisos.isEmpty ? null : avisos.removeAt(0);

  // --- preferências

  Preferencias _com({
    TemaVisual? tema,
    bool? notificarNoticias,
    String? ordemRadar,
  }) => Preferencias(
    tema: tema ?? preferencias.tema,
    notificarNoticias: notificarNoticias ?? preferencias.notificarNoticias,
    ordemRadar: ordemRadar ?? preferencias.ordemRadar,
  );

  /// Muda na hora; se a gravação falhar, mostra o erro e o tema da sessão
  /// continua.
  Future<void> trocarTema(TemaVisual t) async {
    preferencias = _com(tema: t);
    notifyListeners();
    await _gravarPreferencias();
  }

  Future<void> definirNotificar(bool v) async {
    preferencias = _com(notificarNoticias: v);
    notifyListeners();
    if (await _gravarPreferencias() && v && !_plataforma.windows) {
      await _pedirPermissao();
    }
    await _agendarNoticias();
  }

  Future<void> definirOrdemRadar(String chave) async {
    preferencias = _com(ordemRadar: chave);
    notifyListeners();
    await _gravarPreferencias();
  }

  /// Devolve se gravou.
  Future<bool> _gravarPreferencias() async {
    try {
      await _servicos.salvarPreferencias(preferencias);
      return true;
    } catch (e) {
      avisar('Não foi possível salvar', textoErro(e));
      return false;
    }
  }

  // --- visão (meus dados ou amigo) e mês

  /// `null` volta para "Meus dados". Vale o último pedido; o erro de um
  /// pedido superado ("... foi cancelado.") não aparece (py:3001-3009).
  Future<void> trocarVisao(String? email) async {
    radarPedido = null; // pedido feito sobre a outra visão
    if (email == null && amigo == null && !carregandoAmigo) return;
    final geracao = ++_geracaoVisao;
    if (email == null) {
      carregandoAmigo = false;
      try {
        _pedido = null;
        await _servicos.esquecerAmigo();
        final inicial = await _servicos.mesInicial();
        if (geracao != _geracaoVisao) return;
        amigo = null;
        mes = inicial;
      } catch (e) {
        if (geracao != _geracaoVisao) return;
        avisar('Não foi possível carregar', textoErro(e));
      }
      notifyListeners();
      return;
    }
    await _abrirAmigo(email, geracao);
  }

  /// Baixa os dados de [email] e os abre; devolve se deu certo (falso no
  /// erro e no pedido superado). [avancarVersao] avança `versaoDados` antes
  /// do aviso final, para as telas recarregarem uma vez só.
  Future<bool> _abrirAmigo(
    String email,
    int geracao, {
    bool avancarVersao = false,
  }) async {
    carregandoAmigo = true;
    _pedido = email;
    notifyListeners();
    var aberto = false;
    try {
      final resumo = await _servicos.carregarAmigo(email);
      if (geracao != _geracaoVisao) return false;
      amigo = email;
      mes = resumo.mesInicial;
      aberto = true;
      if (avancarVersao) versaoDados++;
    } catch (e) {
      if (geracao != _geracaoVisao) return false;
      if (!_superado(e)) avisar('Não foi possível carregar', textoErro(e));
    }
    _pedido = null;
    carregandoAmigo = false;
    notifyListeners();
    return aberto;
  }

  /// "Atualizar" da visão de amigo: baixa os dados dele de novo. O e-mail não
  /// muda, então `versaoDados` avança para Apuração, Caixa e Radar
  /// recarregarem; na falha nada recarrega.
  Future<void> atualizarAmigo() async {
    final email = amigo;
    if (email == null) return;
    await _abrirAmigo(email, ++_geracaoVisao, avancarVersao: true);
  }

  bool _superado(Object e) => e is PedidoSuperado;

  /// O serviço já limpou o amigo quando o usuário sai da conta ou o remove:
  /// aqui a visão acompanha, invalidando qualquer pedido em voo.
  /// Conferências simultâneas viram uma só mais uma repetição.
  Future<void> _conferirVisao() async {
    if (_conferindo) {
      _reconferir = true;
      return;
    }
    _conferindo = true;
    try {
      do {
        _reconferir = false;
        await _conferirUmaVez();
      } while (_reconferir);
    } finally {
      _conferindo = false;
    }
  }

  Future<void> _conferirUmaVez() async {
    final aberto = amigo;
    final pedido = _pedido;
    if (aberto == null && pedido == null) return;
    final geracao = _geracaoVisao;
    try {
      final semConta = conta.email == null;
      final lista = semConta ? <Amigo>[] : await _servicos.amigos();
      if (geracao != _geracaoVisao) {
        _reconferir = true; // o que vimos já é velho: confere de novo
        return;
      }
      bool sumiu(String? e) =>
          e != null && (semConta || !lista.any((a) => a.email == e));
      if (sumiu(aberto) || (aberto == null && sumiu(pedido))) {
        await _voltarAosMeus();
      } else if (sumiu(pedido)) {
        _cancelarPedido(); // só a carga em voo; o amigo aberto fica
      }
    } catch (_) {
      // sem como conferir: o próximo evento tenta de novo
    }
  }

  void _cancelarPedido() {
    _geracaoVisao++;
    _pedido = null;
    carregandoAmigo = false;
    notifyListeners();
  }

  Future<void> _voltarAosMeus() async {
    final geracao = ++_geracaoVisao;
    amigo = null;
    _pedido = null;
    carregandoAmigo = false;
    versaoDados++;
    notifyListeners();
    try {
      final inicial = await _servicos.mesInicial();
      if (geracao != _geracaoVisao) return;
      mes = inicial;
      notifyListeners();
    } catch (_) {
      // o mês anterior fica; o seletor do Apuração corrige
    }
  }

  void trocarMes(String novo) {
    mes = novo;
    notifyListeners();
  }

  /// Volta para "Meus dados" e, se o mês exibido estiver fechado, vai para o
  /// mês inicial; devolve a visão aberta (`preparar_operacao`,
  /// calculadora_darf.py:2646-2653).
  Future<VisaoMes> prepararOperacao() async {
    if (amigo != null || carregandoAmigo) await trocarVisao(null);
    var visao = await _servicos.carregarMes(mes);
    if (visao.dados.fechado) {
      final inicial = await _servicos.mesInicial();
      if (inicial != mes) {
        mes = inicial;
        notifyListeners();
        visao = await _servicos.carregarMes(inicial);
      }
    }
    return visao;
  }

  Future<void> atualizarSaldo() async {
    try {
      final r = (await _servicos.caixa()).resumo;
      textoSaldo = r.definido ? 'Saldo: ${brl(r.disponivel)}' : 'Definir saldo';
      notifyListeners();
    } catch (_) {
      // o texto anterior fica; a tela do Caixa mostra o erro
    }
  }

  // --- ciclo de vida

  /// No Android, ao voltar ao primeiro plano, verifica as metas
  /// (android/main.py:644-646); no Windows o foco da janela não faz isso.
  void aoMudarCiclo(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed && !_plataforma.windows) {
      unawaited(_verificarMetas());
    }
  }

  Future<void> _verificarMetas() async {
    try {
      final r = await _servicos.verificarMetas();
      if (r is VerificacaoConcluida) avisarRelatorioMetas(r.relatorio);
    } catch (_) {
      // verificação de fundo: o próximo passo do timer tenta de novo
    }
  }

  // --- eventos dos serviços

  void _aoEvento(EventoServico e) {
    switch (e) {
      case EventoConta():
        final caiu = _comSessao(conta) && !_comSessao(e.conta);
        final outroEmail = conta.email != e.conta.email;
        // a próxima listagem decide de novo; na partida o e-mail chega depois
        // do token e não é troca de conta
        if (caiu || (outroEmail && conta.email != null)) _inscreverPush(false);
        conta = e.conta;
        if (caiu || outroEmail) radarPedido = null;
        if (outroEmail) {
          // o aviso da outra conta não vale; o serviço já zerou o avisado
          relatoriosNovos = const [];
          _avisados.clear();
          if (conferirRelatoriosAoIniciar) {
            unawaited(_conferirRelatoriosNovos());
          }
        }
        contaCarregada = true;
        if (caiu && saidaPedida) {
          saidaPedida = false;
        } else if (caiu && _plataforma.web) {
          // o Sincronizador sai em silêncio quando a renovação dá 401 sem
          // e-mail; na Web a tela de login explica a queda
          avisar('Sessão expirada', 'Faça login novamente.');
        }
        notifyListeners();
        unawaited(_conferirVisao());
      case EventoDadosMudaram():
        versaoDados++;
        versaoNoticias++; // o radar pode ter mudado pela sincronização
        notifyListeners();
        unawaited(_conferirVisao());
        unawaited(atualizarSaldo());
        unawaited(_atualizarMetas());
      case EventoAviso():
        avisar(e.titulo, semPrefixoException(e.texto));
      case EventoMigracao():
        avisar(e.titulo, e.texto);
      case EventoConfigIlegivel():
        erroConfig = e.mensagem;
        notifyListeners();
      case EventoNoticias():
        naoLidas = e.visao.naoLidas;
        versaoNoticias++;
        notifyListeners();
        unawaited(_notificarNoticias(e.notificar));
      case EventoMetas():
        avisarRelatorioMetas(e.relatorio);
        unawaited(_atualizarMetas());
      case EventoProgresso():
        break;
    }
  }

  Future<void> _atualizarConta() async {
    try {
      conta = await _servicos.conta();
    } catch (_) {
      // os eventos de conta corrigem o estado
    } finally {
      contaCarregada = true;
      notifyListeners();
    }
  }

  /// Com token ou e-mail: na Web, fora da tela de login.
  static bool _comSessao(EstadoConta c) => c.temToken || c.email != null;

  Future<void> _atualizarNaoLidas() async {
    try {
      naoLidas = (await _servicos.noticias()).naoLidas;
      notifyListeners();
    } catch (_) {
      // o selo aparece no próximo evento de notícias
    }
  }

  Future<void> _atualizarMetas() async {
    try {
      metasAtivas = (await _servicos.metas()).ativas;
      notifyListeners();
    } catch (_) {
      // só o "· N ativas" do cabeçalho
    }
  }

  /// A nova versão a oferecer, uma só vez.
  InfoAtualizacao? tomarAtualizacao() {
    final info = atualizacao;
    atualizacao = null;
    return info;
  }

  Future<void> _verificarAtualizacao() async {
    try {
      atualizacao = await _servicos.verificarAtualizacao();
      notifyListeners();
    } catch (_) {
      // sem rede ou sem versão nova: silencioso (py:2663)
    }
  }

  // --- notificações (plugins: toda chamada captura a exceção)

  Future<void> _iniciarNotificacoes() async {
    try {
      await _plataforma.iniciarNotificacoes(_aoTocar);
    } catch (e) {
      _avisarNotificacao(e);
    }
    if (preferencias.notificarNoticias && !_plataforma.windows) {
      await _pedirPermissao();
    }
  }

  /// Pedido em curso: o plugin falha num segundo pedido simultâneo
  /// (PERMISSION_REQUEST_IN_PROGRESS), então quem chega junto espera o mesmo.
  Future<void>? _pedindoPermissao;

  Future<void> _pedirPermissao() => _pedindoPermissao ??= _pedirAgora()
      .whenComplete(() => _pedindoPermissao = null);

  Future<void> _pedirAgora() async {
    try {
      await _plataforma.pedirPermissaoNotificacoes();
    } catch (e) {
      _avisarNotificacao(e);
    }
  }

  /// Toque numa notificação: o link da notícia, ou a aba Notícias no resumo.
  void _aoTocar(String link) {
    final uri = link.isEmpty ? null : Uri.tryParse(link);
    if (uri == null) {
      irPara(Aba.noticias);
      return;
    }
    unawaited(abrirLink(uri));
  }

  /// Abre no navegador; se não abrir, avisa.
  Future<void> abrirLink(Uri uri) async {
    try {
      if (await _plataforma.abrirUrl(uri)) return;
      avisar('Não foi possível abrir', 'Não foi possível abrir o navegador.');
    } catch (e) {
      avisar('Não foi possível abrir', textoErro(e));
    }
  }

  Future<void> _notificarNoticias(List<(String, String, String)> novas) async {
    if (!preferencias.notificarNoticias) return;
    for (final (titulo, corpo, link) in novas) {
      try {
        // o mesmo id da tarefa de segundo plano: repetida substitui
        final id = idNotificacao(titulo, link);
        await _plataforma.notificar(id, titulo, corpo, link);
      } catch (e) {
        _avisarNotificacao(e);
        return;
      }
    }
  }

  /// Pedidos ao plugin um de cada vez: alternar rápido não cruza um
  /// `registrar` com um `cancelar`.
  Future<void> _filaAgendamento = Future.value();

  /// Tarefa de notícias com o app fechado, só no Android, com a opção da hora
  /// em que o pedido sai da fila. Falha do plugin vai só para o log, sem aviso.
  Future<void> _agendarNoticias() =>
      _filaAgendamento = _filaAgendamento.then((_) => _agendarAgora());

  Future<void> _agendarAgora() async {
    if (!_plataforma.android) return;
    try {
      await _plataforma.agendarNoticiasSegundoPlano(
        preferencias.notificarNoticias,
      );
    } catch (e, pilha) {
      developer.log(
        'falha ao agendar a tarefa de notícias',
        name: 'segundo_plano',
        error: e,
        stackTrace: pilha,
      );
    }
  }

  /// Uma falha de notificação por sessão, para não repetir o aviso a cada
  /// rodada de notícias.
  void _avisarNotificacao(Object e) {
    if (_avisouNotificacao) return;
    _avisouNotificacao = true;
    avisar('Notificações indisponíveis', textoErro(e));
  }

  // --- push dos relatórios (falhas só no log: o push é um extra)

  /// Último pedido ao canal (null = nenhum, ou o último falhou).
  bool? _inscritoPush;
  bool _permissaoPushPedida = false;

  /// Os pedidos ao canal saem um de cada vez, na ordem.
  Future<void> _filaPush = Future.value();

  /// Relatório tocado na notificação que a aba Relatórios ainda não abriu.
  String? relatorioPedido;

  /// Conta os toques em notificação de relatório: a casca fecha o que estiver
  /// por cima (ativo aberto, diálogos) a cada toque novo.
  int toquesRelatorio = 0;

  void _inscreverPush(bool inscrito) {
    if (_inscritoPush == inscrito) return;
    _inscritoPush = inscrito;
    _filaPush = _filaPush.then((_) => _enviarInscricao(inscrito));
  }

  Future<void> _enviarInscricao(bool inscrito) async {
    if (inscrito && !_permissaoPushPedida && _plataforma.android) {
      _permissaoPushPedida = true;
      await _pedirPermissao();
    }
    try {
      await _plataforma.inscreverRelatorios(inscrito);
    } catch (e) {
      developer.log('inscrição no push falhou: $e', name: 'push');
      // a próxima listagem tenta de novo
      if (_inscritoPush == inscrito) _inscritoPush = null;
    }
  }

  Future<void> _iniciarPush() async {
    _plataforma.ouvirPush(
      aoRelatorioNovo: (_) => unawaited(_conferirRelatoriosNovos()),
      aoTocarRelatorio: abrirRelatorioDaNotificacao,
    );
    try {
      final nome = await _plataforma.relatorioDaPartida();
      if (nome != null) abrirRelatorioDaNotificacao(nome);
    } catch (e) {
      developer.log('relatório da partida falhou: $e', name: 'push');
    }
  }

  /// Toque na notificação de relatório: a aba Relatórios abre [nome].
  void abrirRelatorioDaNotificacao(String nome) {
    relatorioPedido = nome;
    toquesRelatorio++;
    aba = Aba.relatorios;
    notifyListeners();
  }

  /// O relatório pedido pela notificação, uma só vez.
  String? tomarRelatorioPedido() {
    final nome = relatorioPedido;
    relatorioPedido = null;
    return nome;
  }

  /// Pedido tomado antes de haver sessão: volta para a listagem da troca de
  /// conta, sem avisar ninguém (um toque novo prevalece).
  void devolverRelatorioPedido(String nome) {
    relatorioPedido ??= nome;
  }
}
