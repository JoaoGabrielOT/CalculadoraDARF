// Cartão de um ativo do relatório (seção h): faixa lateral na cor da leitura,
// ticker, descrição, selos (leitura, consenso e previsão das casas),
// explicação na caixa azul e os campos do dia, com o pregão e a comparação
// com a manhã no fechamento. Com `trading` (schema 3) o corpo segue a ordem do
// trader (resumo, último pregão, régua, indicadores, níveis...) e os
// especialistas e previsões ficam num recolhível. Campo ausente: a linha some.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/destaques.dart';
import '../../../nucleo/relatorios/regua_precos.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../componentes/cartao.dart';
import '../../componentes/controles.dart' show Segmentado;
import '../../tema/cores_app.dart';
import 'especialistas_ativo.dart';
import 'fechamento_ativo.dart';
import 'graficos_ativo.dart';
import 'paleta_relatorio.dart';
import 'previsoes_ativo.dart';
import 'regua_precos_widget.dart';
import 'secao_recolhivel.dart';
import 'selos_relatorio.dart';
import 'trading_ativo.dart';

class CartaoAtivo extends StatefulWidget {
  const CartaoAtivo(
    this.ativo, {
    super.key,
    required this.aoAbrirLink,
    this.mostrarTicker = true,
    this.tipoRelatorio = TipoRelatorio.abertura,
  });

  final AtivoRelatorio ativo;
  final void Function(Uri) aoAbrirLink;

  /// false quando quem abre já mostra o ticker no título (ativo_aberto.dart);
  /// os selos e a descrição continuam.
  final bool mostrarTicker;

  /// Do relatório de origem (rótulo do pré-mercado ou do after-hours).
  final TipoRelatorio tipoRelatorio;

  @override
  State<CartaoAtivo> createState() => _CartaoAtivoState();
}

class _CartaoAtivoState extends State<CartaoAtivo> {
  /// "Relatório" (false) ou "Gráficos" (true). A aba Gráficos só entra na
  /// árvore, e só busca dados, depois do primeiro toque.
  bool _graficos = false;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final a = widget.ativo;
    final (corLeitura, _) = PaletaRelatorio.coresLeitura(a.leitura);
    final esp = a.especialistas;
    final destaque = emDestaque(a);
    final trading = a.trading;
    return Cartao(
      key: Key('cartao-${a.ticker}'),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(c.raioCartao),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: destaque
                ? Border(
                    left: BorderSide(color: corLeitura, width: 5),
                    top: BorderSide(
                      color: PaletaRelatorio.verdeDestaque(context),
                      width: 2,
                    ),
                    right: BorderSide(
                      color: PaletaRelatorio.verdeDestaque(context),
                      width: 2,
                    ),
                    bottom: BorderSide(
                      color: PaletaRelatorio.verdeDestaque(context),
                      width: 2,
                    ),
                  )
                : Border(left: BorderSide(color: corLeitura, width: 5)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.mostrarTicker)
                      Text(
                        a.ticker,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    SeloLeitura(a.leitura),
                    if (esp.temDados)
                      seloConsenso(
                        consensoDe(esp),
                        key: Key('consenso-${a.ticker}'),
                      ),
                    ?seloPrevisao(
                      esp.previsaoConsenso,
                      key: Key('previsao-${a.ticker}'),
                    ),
                    if (destaque) _SeloDestaqueCartao(a.ticker),
                  ],
                ),
                if (a.descricao case final d?)
                  Text(d, style: TextStyle(color: c.textoSuave, fontSize: 13)),
                Segmentado<bool>(
                  key: Key('abas-${a.ticker}'),
                  opcoes: const [(false, 'Relatório'), (true, 'Gráficos')],
                  valor: _graficos,
                  aoMudar: (v) => setState(() => _graficos = v),
                ),
                if (_graficos)
                  GraficosAtivo(a)
                else if (trading != null)
                  ..._corpoTrading(context, a, trading)
                else
                  ..._corpoV2(context, a),
                if (trading != null) ?_recolhivelEspecialistas(context, a),
                if (!_graficos) ..._fontes(a),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Caixa azul com a explicação do ativo (a mesma nos dois layouts).
  Widget? _explicacao(BuildContext context, AtivoRelatorio a) {
    final e = a.explicacao;
    if (e == null) return null;
    return caixaRelatorio(
      key: Key('explicacao-${a.ticker}'),
      fundo: PaletaRelatorio.azulFundoDe(context),
      child: Text(
        e,
        style: TextStyle(
          color: PaletaRelatorio.azulTextoDe(context),
          fontSize: 13,
        ),
      ),
    );
  }

