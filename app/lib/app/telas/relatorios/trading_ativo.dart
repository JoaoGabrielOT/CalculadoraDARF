// Blocos de trading do cartão do ativo (schema 3): resumo do trader e alertas,
// último pregão, indicadores, níveis e resumo técnico de terceiros,
// catalisadores e liquidez. Cada bloco some quando não há o que mostrar; a
// chave fica no próprio bloco.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/regua_precos.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../../nucleo/relatorios/trading.dart';
import '../../componentes/controles.dart' show Selo;
import '../../tema/cores_app.dart';
import 'medidor_ifr.dart';
import 'paleta_relatorio.dart';
import 'selos_trading.dart';

/// Rótulo pequeno e o conteúdo embaixo (o mesmo desenho do campo do cartão).
class CampoTrading extends StatelessWidget {
  const CampoTrading(this.rotulo, this.filhos, {super.key});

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

Direcao _direcaoDe(Medida? m) {
  final v = m?.valor;
  return v == null || v == 0
      ? Direcao.neutra
      : (v > 0 ? Direcao.alta : Direcao.queda);
}

/// O `resumoTrader` na caixa azul e os alertas do ativo, com o texto de cada
/// um embaixo do chip.
class ResumoTraderAtivo extends StatelessWidget {
  const ResumoTraderAtivo(this.ticker, this.trading, {super.key});

  final String ticker;
  final Trading trading;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final resumo = trading.resumoTrader;
    final alertas = trading.alertas;
    return CampoTrading('Resumo do trader', [
      Column(
        key: Key('trading-resumo-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (resumo != null)
            caixaRelatorio(
              fundo: PaletaRelatorio.azulFundoDe(context),
              child: Text(
                resumo,
                style: TextStyle(
                  color: PaletaRelatorio.azulTextoDe(context),
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
            ),
          Column(
            key: Key('trading-alertas-$ticker'),
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              if (alertas.isEmpty)
                Text(
                  'Nenhum alerta para este ativo',
                  style: TextStyle(color: c.textoSuave, fontSize: 13),
                ),
              for (final (i, a) in alertas.indexed)
                Column(
                  key: Key('trading-alerta-$ticker-$i'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ChipAlerta(codigo: a.codigo, texto: a.texto),
                    if (a.texto.isNotEmpty)
                      Text(
                        a.texto,
                        style: TextStyle(color: c.textoSuave, fontSize: 12),
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    ]);
  }
}

/// Abertura, máxima, mínima, fechamento, variação, amplitude e gap do último
/// pregão, mais volume e ATR.
class UltimoPregaoAtivo extends StatelessWidget {
  const UltimoPregaoAtivo(this.ticker, this.trading, {super.key});

  final String ticker;
  final Trading trading;

  @override
  Widget build(BuildContext context) {
    final u = trading.ultimoPregao;
    final v = trading.volume, vol = trading.volatilidade;
    final temVolume = v != null && !v.vazio;
    if ((u == null || u.vazio) && !temVolume && vol == null) {
      return const SizedBox.shrink();
    }
    final c = CoresApp.de(context);
    const valor = TextStyle(fontSize: 15, fontWeight: FontWeight.bold);
    final suave = TextStyle(color: c.textoSuave, fontSize: 12);
    Widget item(String rotulo, Widget filho) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text(rotulo, style: suave.copyWith(fontWeight: FontWeight.w700)),
        filho,
      ],
    );
    Widget preco(String rotulo, Medida? m) => m == null
        ? const SizedBox.shrink()
        : item(rotulo, Text(textoPrecoMedida(m), style: valor));
    final gap = u?.gapAbertura;
    final atr = vol?.atr14;
    final atrPct = vol?.atrPercentual?.texto;
    final atrTexto = [
      if (atr != null) 'ATR(14): ${textoPrecoMedida(atr)}',
      if (atrPct != null)
        atr != null ? '($atrPct do preço)' : 'ATR: $atrPct do preço',
    ].join(' ');
    return CampoTrading('Último pregão', [
      Column(
        key: Key('ultimo-pregao-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (u != null && !u.vazio)
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                if (u.data case final d?)
                  item('Data', Text(dataCurta(d), style: valor)),
                preco('Abertura', u.abertura),
                preco('Máxima', u.maxima),
                preco('Mínima', u.minima),
                preco('Fechamento', u.fechamento),
                if (u.variacao?.texto case final t?)
                  item('Variação', PilulaDirecao(t, _direcaoDe(u.variacao))),
                if (u.amplitude?.texto case final t?)
                  item('Amplitude', Text(t, style: valor)),
                if (gap?.texto case final t?)
                  item(
                    'Gap de abertura',
                    Selo(texto: t, cor: corDirecao(context, _direcaoDe(gap))),
                  ),
              ],
            ),
          if (temVolume)
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                if (v.dia?.texto case final t?)
                  item('Volume', Text(t, style: valor)),
                if (v.media20?.texto case final t?)
                  item('Média de 20 dias', Text(t, style: valor)),
                if (v.relacao?.texto case final t?)
                  item('Relação com a média', Text(t, style: valor)),
              ],
            ),
          if (atrTexto.isNotEmpty || vol?.texto != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                if (atrTexto.isNotEmpty)
                  Text(atrTexto, style: const TextStyle(fontSize: 13)),
                if (vol?.texto case final t?) Text(t, style: suave),
              ],
            ),
        ],
      ),
    ]);
  }
}

/// IFR, médias e a posição do preço nelas, tendência, variações e a fonte.
/// [preco] é o preço de comparação (o do último pregão, senão o do card).
class IndicadoresAtivo extends StatelessWidget {
  const IndicadoresAtivo(this.ticker, this.trading, this.preco, {super.key});

