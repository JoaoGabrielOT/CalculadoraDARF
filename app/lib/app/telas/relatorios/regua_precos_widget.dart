// Régua de preços do ativo: barra horizontal com o preço, os pivôs (abaixo),
// os níveis de analistas (acima) e as pontas de 52 semanas. A posição e o
// texto vêm prontos de `montarRegua`; aqui só se desenha e se redistribuem
// os marcadores em linhas conforme a largura real do rótulo.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/regua_precos.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../../nucleo/relatorios/trading.dart';
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'paleta_relatorio.dart';
import 'selos_trading.dart';

const legendaRegua =
    'Níveis de referência calculados por fórmula ou citados por analistas; '
    'não são sinais de compra ou venda.';

/// Linha de marcadores abaixo da barra (rótulo de até duas linhas) e acima
/// (mais a fonte do analista).
const double _alturaAbaixo = 28;
const double _alturaAcima = 40;
const double _alturaPreco = 22;
const double _alturaBarra = 8;

/// Rótulo do marcador (`Pivô`) sem espaços, para a chave.
String _semEspacos(String s) => s.replaceAll(' ', '');

/// Nome da marca para as chaves: o rótulo sem espaços; nas repetidas (dois
/// níveis do mesmo tipo) ganha `-2`, `-3`... e a chave não duplica.
String _nomeUnico(List<MarcaRegua> marcas, int n) {
  final nome = _semEspacos(marcas[n].rotulo);
  final ordem =
      marcas.take(n).where((m) => _semEspacos(m.rotulo) == nome).length + 1;
  return ordem == 1 ? nome : '$nome-$ordem';
}

Color _corMarca(BuildContext context, CoresApp c, MarcaRegua m) =>
    switch (m.tipo) {
      TipoMarca.s1 || TipoMarca.s2 => corLeitura(context, Leitura.positiva),
      TipoMarca.r1 || TipoMarca.r2 => corLeitura(context, Leitura.negativa),
      TipoMarca.pivo || TipoMarca.preco => c.texto,
      TipoMarca.minimo52 || TipoMarca.maximo52 => c.textoSuave,
      TipoMarca.suporte => corDoTom(context, TomAlerta.verde),
      TipoMarca.resistencia => corDoTom(context, TomAlerta.vermelho),
      TipoMarca.alvoTecnico => corDoTom(context, TomAlerta.azul),
      TipoMarca.stopCitado => corDoTom(context, TomAlerta.ambar),
      TipoMarca.outro => corDoTom(context, TomAlerta.cinza),
    };

/// `Fora da escala: Alvo técnico R$ 25,00 (XP) · ...`.
String _textoForaDaEscala(List<MarcaRegua> marcas) {
  final itens = [
    for (final m in marcas)
      '${m.rotulo} ${m.texto}${m.fonte == null ? '' : ' (${m.fonte})'}',
  ];
  return 'Fora da escala: ${itens.join(' · ')}';
}

/// Esquerda do rótulo de [largura] centrado em [x], preso à barra.
double _esquerda(double x, double largura, double barra) =>
    (x - largura / 2).clamp(0.0, (barra - largura).clamp(0.0, barra));

/// Redistribui os marcadores de cada lado em linhas, na ordem de posição: cada
/// um vai para a primeira linha cujo último rótulo termina antes do dele
/// (as posições já presas à barra). `montarRegua` usa uma fração fixa da
/// largura; aqui vale a largura real do rótulo.
Map<MarcaRegua, int> _reatribuir(
  List<MarcaRegua> marcas,
  double largura,
  double barra,
) {
  final linhas = <MarcaRegua, int>{};
  for (final lado in [LadoMarca.abaixo, LadoMarca.acima]) {
    final fins = <double>[];
    for (final m in marcas.where((m) => m.lado == lado)) {
      final e = _esquerda(m.posicao * barra, largura, barra);
      var i = fins.indexWhere((f) => f <= e + 1e-9);
      if (i < 0) {
        fins.add(e + largura);
        i = fins.length - 1;
      } else {
        fins[i] = e + largura;
      }
      linhas[m] = i;
    }
  }
  return linhas;
}

