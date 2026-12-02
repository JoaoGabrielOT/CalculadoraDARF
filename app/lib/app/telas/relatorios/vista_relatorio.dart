// Vista do relatório (abertura ou fechamento), com as seções a–k do pedido na
// ordem, os blocos do schema 2 (painéis, placar do Radar, Ibovespa, depois do
// fechamento, agenda e glossário) e a paleta fixa do e-mail dentro dos
// cartões do tema. Os ativos vêm numa grade
// de cards com linhas preguiçosas (a quantidade muda a cada relatório); o card
// abre o relatório completo do ativo. Campo de texto ausente: a linha some;
// valor ausente numa linha que precisa existir: "—".

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/destaques.dart';
import '../../../nucleo/relatorios/filtros_relatorio.dart';
import '../../../nucleo/relatorios/guia.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../../nucleo/relatorios/selecao.dart' as selecao show rotuloTipo;
import '../../../nucleo/relatorios/trading.dart';
import '../../componentes/cartao.dart';
import '../../componentes/controles.dart' show BotaoIcone, Selo;
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'ativo_aberto.dart';
import 'barra_filtros_relatorio.dart';
import 'especialistas_ativo.dart';
import 'fechamento_relatorio.dart';
import 'grade_ativos.dart';
import 'ordem_ativos.dart';
import 'paineis_relatorio.dart';
import 'paleta_relatorio.dart';
import 'radar_trading.dart';
import 'secao_recolhivel.dart';

class VistaRelatorio extends StatefulWidget {
  const VistaRelatorio({
    super.key,
    required this.relatorio,
    required this.aoAbrirLink,
    this.topo = const [],
    this.carteira,
    this.aoVerNoRadar,
  });

  final Relatorio relatorio;
  final void Function(Uri) aoAbrirLink;

  /// "Ver no Radar" no ativo aberto; null = sem o botão.
  final void Function(AtivoRelatorio)? aoVerNoRadar;

  /// Mensagens da aba acima do relatório.
  final List<Widget> topo;

  /// Tickers com posição aberta no mês atual; null = não carregou (o filtro
  /// "Na minha carteira" não aparece).
  final Set<String>? carteira;

  @override
  State<VistaRelatorio> createState() => _EstadoVista();
}

class _EstadoVista extends State<VistaRelatorio> {
  /// O filtro vive aqui: mudar não recarrega o relatório.
  FiltroAtivos _filtro = const FiltroAtivos();

  /// Ordem dos cards (só com trading); também vive aqui.
  OrdemAtivos _ordem = OrdemAtivos.radar;
  bool _invertido = false;