  final String ticker;
  final Trading trading;
  final double? preco;

  @override
  Widget build(BuildContext context) {
    final i = trading.indicadores, v = trading.variacoes;
    final medias = [
      ('MM9', i?.mm9),
      ('MM21', i?.mm21),
      ('MM200', i?.mm200),
    ].where((m) => m.$2 != null).toList();
    final ifr = i?.ifr14;
    final temVariacoes = v != null && !v.vazio;
    final vazio =
        ifr == null &&
        medias.isEmpty &&
        i?.precoVsMedias == null &&
        i?.tendenciaMedias == null &&
        !temVariacoes &&
        i?.fonte == null &&
        i?.dataReferencia == null;
    if (vazio) return const SizedBox.shrink();
    final c = CoresApp.de(context);
    final suave = TextStyle(color: c.textoSuave, fontSize: 12);
    Widget variacao(String rotulo, Medida? m) => m?.texto == null
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Text(rotulo, style: suave.copyWith(fontWeight: FontWeight.w700)),
              PilulaDirecao(m!.texto!, _direcaoDe(m)),
            ],
          );
    return CampoTrading('Indicadores', [
      Column(
        key: Key('indicadores-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (ifr != null) MedidorIfr(ticker, ifr, leitura: i?.ifrLeitura),
          if (medias.isNotEmpty || i?.precoVsMedias != null)
            CampoTrading('Médias', [
              for (final (rotulo, m) in medias)
                Text(
                  juntar([
                    '$rotulo ${textoPrecoMedida(m)}',
                    if (compararComMedia(preco, m?.valor) case final cmp?)
                      textoPosicaoMedia(cmp),
                  ]),
                  key: Key('media-$ticker-$rotulo'),
                  style: const TextStyle(fontSize: 14),
                ),
              if (i?.precoVsMedias case final t?) Text(t, style: suave),
            ]),
          if (i?.tendenciaMedias case final t?)
            CampoTrading('Tendência das médias', [
              Align(
                alignment: Alignment.centerLeft,
                child: seloTendencia(t, key: Key('tendencia-$ticker')),
              ),
            ]),
          if (temVariacoes)
            CampoTrading('Variações', [
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  variacao('Dia', v.dia),
                  variacao('Semana', v.semana),
                  variacao('Mês', v.mes),
                  variacao('Ano', v.ano),
                ],
              ),
            ]),
          if (i?.fonte != null || i?.dataReferencia != null)
            Text(
              juntar([
                if (i?.fonte case final f?) 'Fonte: $f',
                if (i?.dataReferencia case final d?)
                  'Referência: ${dataCurta(d)}',
              ]),
              style: suave,
            ),
        ],
      ),
    ]);
  }
}

