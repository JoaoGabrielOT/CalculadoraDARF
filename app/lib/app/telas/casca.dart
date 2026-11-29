// Casca adaptativa: barra lateral e cabeçalho no PC (>= 840), barra inferior
// e telas deslizáveis no celular. Os avisos viram diálogo no PC e SnackBar no
// celular.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../integracoes/integracoes.dart';
import '../componentes/controles.dart';
import '../componentes/seletor_dados.dart';
import '../estado/estado_app.dart';
import '../regras/textos.dart';
import '../tema/cores_app.dart';
import '../tema/layout.dart';
import 'apuracao/tela_apuracao.dart';
import 'atualizacao/dialogo_atualizacao.dart';
import 'caixa/tela_caixa.dart';
import 'conta/tela_conta.dart';
import 'falha_inicial.dart';
import 'metas/tela_metas.dart';
import 'noticias/tela_noticias.dart';
import 'radar/tela_radar.dart';
import 'relatorios/tela_relatorios.dart';

extension on Aba {
  String get rotulo => switch (this) {
    Aba.apuracao => 'Apuração',
    Aba.caixa => 'Caixa',
    Aba.radar => 'Radar',
    Aba.noticias => 'Notícias',
    Aba.relatorios => 'Relatórios',
    Aba.conta => 'Conta',
  };

  /// Na barra lateral a primeira aba leva também o nome do DARF.
  String get rotuloLateral => this == Aba.apuracao ? 'Apuração / DARF' : rotulo;

  IconData get icone => switch (this) {
    Aba.apuracao => Icons.receipt_long,
    Aba.caixa => Icons.account_balance_wallet,
    Aba.radar => Icons.insights,
    Aba.noticias => Icons.newspaper,
    Aba.relatorios => Icons.summarize,
    Aba.conta => Icons.account_circle,
  };
}

class Casca extends StatefulWidget {
  /// [telaDaAba] troca o conteúdo das abas (os testes);
  /// sem ele cada aba mostra a tela dela.
  const Casca({super.key, this.telaDaAba});

  final Widget Function(Aba aba)? telaDaAba;

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> {
  late final EstadoApp _estado = context.read<EstadoApp>();
  late final PageController _controlador = PageController(
    initialPage: _estado.aba.index,
  );
  late final AppLifecycleListener _ciclo;

  /// Mantém o estado das telas quando a casca troca de layout.
  final GlobalKey _chavePaginas = GlobalKey();
  bool _mostrandoAvisos = false;
  bool _quadroAgendado = false;

  /// Último `toquesRelatorio` tratado.
  int _toquesVistos = 0;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onStateChange: _estado.aoMudarCiclo);
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final estado = context.watch<EstadoApp>();
    if (estado.falhaInicial != null) {
      return CorpoFalha(estado.falhaInicial!, aoTentar: estado.iniciar);
    }
    if (estado.carregando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final grande = expandido(context);
    final fora =
        _controlador.hasClients &&
        _controlador.page?.round() != estado.aba.index;
    if (fora ||
        estado.avisos.isNotEmpty ||
        estado.atualizacao != null ||
        estado.toquesRelatorio != _toquesVistos) {
      _agendarQuadro();
    }

    final paginas = PageView(
      key: _chavePaginas,
      controller: _controlador,
      // no PC as abas só trocam pela barra lateral
      physics: grande ? const NeverScrollableScrollPhysics() : null,
      onPageChanged: (i) => estado.irPara(Aba.values[i]),
      children: [
        for (final a in Aba.values)
          _Pagina(
            key: ValueKey(a),
            child: widget.telaDaAba?.call(a) ?? _telaPadrao(a),
          ),
      ],
    );
    final amigo = estado.amigo;
    final corpo = Column(
      children: [
        if (amigo != null) _FaixaAmigo(estado, amigo),
        ..._faixas(estado),
        Expanded(child: paginas),
      ],
    );

    final cores = CoresApp.de(context);
    final gradiente = cores.fundoGradiente;
    final fundo = gradiente == null ? null : Colors.transparent;
    final cena = grande
        ? Scaffold(
            backgroundColor: fundo,
            body: Row(
              children: [
                _BarraLateral(estado),
                Expanded(
                  child: Column(
                    children: [
                      _Cabecalho(estado),
                      ..._faixas(estado),
                      Expanded(child: paginas),
                    ],
                  ),
                ),
              ],
            ),
          )
        : Scaffold(
            backgroundColor: fundo,
            appBar: AppBar(
              backgroundColor: fundo,
              title: const Text(
                'Calculadora DARF',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              actions: [
                const SeletorDados(soIcone: true),
                IconButton(
                  icon: Icon(_iconeSync(estado.conta.status)),
                  tooltip: textoStatusSync(estado.conta),
                  onPressed: () => estado.irPara(Aba.conta),
                ),
              ],
            ),
            body: corpo,
            bottomNavigationBar: NavigationBar(
              selectedIndex: estado.aba.index,
              onDestinationSelected: (i) => estado.irPara(Aba.values[i]),
              destinations: [
                for (final a in Aba.values)
                  NavigationDestination(
                    icon: _IconeAba(a, estado),
                    label: a.rotulo,
                  ),
              ],
            ),
          );
    if (gradiente == null) return cena;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: gradiente),
      child: cena,
    );
  }

  /// Uma só chamada pendente por quadro, por mais que a casca reconstrua.
  void _agendarQuadro() {
    if (_quadroAgendado) return;
    _quadroAgendado = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _quadroAgendado = false;
      _depoisDoQuadro();
    });
  }

  List<Widget> _faixas(EstadoApp estado) => [
    if (estado.servicosEncerrados) const _FaixaAviso(textoServicosEncerrados),
    if (estado.erroConfig != null)
      _FaixaAviso(
        '${estado.erroConfig}\n'
        'Enquanto o config.json estiver vazio ou corrompido, nenhuma '
        'alteração é gravada. Feche o app, corrija ou mova esse '
        'arquivo (na pasta de dados do app) e abra o app de novo.',
      ),
  ];

  void _depoisDoQuadro() {
    if (!mounted) return;
    if (_estado.toquesRelatorio != _toquesVistos) {
      // toque na notificação de relatório: nada fica por cima da aba
      _toquesVistos = _estado.toquesRelatorio;
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
    final destino = _estado.aba.index;
    if (_controlador.hasClients && _controlador.page?.round() != destino) {
      _controlador.jumpToPage(destino);
    }
    if (_estado.avisos.isNotEmpty) unawaited(_mostrarAvisos());
    final nova = _estado.tomarAtualizacao();
    if (nova != null) unawaited(oferecerAtualizacao(context, nova));
  }

  Future<void> _mostrarAvisos() async {
    if (_mostrandoAvisos) return;
    _mostrandoAvisos = true;
    try {
      while (true) {
        if (!mounted) break;
        final aviso = _estado.proximoAviso();
        if (aviso == null) break;
        if (expandido(context)) {
          await showDialog<void>(
            context: context,
            builder: (contexto) => AlertDialog(
              title: Text(aviso.titulo),
              content: SelectableText(aviso.texto),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(contexto).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${aviso.titulo}: ${aviso.texto}'),
              duration: const Duration(seconds: 6),
            ),
          );
        }
      }
    } finally {
      _mostrandoAvisos = false;
    }
  }
}