  @override
  void didUpdateWidget(VistaRelatorio antigo) {
    super.didUpdateWidget(antigo);
    // Outro relatório (ou o mesmo atualizado): tipo escolhido que sumiu não
    // pode ficar escondendo tudo sem chip para desmarcar.
    if (!identical(antigo.relatorio, widget.relatorio) &&
        _filtro.tipos.isNotEmpty) {
      final presentes = tiposPresentes(widget.relatorio.ativos).toSet();
      final tipos = _filtro.tipos.intersection(presentes);
      if (tipos.length != _filtro.tipos.length) {
        _filtro = _filtro.copiar(tipos: tipos);
      }
    }
    // Sem trading, o chip "Com alertas" some: o filtro não pode ficar ligado.
    if (!widget.relatorio.temTrading && _filtro.soComAlertas) {
      _filtro = _filtro.copiar(soComAlertas: false);
    }
    if (antigo.carteira != null && widget.carteira == null) {
      _filtro = _filtro.copiar(soCarteira: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.relatorio;
    final topo = widget.topo;
    final aoAbrirLink = widget.aoAbrirLink;
    final margem = expandido(context) ? 24.0 : 12.0;
    Widget bloco(Widget w) => SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(margem, 0, margem, 16),
        child: w,
      ),
    );
    final edu = r.educacaoRisco;
    // Calculada uma vez: termômetro, destaques e cartões usam a mesma.
    final trading = r.temTrading;
    final ativos = trading
        ? ordenarAtivos(r.ativos, _ordem, invertido: _invertido)
        : ordenarParaExibicao(r.ativos);
    final destaques = [
      for (final a in ativos)
        if (emDestaque(a)) a,
    ];
    final idDestaques = Set<AtivoRelatorio>.identity()..addAll(destaques);
    final fechamento = r.destaques;
    // Os blocos que mudam de lugar no layout de trading.
    void abrir(int i) => abrirAtivo(
      context,
      ativos: ativos,
      indice: i,
      aoAbrirLink: aoAbrirLink,
      aoVerNoRadar: widget.aoVerNoRadar,
      tipoRelatorio: r.tipo,
    );
    final radarW = [
      if (RadarTradingWidget.temConteudo(r.radarTrading))
        // A lista inteira, sem filtros, na ordem de exibição.
        bloco(
          RadarTradingWidget(
            radar: r.radarTrading!,
            ativos: ativos,
            aoAbrir: abrir,
          ),
        ),
    ];
    final agendaW = [
      if (r.agenda.isNotEmpty) bloco(AgendaRelatorio(r.agenda, tipo: r.tipo)),
    ];
    final fechamentoW = [
      if (fechamento != null) ...[
        if (fechamento.placarRadar.isNotEmpty)
          bloco(PlacarRadar(fechamento.placarRadar)),
        if (fechamento.maioresAltasIbovespa.isNotEmpty ||
            fechamento.maioresBaixasIbovespa.isNotEmpty)
          bloco(
            IbovespaFechamento(
              altas: fechamento.maioresAltasIbovespa,
              baixas: fechamento.maioresBaixasIbovespa,
            ),
          ),
        if (fechamento.aposFechamento.isNotEmpty)
          bloco(AposFechamento(fechamento.aposFechamento)),
      ],
    ];
    final paineisW = [
      if (PaineisRelatorio.temConteudo(
        r.painelEspecialistas,
        r.painelPrevisoes,
      ))
        bloco(
          PaineisRelatorio(
            especialistas: r.painelEspecialistas,
            previsoes: r.painelPrevisoes,
            ativos: ativos,
            aoAbrir: abrir,
          ),
        ),
    ];
    // Layout de trading: legenda, termômetro, painéis e glossário descem para
    // seções recolhíveis depois dos ativos.
    final recolhiveisW = [
      bloco(
        SecaoRecolhivel(
          id: 'leitura',
          titulo: 'Leitura das notícias',
          resumo: textoTermometro(r.termometro),
          construtor: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              const _Legenda(),
              _Termometro(r.termometro, ativos),
              if (destaques.isNotEmpty) _Destaques(destaques),
            ],
          ),
        ),
      ),
      if (PaineisRelatorio.temConteudo(
            r.painelEspecialistas,
            r.painelPrevisoes,
          ) ||
          temGuia(r))
        bloco(
          SecaoRecolhivel(
            id: 'paineis',
            titulo: 'Especialistas e previsões das casas',
            construtor: (_) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                if (temGuia(r)) const ExplicacaoPrecoAlvo(),
                if (PaineisRelatorio.temConteudo(
                  r.painelEspecialistas,
                  r.painelPrevisoes,
                ))
                  PaineisRelatorio(
                    especialistas: r.painelEspecialistas,
                    previsoes: r.painelPrevisoes,
                    ativos: ativos,
                    aoAbrir: abrir,
                  ),
              ],
            ),
          ),
        ),
      if (r.glossario.isNotEmpty)
        bloco(
          SecaoRecolhivel(
            id: 'glossario',
            titulo: 'Glossário',
            construtor: (_) => ConteudoGlossario(r.glossario),
          ),
        ),
    ];
    final filtrados = filtrarAtivos(
      ativos,
      _filtro,
      carteira: widget.carteira ?? const {},
    );
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        for (final w in topo) bloco(w),
        bloco(_Cabecalho(r)),
        if (!trading && temGuia(r)) bloco(const ExplicacaoPrecoAlvo()),
        if (r.avisosTopo.isNotEmpty || r.alertas.isNotEmpty) bloco(_Avisos(r)),
        if (!trading) bloco(const _Legenda()),
        if (r.indicadores.isNotEmpty) bloco(_Indicadores(r.indicadores)),
        if (r.resumo case final s?)
          bloco(
            _Secao(
              key: const Key('secao-e'),
              titulo: 'Resumo',
              child: Cartao(
                child: Text(
                  s,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
            ),
          ),
        if (trading) ...[
          ...radarW,
          ...agendaW,
          ...fechamentoW,
        ] else ...[
          ...paineisW,
          ...fechamentoW,
          bloco(_Termometro(r.termometro, ativos)),
          if (destaques.isNotEmpty) bloco(_Destaques(destaques)),
          ...agendaW,
        ],
        if (r.ativos.isEmpty)
          bloco(
            Text(
              'Nenhum ativo neste relatório.',
              key: const Key('sem-ativos'),
              style: TextStyle(color: CoresApp.de(context).textoSuave),
            ),
          )
        else ...[
          // A barra fica fora do `if`: com o resultado vazio ela continua
          // à vista. O filtro vale para os cartões.
          bloco(
            BarraFiltrosRelatorio(
              filtro: _filtro,
              aoMudar: (f) => setState(() => _filtro = f),
              tipos: tiposPresentes(ativos),
              mostrarCarteira: widget.carteira != null,
              mostrarAlertas: trading,
              exibidos: filtrados.length,
              total: ativos.length,
            ),
          ),
          if (trading)
            bloco(
              SeletorOrdemAtivos(
                ordem: _ordem,
                invertido: _invertido,
                aoMudar: (o, i) => setState(() {
                  _ordem = o;
                  _invertido = i;
                }),
              ),
            ),
          // Cabeçalho de h; a grade (linhas preguiçosas) vem logo abaixo.
          bloco(
            KeyedSubtree(key: const Key('secao-h'), child: _titulo('Ativos')),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: margem),
            sliver: SliverGradeAtivos(
              ativos: filtrados,
              destaques: idDestaques,
              trading: trading,
              aoAbrir: (i) => abrirAtivo(
                context,
                ativos: filtrados,
                indice: i,
                aoAbrirLink: aoAbrirLink,
                aoVerNoRadar: widget.aoVerNoRadar,
                tipoRelatorio: r.tipo,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 16 - SliverGradeAtivos.espaco(context)),
          ),
        ],
        if (trading) ...recolhiveisW,
        if (edu != null &&
            [
              edu.titulo,
              edu.formula,
              edu.exemplo,
              edu.alerta,
            ].any((s) => s != null))
          bloco(_EducacaoRisco(edu)),
        if (r.aviso case final s?)
          bloco(
            caixaRelatorio(
              key: const Key('secao-j'),
              fundo: PaletaRelatorio.avisoFundo,
              child: Text(
                s,
                style: const TextStyle(
                  color: PaletaRelatorio.textoCaixa,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        if (r.fontesCenario.isNotEmpty)
          bloco(_FontesCenario(r.fontesCenario, aoAbrirLink)),
      ],
    );
  }
}

/// "22 ativos do Radar", "1 ativo da lista reserva"; sem quantidade, null.
String? _textoOrigem(OrigemAtivos? o) {
  final n = o?.quantidade;
  if (n == null) return null;
  final lista = o!.aba?.trim().toLowerCase() == 'reserva'
      ? 'da lista reserva'
      : 'do Radar';
  return '$n ${n == 1 ? 'ativo' : 'ativos'} $lista';
}

Widget _titulo(String s) => tituloSecao(s);

/// Título curto da seção e o conteúdo embaixo; a [key] marca o início dela.
class _Secao extends StatelessWidget {
  const _Secao({super.key, required this.titulo, required this.child});

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [_titulo(titulo), child],
  );
}

// --- a) cabeçalho

class _Cabecalho extends StatelessWidget {
  const _Cabecalho(this.r);

  final Relatorio r;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final data = r.dataExtenso ?? (r.data.isEmpty ? null : dataCurta(r.data));
    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        if (r.titulo case final t?)
          Text(
            t,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (data != null)
              Text(
                data,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Selo(texto: selecao.rotuloTipo(r.tipo), cor: c.destaque),
          ],
        ),
        if (_textoOrigem(r.origemAtivos) case final o?)
          Text(o, style: TextStyle(color: c.textoSuave, fontSize: 13)),
        if (r.versaoNova)
          Text(
            'Este relatório usa um formato mais novo que esta versão do app; '
            'algumas partes podem não aparecer.',
            key: const Key('versao-nova'),
            style: TextStyle(color: c.textoSuave, fontSize: 12),
          ),
      ],
    );
    return Row(
      key: const Key('secao-a'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(child: textos),
        if (r.glossario.isNotEmpty)
          BotaoIcone(
            key: const Key('glossario-abrir'),
            icone: Icons.help_outline,
            tooltip: 'Glossário',
            onPressed: () => abrirGlossario(context, r.glossario),
          ),
      ],
    );
  }
}