  /// "Pregão de hoje" e "Comparação com a manhã" do fechamento. Com
  /// [soMotivo], o pregão mostra só o motivo (o resto está no último pregão).
  List<Widget> _fechamento(AtivoRelatorio a, {bool soMotivo = false}) {
    final pregao = a.pregao, comparacao = a.comparacaoManha;
    return [
      if (pregao != null &&
          !pregao.vazio &&
          (!soMotivo || pregao.motivo != null))
        _Campo('Pregão de hoje', [
          PregaoAtivo(a.ticker, pregao, soMotivo: soMotivo),
        ]),
      if (comparacao != null)
        _Campo('Comparação com a manhã', [
          ComparacaoManhaAtivo(a.ticker, comparacao),
        ]),
    ];
  }

  /// Campo "Preço": preço, semana e mês, observação, a ação no exterior e o
  /// pré-mercado (abertura) ou after-hours (fechamento) dela.
  Widget? _precoCampo(BuildContext context, AtivoRelatorio a) {
    final c = CoresApp.de(context);
    final preco = a.preco, exterior = a.precoExterior;
    if (preco == null && exterior == null) return null;
    final estendido = widget.tipoRelatorio == TipoRelatorio.abertura
        ? 'Pré-mercado (EUA)'
        : 'After-hours (EUA)';
    return _Campo('Preço', [
      if (preco != null)
        _comVariacao(textoPreco(preco), preco.variacao, preco.direcao),
      if (preco != null &&
          (preco.variacaoSemana != null || preco.variacaoMes != null))
        Wrap(
          spacing: 12,
          runSpacing: 2,
          children: [
            if (preco.variacaoSemana case final v?)
              Text(
                'Semana: $v',
                style: TextStyle(color: c.textoSuave, fontSize: 12),
              ),
            if (preco.variacaoMes case final v?)
              Text(
                'Mês: $v',
                style: TextStyle(color: c.textoSuave, fontSize: 12),
              ),
          ],
        ),
      if (preco?.observacao case final o?)
        Text(o, style: TextStyle(color: c.textoSuave, fontSize: 12)),
      if (exterior != null)
        _comVariacao(
          textoPrecoExterior(exterior),
          exterior.variacao,
          exterior.direcao,
        ),
      if (exterior?.preMercado case final p?)
        Text(
          '$estendido: $p',
          style: TextStyle(color: c.textoSuave, fontSize: 12),
        ),
    ]);
  }

