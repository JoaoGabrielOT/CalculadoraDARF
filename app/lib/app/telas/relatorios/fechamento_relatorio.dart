// Blocos do fechamento na vista: "Placar do Radar" (uma barra por ticker,
// proporcional à variação), as maiores altas e baixas do Ibovespa (lado a
// lado no PC) e "Depois do fechamento". A ordem é a do JSON.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../componentes/cartao.dart';
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'paleta_relatorio.dart';

/// "▲ +3,10%" na cor da direção; sem variação, "—".
class _Variacao extends StatelessWidget {
  const _Variacao(this.v, {this.alinhamento = TextAlign.start});

  final VariacaoTicker v;
  final TextAlign alinhamento;

  @override
  Widget build(BuildContext context) => Text(
    v.variacao == null ? '—' : textoVariacao(v.variacao!, v.direcao),
    textAlign: alinhamento,
    style: TextStyle(
      color: corDirecao(context, v.direcao),
      fontSize: 13,
      fontWeight: FontWeight.w700,
    ),
  );
}

Widget _ticker(String s) => Text(
  s,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
);

class PlacarRadar extends StatelessWidget {
  const PlacarRadar(this.itens, {super.key});

  final List<VariacaoTicker> itens;

  @override
  Widget build(BuildContext context) {
    // A maior variação em módulo dá a barra cheia.
    var maior = 0.0;
    for (final v in itens) {
      final p = v.percentual?.abs();
      if (p != null && p > maior) maior = p;
    }
    return Column(
      key: const Key('secao-placar-radar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        tituloSecao('Placar do Radar'),
        Cartao(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [for (final v in itens) _LinhaPlacar(v, maior)],
          ),
        ),
      ],
    );
  }
}

/// A chave fica na barra, dentro deste invólucro sem chave: tickers repetidos
/// não viram chaves duplicadas entre irmãos.
class _LinhaPlacar extends StatelessWidget {
  const _LinhaPlacar(this.v, this.maior);

  final VariacaoTicker v;
  final double maior;

  @override
  Widget build(BuildContext context) {
    final p = v.percentual;
    return Row(
      spacing: 8,
      children: [
        SizedBox(width: 64, child: _ticker(v.ticker)),
        Expanded(
          child: p == null
              ? const SizedBox.shrink()
              : ExcludeSemantics(
                  child: LayoutBuilder(
                    builder: (context, caixa) {
                      final fracao = maior == 0 ? 0.0 : p.abs() / maior;
                      final largura = fracao * caixa.maxWidth;
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          // Variação zero: um traço, para a linha não sumir.
                          width: largura < 3 ? 3 : largura,
                          height: 14,
                          child: DecoratedBox(
                            key: Key('barra-${v.ticker}'),
                            decoration: BoxDecoration(
                              color: corDirecao(context, v.direcao),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
        SizedBox(width: 80, child: _Variacao(v, alinhamento: TextAlign.end)),
      ],
    );
  }
}

class IbovespaFechamento extends StatelessWidget {
  const IbovespaFechamento({
    super.key,
    required this.altas,
    required this.baixas,
  });

  final List<VariacaoTicker> altas;
  final List<VariacaoTicker> baixas;

  @override
  Widget build(BuildContext context) {
    final listas = [
      if (altas.isNotEmpty)
        _ListaIbovespa(
          'Maiores altas do Ibovespa',
          altas,
          key: const Key('ibovespa-altas'),
        ),
      if (baixas.isNotEmpty)
        _ListaIbovespa(
          'Maiores baixas do Ibovespa',
          baixas,
          key: const Key('ibovespa-baixas'),
        ),
    ];
    return KeyedSubtree(
      key: const Key('secao-ibovespa'),
      child: expandido(context)
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [for (final l in listas) Expanded(child: l)],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: listas,
            ),
    );
  }
}

class _ListaIbovespa extends StatelessWidget {
  const _ListaIbovespa(this.titulo, this.itens, {super.key});

  final String titulo;
  final List<VariacaoTicker> itens;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        tituloSecao(titulo),
        Cartao(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, v) in itens.indexed)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(top: BorderSide(color: c.linha)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(child: _ticker(v.ticker)),
                        _Variacao(v),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class AposFechamento extends StatelessWidget {
  const AposFechamento(this.textos, {super.key});

  final List<String> textos;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('secao-apos-fechamento'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      tituloSecao('Depois do fechamento'),
      Cartao(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            for (final s in textos)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  const Text('•', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Text(
                      s,
                      style: const TextStyle(fontSize: 14, height: 1.35),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}