String _rotuloNivel(TipoNivel t) => switch (t) {
  TipoNivel.suporte => 'Suporte',
  TipoNivel.resistencia => 'Resistência',
  TipoNivel.alvoTecnico => 'Alvo técnico',
  TipoNivel.stopCitado => 'Stop citado',
  TipoNivel.outro => 'Outro',
};

/// "Suporte · R$ 37,00 · XP · 28/11/2026" (o cabeçalho é o link, quando a URL
/// é segura), o texto do analista e nada mais.
class NiveisAnalistasAtivo extends StatelessWidget {
  const NiveisAnalistasAtivo(
    this.ticker,
    this.niveis, {
    super.key,
    required this.aoAbrirLink,
  });

  final String ticker;
  final List<NivelAnalista> niveis;
  final void Function(Uri) aoAbrirLink;

  @override
  Widget build(BuildContext context) {
    if (niveis.isEmpty) return const SizedBox.shrink();
    final c = CoresApp.de(context);
    return CampoTrading('Níveis dos analistas', [
      Column(
        key: Key('niveis-analistas-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          for (final (n, nivel) in niveis.indexed)
            Column(
              key: Key('nivel-analista-$ticker-$n'),
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                LinkRelatorio(
                  texto: juntar([
                    _rotuloNivel(nivel.tipo),
                    if (nivel.valor != null) textoPrecoMedida(nivel.valor),
                    nivel.fonte,
                    if (nivel.data case final d?) dataCurta(d),
                  ]),
                  url: nivel.url,
                  aoAbrir: aoAbrirLink,
                ),
                if (nivel.texto case final t?)
                  Text(t, style: TextStyle(color: c.textoSuave, fontSize: 12)),
              ],
            ),
        ],
      ),
    ]);
  }
}

/// "fonte · prazo", o resumo e o link (o cabeçalho, quando a URL é segura).
class ResumoTecnicoAtivo extends StatelessWidget {
  const ResumoTecnicoAtivo(
    this.ticker,
    this.resumos, {
    super.key,
    required this.aoAbrirLink,
  });

  final String ticker;
  final List<ResumoTecnico> resumos;
  final void Function(Uri) aoAbrirLink;

  @override
  Widget build(BuildContext context) {
    if (resumos.isEmpty) return const SizedBox.shrink();
    return CampoTrading('Resumo técnico de terceiros', [
      Column(
        key: Key('resumo-tecnico-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          for (final (n, r) in resumos.indexed)
            Column(
              key: Key('resumo-tecnico-$ticker-$n'),
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                LinkRelatorio(
                  texto: juntar([r.fonte, r.prazo]).isEmpty
                      ? (r.url ?? '')
                      : juntar([r.fonte, r.prazo]),
                  url: r.url,
                  aoAbrir: aoAbrirLink,
                ),
                if (r.resumo case final t?)
                  Text(t, style: const TextStyle(fontSize: 14)),
              ],
            ),
        ],
      ),
    ]);
  }
}

/// "data · evento", com a data em `DD/MM/AAAA` quando é ISO.
class CatalisadoresAtivo extends StatelessWidget {
  const CatalisadoresAtivo(this.ticker, this.catalisadores, {super.key});

  final String ticker;
  final List<CatalisadorCurto> catalisadores;

  @override
  Widget build(BuildContext context) {
    if (catalisadores.isEmpty) return const SizedBox.shrink();
    return CampoTrading('Catalisadores de curto prazo', [
      Column(
        key: Key('catalisadores-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          for (final c in catalisadores)
            Text(
              juntar([if (c.data case final d?) dataCurta(d), c.evento]),
              style: const TextStyle(fontSize: 14),
            ),
        ],
      ),
    ]);
  }
}

class LiquidezAtivo extends StatelessWidget {
  const LiquidezAtivo(this.ticker, this.liquidez, {super.key});

  final String ticker;
  final String liquidez;

  @override
  Widget build(BuildContext context) {
    if (liquidez.trim().isEmpty) return const SizedBox.shrink();
    return CampoTrading('Liquidez', [
      Text(
        liquidez,
        key: Key('liquidez-$ticker'),
        style: const TextStyle(fontSize: 14),
      ),
    ]);
  }
}