IconData _iconeSync(StatusSync s) => switch (s) {
  StatusSync.off => Icons.cloud_off,
  StatusSync.login || StatusSync.sync => Icons.sync,
  StatusSync.ok => Icons.cloud_done,
  StatusSync.pendente => Icons.cloud_upload,
  StatusSync.offline => Icons.cloud_off,
  StatusSync.erro => Icons.error_outline,
};

/// Ícone da aba; Notícias leva o selo de não lidas e Relatórios o de
/// relatórios novos (somem dentro da própria aba, android/main.py:1944).
class _IconeAba extends StatelessWidget {
  const _IconeAba(this.aba, this.estado);

  final Aba aba;
  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final icone = Icon(aba.icone);
    final n = switch (aba) {
      Aba.noticias => estado.naoLidas,
      Aba.relatorios => estado.relatoriosNovos.length,
      _ => 0,
    };
    if (aba != Aba.noticias && aba != Aba.relatorios) return icone;
    return Badge(
      isLabelVisible: n > 0 && estado.aba != aba,
      label: Text('$n'),
      child: icone,
    );
  }
}

class _BarraLateral extends StatelessWidget {
  const _BarraLateral(this.estado);

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) => NavigationRail(
    extended: true,
    minExtendedWidth: 210,
    selectedIndex: estado.aba.index,
    onDestinationSelected: (i) => estado.irPara(Aba.values[i]),
    destinations: [
      for (final a in Aba.values)
        NavigationRailDestination(
          icon: _IconeAba(a, estado),
          label: Text(a.rotuloLateral),
        ),
    ],
  );
}

/// Calculadora_darf.py:1297-1322, numa linha: título e subtítulo à esquerda;
/// status, saldo, metas, seletor de dados e conta à direita. Com menos de
/// [_larguraCabecalhoCheio] de largura disponível as metas e o seletor viram
/// ícone e o status vira só o ponto, com o texto no tooltip.
class _Cabecalho extends StatelessWidget {
  const _Cabecalho(this.estado);

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    // decide pela largura que sobra ao lado da barra lateral, não pela janela
    return LayoutBuilder(
      builder: (context, restricoes) =>
          _linha(context, restricoes.maxWidth < _larguraCabecalhoCheio),
    );
  }

  Widget _linha(BuildContext context, bool estreito) {
    final cores = CoresApp.de(context);
    final amigo = estado.amigo;
    final ativas = estado.metasAtivas;
    final status = textoStatusSync(estado.conta);
    final corStatus = corSync(cores, estado.conta.status);
    final metas = ativas > 0 ? 'Meta de lucro · $ativas' : 'Meta de lucro';
    void aoMetas() => unawaited(abrirMetas(context));
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calculadora DARF',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                Text(
                  amigo == null
                      ? 'Ações e BDRs · apuração mensal de IR'
                      : 'Dados de $amigo · somente leitura',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: amigo == null ? cores.textoSuave : cores.aviso,
                  ),
                ),
              ],
            ),
          ),
          if (estreito)
            Tooltip(
              message: status,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: corStatus,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 10),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: corStatus,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          BotaoLeve(
            icone: Icons.account_balance_wallet_outlined,
            rotulo: estado.textoSaldo,
            onPressed: () => estado.irPara(Aba.caixa),
          ),
          if (estreito)
            BotaoIcone(
              icone: Icons.track_changes,
              tooltip: metas,
              marcado: ativas > 0,
              onPressed: aoMetas,
            )
          else
            BotaoLeve(
              icone: Icons.track_changes,
              rotulo: metas,
              onPressed: aoMetas,
            ),
          SeletorDados(soIcone: estreito),
          if (amigo != null) _BotaoAtualizarAmigo(estado),
          _Conta(estado),
        ],
      ),
    );
  }
}