class ReguaPrecosWidget extends StatelessWidget {
  const ReguaPrecosWidget(this.ticker, this.regua, {super.key});

  final String ticker;
  final ReguaPrecos regua;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final r = regua;
    final largura = expandido(context) ? 76.0 : 64.0;
    return Column(
      key: Key('regua-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Semantics(
          label: r.descricao,
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              LayoutBuilder(
                builder: (context, caixa) {
                  final barra = caixa.maxWidth;
                  final linhas = _reatribuir(r.marcas, largura, barra);
                  final nAcima = _contar(r.marcas, linhas, LadoMarca.acima);
                  final nAbaixo = _contar(r.marcas, linhas, LadoMarca.abaixo);
                  return _Desenho(
                    ticker: ticker,
                    regua: r,
                    barra: barra,
                    larguraRotulo: largura,
                    linhas: linhas,
                    nAcima: nAcima,
                    nAbaixo: nAbaixo,
                  );
                },
              ),
              if (r.minimo52 != null || r.maximo52 != null) _Pontas(ticker, r),
            ],
          ),
        ),
        if (r.foraDaEscala.isNotEmpty)
          Text(
            _textoForaDaEscala(r.foraDaEscala),
            key: Key('regua-fora-$ticker'),
            style: TextStyle(color: c.textoSuave, fontSize: 11),
          ),
        Text(
          legendaRegua,
          key: Key('regua-legenda-$ticker'),
          style: TextStyle(color: c.textoSuave, fontSize: 12),
        ),
      ],
    );
  }
}

int _contar(
  List<MarcaRegua> marcas,
  Map<MarcaRegua, int> linhas,
  LadoMarca lado,
) {
  var n = 0;
  for (final m in marcas) {
    if (m.lado == lado && linhas[m]! + 1 > n) n = linhas[m]! + 1;
  }
  return n;
}

class _Desenho extends StatelessWidget {
  const _Desenho({
    required this.ticker,
    required this.regua,
    required this.barra,
    required this.larguraRotulo,
    required this.linhas,
    required this.nAcima,
    required this.nAbaixo,
  });