// --- b) avisos e alertas

class _Avisos extends StatelessWidget {
  const _Avisos(this.r);

  final Relatorio r;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('secao-b'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final s in [...r.avisosTopo, ...r.alertas])
          caixaRelatorio(
            fundo: PaletaRelatorio.ambarFundo,
            child: Text(
              s,
              style: const TextStyle(
                color: PaletaRelatorio.textoCaixa,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}

// --- c) legenda

class _Legenda extends StatelessWidget {
  const _Legenda();

  static const _textos = {
    Leitura.positiva:
        'Positiva: notícias e números do dia favoráveis à empresa.',
    Leitura.mista: 'Mista: sinais favoráveis e desfavoráveis ao mesmo tempo.',
    Leitura.neutra: 'Neutra: nada relevante para o preço no dia.',
    Leitura.negativa:
        'Negativa: notícias e números do dia desfavoráveis à empresa.',
  };

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return Cartao(
      key: const Key('secao-c'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          for (final MapEntry(key: l, value: s) in _textos.entries)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: _Amostra(l),
                ),
                Expanded(child: Text(s, style: const TextStyle(fontSize: 13))),
              ],
            ),
          const SizedBox(height: 2),
          Text(
            'A leitura resume as notícias e os dados do dia. Não é previsão '
            'de preço nem recomendação de compra ou venda.',
            style: TextStyle(color: c.textoSuave, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Quadradinho com o fundo e a borda da leitura.
class _Amostra extends StatelessWidget {
  const _Amostra(this.leitura);

  final Leitura leitura;

  @override
  Widget build(BuildContext context) {
    final (cor, fundo) = PaletaRelatorio.coresLeitura(leitura);
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: fundo,
        border: Border.all(color: cor, width: 2),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

// --- d) indicadores

class _Indicadores extends StatelessWidget {
  const _Indicadores(this.indicadores);

  final List<Indicador> indicadores;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return _Secao(
      key: const Key('secao-d'),
      titulo: 'Indicadores',
      child: LayoutBuilder(
        builder: (context, caixa) {
          // Cartões de 240 só quando cabem pelo menos 2 lado a lado no espaço da
          // vista (não da janela); senão, a largura toda.
          final largura = caixa.maxWidth >= 2 * 240 + 12
              ? 240.0
              : caixa.maxWidth;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final ind in indicadores)
                SizedBox(
                  width: largura,
                  child: Cartao(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          ind.nome,
                          style: TextStyle(color: c.textoSuave, fontSize: 12),
                        ),
                        Text(
                          ind.valor,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (ind.variacao case final v?)
                          PilulaDirecao(v, ind.direcao),
                        if (ind.contexto case final s?)
                          Text(
                            s,
                            style: TextStyle(color: c.textoSuave, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// --- f) termômetro

class _Termometro extends StatelessWidget {
  const _Termometro(this.termometro, this.ativos);

  final Termometro termometro;

  /// Na ordem de exibição.
  final List<AtivoRelatorio> ativos;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      key: const Key('secao-f'),
      titulo: 'Termômetro',
      child: Cartao(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            if (ativos.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final a in ativos) _SeloTermometro(a)],
              ),
            // Divergente das leituras: valem os números do JSON.
            Text(textoTermometro(termometro)),
          ],
        ),
      ),
    );
  }
}

/// A chave fica no selo, dentro deste invólucro sem chave: tickers repetidos
/// não viram chaves duplicadas entre irmãos.
class _SeloTermometro extends StatelessWidget {
  const _SeloTermometro(this.ativo);

  final AtivoRelatorio ativo;

  @override
  Widget build(BuildContext context) => SeloLeitura(
    ativo.leitura,
    key: Key('selo-termometro-${ativo.ticker}'),
    texto: ativo.ticker,
  );
}

// --- sinais mais favoráveis (entre f e g)

class _Destaques extends StatelessWidget {
  const _Destaques(this.ativos);

  final List<AtivoRelatorio> ativos;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return _Secao(
      key: const Key('secao-destaques'),
      titulo: 'Sinais mais favoráveis',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.cartao,
          borderRadius: BorderRadius.circular(c.raioCartao),
          border: Border.all(
            color: PaletaRelatorio.verdeDestaque(context),
            width: 2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              for (final a in ativos) _LinhaDestaque(a),
              Text(
                'Leitura positiva e especialistas indicando compra. Não é '
                'previsão nem recomendação.',
                style: TextStyle(color: c.textoSuave, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A chave fica na coluna, dentro deste invólucro sem chave: tickers repetidos
/// não viram chaves duplicadas entre irmãos.
class _LinhaDestaque extends StatelessWidget {
  const _LinhaDestaque(this.ativo);

  final AtivoRelatorio ativo;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final a = ativo;
    return Column(
      key: Key('destaque-${a.ticker}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          '★ ${a.ticker}',
          style: TextStyle(
            color: PaletaRelatorio.verdeDestaque(context),
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (a.descricao case final d?)
          Text(d, style: TextStyle(color: c.textoSuave, fontSize: 12)),
        Text(textoPreco(a.preco), style: const TextStyle(fontSize: 13)),
        if (a.especialistas.resumo case final r?)
          Text(r, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

// --- i) educação de risco

class _EducacaoRisco extends StatelessWidget {
  const _EducacaoRisco(this.e);

  final EducacaoRisco e;

  @override
  Widget build(BuildContext context) {
    const estilo = TextStyle(color: PaletaRelatorio.azulTexto, fontSize: 13);
    return caixaRelatorio(
      key: const Key('secao-i'),
      fundo: PaletaRelatorio.azulFundo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          if (e.titulo case final s?)
            Text(
              s,
              style: estilo.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          if (e.formula case final s?)
            Text(s, style: estilo.copyWith(fontWeight: FontWeight.w600)),
          if (e.exemplo case final s?) Text(s, style: estilo),
          if (e.alerta case final s?)
            Text(
              s,
              style: estilo.copyWith(
                color: PaletaRelatorio.negativaTexto,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

// --- k) fontes do cenário

class _FontesCenario extends StatelessWidget {
  const _FontesCenario(this.fontes, this.aoAbrirLink);

  final List<Fonte> fontes;
  final void Function(Uri) aoAbrirLink;

  @override
  Widget build(BuildContext context) {
    return _Secao(
      key: const Key('secao-k'),
      titulo: 'Fontes do cenário',
      child: Wrap(
        spacing: 14,
        runSpacing: 2,
        children: [
          for (final f in fontes)
            LinkRelatorio(texto: f.nome, url: f.url, aoAbrir: aoAbrirLink),
        ],
      ),
    );
  }
}