  /// "O que dizem os especialistas" e "Previsões dos analistas" do ativo;
  /// vazio quando não há nenhum dos dois.
  List<Widget> _especialistas(BuildContext context, AtivoRelatorio a) {
    final c = CoresApp.de(context);
    final esp = a.especialistas;
    final preco = a.preco;
    final aoAbrirLink = widget.aoAbrirLink;
    final placar = placarDe(esp);
    final regua = ReguaAlvos.desenhavel(esp, preco?.valor);
    return [
      if (esp.resumo != null ||
          esp.guiaLeigo != null ||
          esp.alvoMedio != null ||
          esp.itens.isNotEmpty ||
          placar.total > 0 ||
          esp.consensoTexto != null ||
          esp.fontePlacar != null ||
          esp.mudancasRecentes.isNotEmpty)
        _Campo('O que dizem os especialistas', [
          if (esp.guiaLeigo case final g?)
            GuiaAtivo(a.ticker, g)
          else if (esp.resumo case final r?)
            _texto(r),
          if (regua)
            ReguaAlvos(
              a.ticker,
              esp,
              precoAtual: preco?.valor,
              precoTexto: textoPreco(preco),
            )
          else if (esp.alvoMedio != null)
            ComparacaoAlvo(a.ticker, esp, textoPreco(preco)),
          if (placar.total > 0) _PlacarCartao(a.ticker, placar),
          if (esp.consensoTexto != null || esp.fontePlacar != null)
            Text(
              juntar([esp.consensoTexto, esp.fontePlacar]),
              style: TextStyle(color: c.textoSuave, fontSize: 12),
            ),
          for (final (n, i) in esp.itens.indexed)
            if (itemComGuia(i))
              CasaEspecialista(a.ticker, n, i, aoAbrirLink: aoAbrirLink)
            else if (_textoItem(i) case final t
                when t.isNotEmpty || i.potencial != null)
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (t.isNotEmpty)
                    LinkRelatorio(texto: t, url: i.url, aoAbrir: aoAbrirLink),
                  if (i.potencial case final p?)
                    Text(
                      p,
                      style: TextStyle(color: c.textoSuave, fontSize: 12),
                    ),
                ],
              ),
          if (esp.mudancasRecentes.isNotEmpty)
            MudancasRecentes(a.ticker, esp.mudancasRecentes),
        ]),
      if (esp.previsoes.isNotEmpty)
        _Campo('Previsões dos analistas', [
          PrevisoesAtivo(a.ticker, esp.previsoes, aoAbrirLink: aoAbrirLink),
        ]),
    ];
  }

  /// Corpo da aba Relatório sem `trading` (v1 e v2): a ordem de sempre.
  List<Widget> _corpoV2(BuildContext context, AtivoRelatorio a) {
    final preco = _precoCampo(context, a);
    return [
      ?_explicacao(context, a),
      ..._fechamento(a),
      if (a.dono case final d?) _Campo('Quem é dono', [_texto(d)]),
      ?preco,
      if (a.noticias case final n?) _Campo('Notícias', [_texto(n)]),
      ..._especialistas(context, a),
      if (a.proximosEventos.isNotEmpty)
        _Campo('Próximos eventos', [
          for (final e in a.proximosEventos) _texto(e),
        ]),
      if (a.riscos case final r?) _Campo('Riscos', [_texto(r)]),
    ];
  }

  /// Corpo da aba Relatório com `trading` (schema 3), na ordem do trader. O
  /// recolhível de especialistas vem depois, em [_recolhivelEspecialistas].
  List<Widget> _corpoTrading(
    BuildContext context,
    AtivoRelatorio a,
    Trading trading,
  ) {
    final tk = a.ticker, preco = a.preco;
    final fechamento =
        trading.ultimoPregao?.fechamento ??
        Medida(valor: preco?.valor, texto: preco?.texto);
    final i = trading.indicadores;
    final regua = montarRegua(
      preco: fechamento,
      pivos: trading.pivos,
      niveis: trading.niveisAnalistas,
      minimo52: i?.minima52s,
      maximo52: i?.maxima52s,
      distanciaMin52: i?.distanciaMin52s,
      distanciaMax52: i?.distanciaMax52s,
    );
    final precoCampo = _precoCampo(context, a);
    return [
      ResumoTraderAtivo(tk, trading),
      UltimoPregaoAtivo(tk, trading),
      if (regua != null)
        CampoTrading('Régua de preços', [ReguaPrecosWidget(tk, regua)]),
      IndicadoresAtivo(tk, trading, fechamento.valor),
      NiveisAnalistasAtivo(
        tk,
        trading.niveisAnalistas,
        aoAbrirLink: widget.aoAbrirLink,
      ),
      ResumoTecnicoAtivo(
        tk,
        trading.resumoTecnicoTerceiros,
        aoAbrirLink: widget.aoAbrirLink,
      ),
      CatalisadoresAtivo(tk, trading.catalisadoresCurtoPrazo),
      if (trading.liquidez case final l?) LiquidezAtivo(tk, l),
      ..._fechamento(a, soMotivo: trading.ultimoPregao != null),
      ?_explicacao(context, a),
      if (a.noticias case final n?) _Campo('Notícias', [_texto(n)]),
      if (a.riscos case final r?) _Campo('Riscos', [_texto(r)]),
      if (a.proximosEventos.isNotEmpty)
        _Campo('Próximos eventos', [
          for (final e in a.proximosEventos) _texto(e),
        ]),
      if (a.dono case final d?) _Campo('Quem é dono', [_texto(d)]),
      ?precoCampo,
    ];
  }

  /// Recolhível com os especialistas e as previsões do layout de trading.
  /// Fica montado (escondido) na aba Gráficos para não perder o estado.
  Widget? _recolhivelEspecialistas(BuildContext context, AtivoRelatorio a) {
    if (_especialistas(context, a).isEmpty) return null;
    return Offstage(
      key: Key('especialistas-escondido-${a.ticker}'),
      offstage: _graficos,
      child: SecaoRecolhivel(
        id: 'especialistas-${a.ticker}',
        titulo: 'Especialistas e previsões',
        embutida: true,
        construtor: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: _especialistas(context, a),
        ),
      ),
    );
  }

  List<Widget> _fontes(AtivoRelatorio a) => [
    if (a.fontes.isNotEmpty)
      _Campo('Fontes', [
        Wrap(
          spacing: 14,
          runSpacing: 2,
          children: [
            for (final f in a.fontes)
              LinkRelatorio(
                texto: f.nome,
                url: f.url,
                aoAbrir: widget.aoAbrirLink,
              ),
          ],
        ),
      ]),
  ];
}

