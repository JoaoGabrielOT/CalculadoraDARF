// Radar de trading do relatório (schema 3): observação, alertas por ticker em
// chips coloridos por código e os rankings em abas. Tudo o que decide ordem,
// texto e cor vem do núcleo (trading.dart) e de selos_trading.dart; aqui só se
// desenha. Tocar num ticker abre o ativo pela lista na ordem de exibição.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../../nucleo/relatorios/trading.dart';
import '../../componentes/cartao.dart';
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'paleta_relatorio.dart';
import 'selos_trading.dart';

class RadarTradingWidget extends StatefulWidget {
  const RadarTradingWidget({
    super.key,
    required this.radar,
    required this.ativos,
    required this.aoAbrir,
  });

  final RadarTrading radar;

  /// Na ordem de exibição, sem filtros: o índice vai para [aoAbrir].
  final List<AtivoRelatorio> ativos;
  final void Function(int indice) aoAbrir;

  /// A seção só aparece com algo para mostrar.
  static bool temConteudo(RadarTrading? r) => r != null && !r.vazio;

  @override
  State<RadarTradingWidget> createState() => _EstadoRadar();
}

class _EstadoRadar extends State<RadarTradingWidget> {
  RankingTrading _ranking = RankingTrading.altas;

  static const _chaves = {
    RankingTrading.altas: 'altas',
    RankingTrading.baixas: 'baixas',
    RankingTrading.volume: 'volume',
    RankingTrading.amplitude: 'amplitude',
    RankingTrading.ifr: 'ifr',
    RankingTrading.semanas52: 'semanas52',
  };

  /// Posição do ticker na lista de ativos (sem caixa); null = fora da lista.
  int? _indice(String ticker) {
    final t = ticker.toUpperCase();
    final i = widget.ativos.indexWhereTicker(t);
    return i < 0 ? null : i;
  }

  bool get _temRankings {
    final r = widget.radar;
    return [
      r.maioresAltas,
      r.maioresBaixas,
      r.maiorVolumeRelativo,
      r.maiorAmplitude,
      r.ifrSobrevendidos,
      r.ifrSobrecomprados,
      r.pertoMaxima52s,
      r.pertoMinima52s,
    ].any((l) => l.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final r = widget.radar;
    final alertas = agruparAlertas(r, widget.ativos);
    final chips = [
      for (final k in RankingTrading.values)
        ChipFiltro(
          key: Key('radar-aba-${_chaves[k]}'),
          rotulo: rotuloRanking(k),
          selecionado: k == _ranking,
          aoTocar: () => setState(() => _ranking = k),
        ),
    ];
    return Column(
      key: const Key('secao-radar-trading'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        tituloSecao('Radar de trading'),
        Cartao(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (r.observacao case final o?)
                Text(
                  o,
                  key: const Key('radar-observacao'),
                  style: TextStyle(color: c.textoSuave, fontSize: 13),
                ),
              if (alertas.isNotEmpty) ...[
                const Text(
                  'Alertas',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                Wrap(
                  key: const Key('radar-alertas'),
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in alertas)
                      _BlocoAlertas(a, _indice, widget.aoAbrir),
                  ],
                ),
              ],
              if (_temRankings) ...[
                if (expandido(context))
                  Wrap(spacing: 6, runSpacing: 6, children: chips)
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(spacing: 6, children: chips),
                  ),
                Column(
                  key: const Key('radar-rankings'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    for (final g in gruposDoRanking(r, _ranking)) ...[
                      if (gruposDoRanking(r, _ranking).length > 1)
                        Text(
                          g.titulo,
                          style: TextStyle(
                            color: c.textoSuave,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (g.itens.isEmpty)
                        Text(
                          'Nenhum ativo neste ranking',
                          style: TextStyle(color: c.textoSuave, fontSize: 13),
                        )
                      else
                        _ListaRanking(
                          aba: _chaves[_ranking]!,
                          ranking: _ranking,
                          itens: g.itens,
                          indice: _indice,
                          aoAbrir: widget.aoAbrir,
                        ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

extension on List<AtivoRelatorio> {
  int indexWhereTicker(String tickerMaiusculo) =>
      indexWhere((a) => a.ticker.toUpperCase() == tickerMaiusculo);
}

/// `codigo` no primeiro chip de cada código; `codigo-2`, `codigo-3`... nos
/// repetidos (mesmo código com textos diferentes), para a chave não duplicar.
String _sufixo(List<AlertaRadar> alertas, int n) {
  final codigo = alertas[n].codigo;
  final ordem = alertas.take(n).where((a) => a.codigo == codigo).length + 1;
  return ordem == 1 ? '$codigo' : '$codigo-$ordem';
}

/// Um ticker e os chips dos seus alertas; o bloco inteiro abre o ativo.
class _BlocoAlertas extends StatelessWidget {
  const _BlocoAlertas(this.item, this.indice, this.aoAbrir);

  final AlertasDoTicker item;
  final int? Function(String ticker) indice;
  final void Function(int) aoAbrir;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final i = indice(item.ticker);
    final VoidCallback? abrir = i == null ? null : () => aoAbrir(i);
    final conteudo = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            item.ticker,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          Flexible(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (n, a) in item.alertas.indexed)
                  ChipAlerta(
                    key: Key(
                      'radar-chip-${item.ticker}-${_sufixo(item.alertas, n)}',
                    ),
                    codigo: a.codigo,
                    texto: a.texto,
                    aoTocar: abrir,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return Container(
      key: Key('radar-alertas-${item.ticker}'),
      decoration: BoxDecoration(
        border: Border.all(color: c.linha),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: abrir == null
            ? conteudo
            : InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: abrir,
                child: conteudo,
              ),
      ),
    );
  }
}

/// Linhas `n. TICKER valor` de um grupo; a chave de cada linha só vai no
/// primeiro ticker repetido.
class _ListaRanking extends StatelessWidget {
  const _ListaRanking({
    required this.aba,
    required this.ranking,
    required this.itens,
    required this.indice,
    required this.aoAbrir,
  });

  final String aba;
  final RankingTrading ranking;
  final List<ParRanking> itens;
  final int? Function(String ticker) indice;
  final void Function(int) aoAbrir;

  @override
  Widget build(BuildContext context) {
    final vistos = <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, p) in itens.indexed)
          _Linha(
            chave: vistos.add(p.ticker)
                ? Key('radar-item-$aba-${p.ticker}')
                : null,
            n: n + 1,
            par: p,
            ranking: ranking,
            indice: indice(p.ticker),
            aoAbrir: aoAbrir,
          ),
      ],
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.chave,
    required this.n,
    required this.par,
    required this.ranking,
    required this.indice,
    required this.aoAbrir,
  });

  final Key? chave;
  final int n;
  final ParRanking par;
  final RankingTrading ranking;
  final int? indice;
  final void Function(int) aoAbrir;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final valor = textoRanking(ranking, par);
    final cor = switch (ranking) {
      RankingTrading.altas => corLeitura(context, Leitura.positiva),
      RankingTrading.baixas => corLeitura(context, Leitura.negativa),
      _ => null,
    };
    final i = indice;
    final linha = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$n.',
              style: TextStyle(color: c.textoSuave, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              par.ticker,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            valor,
            style: TextStyle(
              color: cor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      key: chave,
      button: i != null,
      label: '$n, ${par.ticker}, $valor',
      excludeSemantics: true,
      onTap: i == null ? null : () => aoAbrir(i),
      child: i == null ? linha : InkWell(onTap: () => aoAbrir(i), child: linha),
    );
  }
}