  final String ticker;
  final ReguaPrecos regua;
  final double barra;
  final double larguraRotulo;
  final Map<MarcaRegua, int> linhas;
  final int nAcima, nAbaixo;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final acimaH = nAcima * _alturaAcima;
    final yPreco = acimaH;
    final yBarra = yPreco + _alturaPreco + 4;
    final yAbaixo = yBarra + _alturaBarra + 6;
    final altura = yAbaixo + nAbaixo * _alturaAbaixo;
    final p = regua.preco;
    final s1 = regua.marcas.where((m) => m.tipo == TipoMarca.s1).firstOrNull;
    final r1 = regua.marcas.where((m) => m.tipo == TipoMarca.r1).firstOrNull;
    final precoLargura = (larguraRotulo + 40).clamp(0.0, barra);
    final xPreco = p.posicao * barra;
    return SizedBox(
      key: Key('regua-desenho-$ticker'),
      height: altura,
      width: barra,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            key: Key('regua-barra-$ticker'),
            left: 0,
            top: yBarra,
            width: barra,
            height: _alturaBarra,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.linha,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          if (s1 != null && r1 != null)
            Positioned(
              left: s1.posicao * barra,
              top: yBarra,
              width: (r1.posicao - s1.posicao) * barra,
              height: _alturaBarra,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.textoSuave.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          for (final (n, m) in regua.marcas.indexed)
            if (m.lado != LadoMarca.preco)
              ..._marcador(
                context,
                c,
                m,
                _nomeUnico(regua.marcas, n),
                yBarra,
                yAbaixo,
                acimaH,
              ),
          // O preço: linha de 2 px e o rótulo acima da barra.
          Positioned(
            key: Key('regua-ponto-$ticker-${_semEspacos(p.rotulo)}'),
            left: xPreco - 1,
            top: yPreco + _alturaPreco - 4,
            width: 2,
            height: _alturaBarra + 8,
            child: ColoredBox(color: c.texto),
          ),
          Positioned(
            key: Key('regua-marca-$ticker-${_semEspacos(p.rotulo)}'),
            left: _esquerda(xPreco, precoLargura, barra),
            top: yPreco,
            width: precoLargura,
            height: _alturaPreco - 4,
            child: Text(
              '${p.rotulo} ${p.texto}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.texto,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _marcador(
    BuildContext context,
    CoresApp c,
    MarcaRegua m,
    String nome,
    double yBarra,
    double yAbaixo,
    double acimaH,
  ) {
    final cor = _corMarca(context, c, m);
    final x = m.posicao * barra;
    final linha = linhas[m]!;
    final acima = m.lado == LadoMarca.acima;
    final alturaLinha = acima ? _alturaAcima : _alturaAbaixo;
    final yRotulo = acima
        ? acimaH - (linha + 1) * alturaLinha
        : yAbaixo + linha * alturaLinha;
    final suave = TextStyle(color: c.textoSuave, fontSize: 10);
    // Ligação fina do ponto da barra até o rótulo.
    final yLigaIni = acima ? yRotulo + alturaLinha : yBarra + _alturaBarra;
    final yLigaFim = acima ? yBarra : yRotulo;
    return [
      if (yLigaFim > yLigaIni)
        Positioned(
          left: x - 0.5,
          top: yLigaIni,
          width: 1,
          height: yLigaFim - yLigaIni,
          child: ColoredBox(color: cor.withValues(alpha: 0.4)),
        ),
      Positioned(
        key: Key('regua-ponto-$ticker-$nome'),
        left: x - 4,
        top: yBarra,
        width: 8,
        height: _alturaBarra,
        child: DecoratedBox(
          decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
        ),
      ),
      Positioned(
        key: Key('regua-marca-$ticker-$nome'),
        left: _esquerda(x, larguraRotulo, barra),
        top: yRotulo,
        width: larguraRotulo,
        height: alturaLinha,
        child: Column(
          mainAxisAlignment: acima
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            Text(
              '${m.rotulo} ${m.texto}',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cor, fontSize: 11, height: 1.1),
            ),
            if (m.fonte case final f?)
              Text(
                f,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: suave,
              ),
          ],
        ),
      ),
    ];
  }
}

/// As duas pontas da barra: mínima à esquerda, máxima à direita, cada uma
/// com a distância do preço quando existe.
class _Pontas extends StatelessWidget {
  const _Pontas(this.ticker, this.regua);

  final String ticker;
  final ReguaPrecos regua;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    Widget ponta(String rotulo, Medida? m, Medida? distancia, bool direita) {
      if (m == null) return const SizedBox.shrink();
      final alinha = direita
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start;
      return Column(
        crossAxisAlignment: alinha,
        children: [
          Text(
            '$rotulo ${textoPrecoMedida(m)}',
            textAlign: direita ? TextAlign.right : TextAlign.left,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          if (distancia?.texto case final d?)
            Text(
              d,
              textAlign: direita ? TextAlign.right : TextAlign.left,
              style: TextStyle(color: c.textoSuave, fontSize: 11),
            ),
        ],
      );
    }

    return Row(
      key: Key('regua-pontas-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          child: ponta('Mín. 52s', regua.minimo52, regua.distanciaMin52, false),
        ),
        Expanded(
          child: ponta('Máx. 52s', regua.maximo52, regua.distanciaMax52, true),
        ),
      ],
    );
  }
}