/// A chave fica no selo, dentro deste invólucro sem chave: tickers repetidos
/// não viram chaves duplicadas entre irmãos.
class _SeloDestaqueCartao extends StatelessWidget {
  const _SeloDestaqueCartao(this.ticker);

  final String ticker;

  @override
  Widget build(BuildContext context) =>
      SeloDestaque(key: Key('selo-destaque-$ticker'));
}

class _PlacarCartao extends StatelessWidget {
  const _PlacarCartao(this.ticker, this.placar);

  final String ticker;
  final Placar placar;

  @override
  Widget build(BuildContext context) =>
      SelosPlacar(placar, key: Key('placar-$ticker'));
}

Widget _texto(String s) =>
    Text(s, style: const TextStyle(fontSize: 14, height: 1.35));

/// "BTG Pactual · venda · alvo R$ 40,00 · 11/11/2026"; partes ausentes somem.
/// Só com a URL, o texto é a própria URL.
String _textoItem(ItemEspecialista i) {
  final t = juntar([
    i.casa,
    i.recomendacao,
    if (i.precoAlvo case final p?) 'alvo $p',
    if (i.data case final d?) dataCurta(d),
  ]);
  return t.isEmpty ? i.url ?? '' : t;
}

Widget _comVariacao(String texto, String? variacao, Direcao direcao) => Wrap(
  spacing: 8,
  runSpacing: 4,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    _texto(texto),
    if (variacao != null) PilulaDirecao(variacao, direcao),
  ],
);

/// Rótulo pequeno e o conteúdo do campo embaixo.
class _Campo extends StatelessWidget {
  const _Campo(this.rotulo, this.filhos);

  final String rotulo;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(
          rotulo,
          style: TextStyle(
            color: c.textoSuave,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        ...filhos,
      ],
    );
  }
}
