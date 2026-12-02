import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/trading.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio/fixture_relatorio.dart';

Relatorio _r() => Relatorio.deJson(fixtureAberturaV3());

List<String> _tk(Iterable<AtivoRelatorio> l) => [for (final a in l) a.ticker];

AtivoRelatorio _ativo(String ticker) =>
    _r().ativos.firstWhere((a) => a.ticker == ticker);

ParRanking _par(RadarTrading radar, RankingTrading r, String ticker) =>
    gruposDoRanking(
      radar,
      r,
    ).expand((g) => g.itens).firstWhere((p) => p.ticker == ticker);

void main() {
  group('ordenarAtivos', () {
    final ativos = _r().ativos;

    void confere(OrdemAtivos o, List<String> normal, List<String> invertido) {
      expect(_tk(ordenarAtivos(ativos, o)), normal, reason: o.name);
      expect(
        _tk(ordenarAtivos(ativos, o, invertido: true)),
        invertido,
        reason: '${o.name} invertido',
      );
    }

    test('posição no Radar', () {
      confere(
        OrdemAtivos.radar,
        ['PETR4', 'VALE3', 'ITUB4', 'WEGE3', 'T1TW34', 'RURA11', 'MGLU3'],
        ['MGLU3', 'RURA11', 'T1TW34', 'WEGE3', 'ITUB4', 'VALE3', 'PETR4'],
      );
    });

    test('variação', () {
      confere(
        OrdemAtivos.variacao,
        ['MGLU3', 'T1TW34', 'PETR4', 'ITUB4', 'WEGE3', 'RURA11', 'VALE3'],
        ['VALE3', 'RURA11', 'WEGE3', 'ITUB4', 'PETR4', 'T1TW34', 'MGLU3'],
      );
    });

    test('volume relativo', () {
      confere(
        OrdemAtivos.volumeRelativo,
        ['PETR4', 'T1TW34', 'WEGE3', 'VALE3', 'RURA11', 'ITUB4', 'MGLU3'],
        ['RURA11', 'VALE3', 'WEGE3', 'T1TW34', 'PETR4', 'ITUB4', 'MGLU3'],
      );
    });

    test('IFR', () {
      confere(
        OrdemAtivos.ifr,
        ['PETR4', 'RURA11', 'WEGE3', 'ITUB4', 'T1TW34', 'VALE3', 'MGLU3'],
        ['VALE3', 'T1TW34', 'ITUB4', 'WEGE3', 'RURA11', 'PETR4', 'MGLU3'],
      );
    });

    test('lista vazia e entrada intacta', () {
      expect(ordenarAtivos(const [], OrdemAtivos.ifr), isEmpty);
      final antes = _tk(ativos);
      ordenarAtivos(ativos, OrdemAtivos.variacao, invertido: true);
      expect(_tk(ativos), antes);
    });

    test('rótulos', () {
      expect([for (final o in OrdemAtivos.values) rotuloOrdem(o)], [
        'Posição no Radar',
        'Variação',
        'Volume relativo',
        'IFR',
      ]);
    });

    test('funções de apoio', () {
      expect(variacaoDiaDe(_ativo('MGLU3')), 5.1);
      expect(variacaoDiaDe(_ativo('PETR4')), 1.2);
      expect(volumeRelativoDe(_ativo('T1TW34')), closeTo(1.6, 1e-9));
      expect(volumeRelativoDe(_ativo('ITUB4')), isNull);
      expect(ifrDe(_ativo('ITUB4')), 55.2);
      expect(ifrDe(_ativo('MGLU3')), isNull);
    });
  });

  group('cardTradingDe', () {
    test('PETR4', () {
      final c = cardTradingDe(_ativo('PETR4'));
      expect(c.fechamento, 'R\$ 38,50');
      expect(c.variacao, '+1,20%');
      expect(c.direcao, Direcao.alta);
      expect(c.tendencia, TendenciaMedias.alta);
      expect(c.ifr, 27.8);
      expect(c.faixaIfr, FaixaIfr.sobrevendido);
      expect(c.alertas, 2);
      expect(c.temTrading, isTrue);
    });

    test('VALE3, WEGE3 e ITUB4', () {
      final v = cardTradingDe(_ativo('VALE3'));
      expect(v.variacao, '−2,40%');
      expect(v.direcao, Direcao.queda);
      expect(v.faixaIfr, FaixaIfr.sobrecomprado);
      expect(v.alertas, 1);
      final w = cardTradingDe(_ativo('WEGE3'));
      expect(w.direcao, Direcao.neutra);
      expect(w.faixaIfr, FaixaIfr.neutro);
      expect(w.alertas, 0);
      final i = cardTradingDe(_ativo('ITUB4'));
      expect(i.ifr, 55.2);
      expect(i.fechamento, 'R\$ 32,10');
    });

    test('MGLU3 sem trading', () {
      final a = _ativo('MGLU3');
      final c = cardTradingDe(a);
      expect(c.temTrading, isFalse);
      expect(c.fechamento, a.preco!.texto);
      expect(c.variacao, '+5,10%');
      expect(c.direcao, Direcao.alta);
      expect(c.ifr, isNull);
      expect(c.tendencia, isNull);
      expect(c.alertas, 0);
    });
  });

  test('faixaIfr e posicaoIfr', () {
    expect(faixaIfr(29.99), FaixaIfr.sobrevendido);
    expect(faixaIfr(30), FaixaIfr.neutro);
    expect(faixaIfr(70), FaixaIfr.neutro);
    expect(faixaIfr(70.01), FaixaIfr.sobrecomprado);
    expect(faixaIfr(null), isNull);
    expect(posicaoIfr(-5), 0);
    expect(posicaoIfr(150), 1);
    expect(posicaoIfr(27.8), 0.278);
    expect(textoFaixaIfr(FaixaIfr.sobrevendido), 'Sobrevendido (abaixo de 30)');
    expect(textoFaixaIfr(FaixaIfr.neutro), 'Neutro (entre 30 e 70)');
    expect(
      textoFaixaIfr(FaixaIfr.sobrecomprado),
      'Sobrecomprado (acima de 70)',
    );
  });

  test('agruparAlertas', () {
    final r = _r();
    final g = agruparAlertas(r.radarTrading!, r.ativos);
    expect(g.map((e) => e.ticker), ['PETR4', 'VALE3', 'T1TW34', 'ZZZZ3']);
    expect(g[0].alertas.map((a) => a.codigo), [1, 2]);
    expect(g[1].alertas.map((a) => a.codigo), [1]);
    expect(g[2].alertas.map((a) => a.codigo), [3]);
    expect(g[3].alertas.map((a) => a.codigo), [3]);
  });

  group('rankings', () {
    final radar = _r().radarTrading!;

    test('títulos dos grupos', () {
      List<String> titulos(RankingTrading k) => [
        for (final g in gruposDoRanking(radar, k)) g.titulo,
      ];
      expect(titulos(RankingTrading.altas), ['Maiores altas']);
      expect(titulos(RankingTrading.baixas), ['Maiores baixas']);
      expect(titulos(RankingTrading.volume), ['Maior volume relativo']);
      expect(titulos(RankingTrading.amplitude), ['Maior amplitude']);
      expect(titulos(RankingTrading.ifr), [
        'Sobrevendidos (IFR abaixo de 30)',
        'Sobrecomprados (IFR acima de 70)',
      ]);
      expect(titulos(RankingTrading.semanas52), [
        'Perto da máxima de 52 semanas',
        'Perto da mínima de 52 semanas',
      ]);
      expect(
        gruposDoRanking(radar, RankingTrading.altas).single.itens,
        radar.maioresAltas,
      );
      expect(
        gruposDoRanking(radar, RankingTrading.semanas52).last.itens,
        isEmpty,
      );
    });

    test('rótulos', () {
      expect([for (final k in RankingTrading.values) rotuloRanking(k)], [
        'Altas',
        'Baixas',
        'Volume',
        'Amplitude',
        'IFR',
        '52 semanas',
      ]);
    });

    test('texto do valor', () {
      String t(RankingTrading k, String tk) =>
          textoRanking(k, _par(radar, k, tk));
      expect(t(RankingTrading.altas, 'T1TW34'), '+3,50%');
      expect(t(RankingTrading.altas, 'ITUB4'), '+0,40%');
      expect(t(RankingTrading.baixas, 'VALE3'), '−2,40%');
      expect(t(RankingTrading.volume, 'PETR4'), '2,1×');
      expect(t(RankingTrading.amplitude, 'PETR4'), '2,60%');
      expect(t(RankingTrading.ifr, 'PETR4'), '27,8');
      expect(t(RankingTrading.semanas52, 'WEGE3'), '1,2%');
      expect(textoRanking(RankingTrading.altas, const ParRanking(ticker: 'X')), '—');
    });
  });

  test('tomDoAlerta e rotuloAlerta', () {
    const tons = [
      TomAlerta.cinza,
      TomAlerta.ambar,
      TomAlerta.azul,
      TomAlerta.roxo,
      TomAlerta.cinza,
      TomAlerta.verde,
      TomAlerta.ciano,
      TomAlerta.vermelho,
      TomAlerta.azul,
      TomAlerta.roxo,
    ];
    const rotulos = [
      'Alerta',
      'IFR',
      'Volume',
      'Gap',
      'Variação',
      '52 semanas',
      'Média',
      'Nível',
      'Evento',
      'BDR',
    ];
    for (var c = 0; c <= 9; c++) {
      expect(tomDoAlerta(c), tons[c], reason: 'tom $c');
      expect(rotuloAlerta(c), rotulos[c], reason: 'rótulo $c');
    }
    expect(tomDoAlerta(12), TomAlerta.cinza);
    expect(rotuloAlerta(12), 'Alerta');
  });

  test('textoPrecoMedida', () {
    expect(textoPrecoMedida(const Medida(texto: '38,50')), 'R\$ 38,50');
    expect(textoPrecoMedida(const Medida(texto: 'R\$ 41,00')), 'R\$ 41,00');
    expect(textoPrecoMedida(const Medida(texto: '−1,5')), 'R\$ −1,5');
    expect(textoPrecoMedida(const Medida(texto: '+1,5')), 'R\$ +1,5');
    expect(textoPrecoMedida(const Medida(texto: 'US\$ 10')), 'US\$ 10');
    expect(textoPrecoMedida(null), '—');
    expect(textoPrecoMedida(const Medida(valor: 3)), '—');
  });
}