/// Largura do cabeçalho (sem a barra lateral de 210 px) abaixo da qual ele
/// encolhe para ícones: a janela de 1200 px do spec.
const _larguraCabecalhoCheio = 990.0;

/// "Atualizar" da visão de amigo (cabeçalho do PC e faixa do celular).
class _BotaoAtualizarAmigo extends StatelessWidget {
  const _BotaoAtualizarAmigo(this.estado);

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) => BotaoIcone(
    icone: Icons.refresh,
    tooltip: 'Atualizar dados do amigo',
    onPressed: estado.carregandoAmigo
        ? null
        : () => unawaited(estado.atualizarAmigo()),
  );
}

/// Avatar com a inicial do e-mail (tooltip com o e-mail) ou, sem conta,
/// "Conectar Google". Os dois abrem `clicarConta`.
class _Conta extends StatelessWidget {
  const _Conta(this.estado);

  final EstadoApp estado;

  @override
  Widget build(BuildContext context) {
    final email = estado.conta.email;
    // o Windows desabilita o botão enquanto espera o login (py:2760)
    final login =
        estado.conta.ocupado || estado.conta.status == StatusSync.login;
    final aoTocar = login ? null : () => unawaited(clicarConta(context));
    if (email == null) {
      return BotaoSecundario(
        icone: Icons.login,
        rotulo: 'Conectar Google',
        onPressed: aoTocar,
      );
    }
    final cores = CoresApp.de(context);
    return IconButton(
      tooltip: email,
      onPressed: aoTocar,
      padding: EdgeInsets.zero,
      style: const ButtonStyle(
        fixedSize: WidgetStatePropertyAll(Size.square(40)),
        minimumSize: WidgetStatePropertyAll(Size.square(40)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      // as cores fixas do avatar não apagam sozinhas: esmaece no login
      icon: Opacity(
        opacity: login ? .38 : 1,
        child: CircleAvatar(
          radius: 17,
          backgroundColor: cores.destaque,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          child: Text(
            email.isEmpty ? '?' : email.characters.first.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

/// Celular: faixa fixa abaixo do AppBar com o amigo aberto; empurra o
/// conteúdo e some ao voltar para "Meus dados".
class _FaixaAmigo extends StatelessWidget {
  const _FaixaAmigo(this.estado, this.amigo);

  final EstadoApp estado;
  final String amigo;

  @override
  Widget build(BuildContext context) {
    final cores = CoresApp.de(context);
    return Material(
      color: cores.aviso.withValues(alpha: .18),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(
          children: [
            Icon(Icons.group, size: 18, color: cores.aviso),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Dados de $amigo · somente leitura',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            _BotaoAtualizarAmigo(estado),
            BotaoLeve(
              icone: Icons.arrow_back,
              rotulo: 'Voltar aos meus',
              onPressed: () => unawaited(estado.trocarVisao(null)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Faixa fixa no topo (config ilegível, serviços encerrados).
class _FaixaAviso extends StatelessWidget {
  const _FaixaAviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final cores = CoresApp.de(context);
    return Material(
      color: cores.aviso.withValues(alpha: .18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.warning_amber, color: cores.aviso),
            const SizedBox(width: 12),
            Expanded(child: Text(texto)),
          ],
        ),
      ),
    );
  }
}

/// Mantém a aba viva fora da tela (estado, rolagem, formulários).
class _Pagina extends StatefulWidget {
  const _Pagina({super.key, required this.child});

  final Widget child;

  @override
  State<_Pagina> createState() => _PaginaState();
}

class _PaginaState extends State<_Pagina> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// A tela de cada aba.
Widget _telaPadrao(Aba a) => switch (a) {
  Aba.apuracao => Builder(
    builder: (c) => TelaApuracao(
      aoAbrirMetas: () => unawaited(abrirMetas(c)),
      conteudo: listasApuracao,
      sliversCompactos: listasSliversApuracao,
    ),
  ),
  Aba.caixa => const TelaCaixa(),
  Aba.radar => const TelaRadar(),
  Aba.noticias => const TelaNoticias(),
  Aba.relatorios => const TelaRelatorios(),
  Aba.conta => const TelaConta(),
};
