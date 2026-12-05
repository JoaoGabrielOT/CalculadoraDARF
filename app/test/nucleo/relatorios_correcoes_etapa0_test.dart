import 'package:calculadoradarf/nucleo/relatorios/filtros_relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/regua_precos.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/trading.dart';
import 'package:flutter_test/flutter_test.dart';

Relatorio _rel(
  List<Map<String, Object?>> ativos, {
  List<Map<String, Object?>> alertasRadar = const [],
}) => Relatorio.deJson({
  'schemaVersion': 3,
  'data': '2026-01-02',
  'ativos': ativos,
  'radarTrading': {'alertas': alertasRadar},
});

void main() {
  group('alertas do Radar unidos aos do ativo', () {
    test('alerta só no Radar aparece no card e no filtro', () {
      final r = _rel(
        [
          {'ticker': 'PETR4'},
          {'ticker': 'VALE3'},
        ],
        alertasRadar: [
          {'ticker': 'petr4', 'codigo': 2, 'texto': 'Volume alto'},
        ],
      );
      final petr = r.ativos.firstWhere((a) => a.ticker == 'PETR4');
      expect(petr.trading!.alertas.map((a) => a.codigo), [2]);
      expect(cardTradingDe(petr).alertas, 1);
      expect(cardTradingDe(petr).temTrading, isTrue);
      final f = filtrarAtivos(r.ativos, const FiltroAtivos(soComAlertas: true));
      expect(f.map((a) => a.ticker), ['PETR4']);
      expect(r.ativos.last.trading, isNull);
    });

    test('mesmo código nas duas fontes conta uma vez', () {
      final r = _rel(
        [
          {
            'ticker': 'PETR4',
            'trading': {
              'alertas': [
                {'codigo': 2, 'texto': 'Volume'},
              ],
            },
          },
        ],
        alertasRadar: [
          {'ticker': 'PETR4', 'codigo': 2, 'texto': 'Volume do Radar'},
          {'ticker': 'PETR4', 'codigo': 5, 'texto': '52 semanas'},
        ],
      );
      final a = r.ativos.single;
      expect(a.trading!.alertas.map((x) => x.codigo), [2, 5]);
      expect(a.trading!.alertas.first.texto, 'Volume');
      expect(cardTradingDe(a).alertas, 2);
    });
  });

  group('código de alerta decimal em texto', () {
    test('"3.0" vira 3', () {
      final r = _rel([
        {
          'ticker': 'PETR4',
          'trading': {
            'alertas': [
              {'codigo': '3.0', 'texto': 'Gap'},
            ],
          },
        },
      ]);
      expect(r.ativos.single.trading!.alertas.single.codigo, 3);
    });
  });

  group('ifr14', () {
    double? ifr(Object? v) =>
        IndicadoresTrading.deJson({'ifr14': v, 'fonte': 'x'})!.ifr14;

    test('número ou texto só com o número', () {
      expect(ifr(28.5), 28.5);
      expect(ifr('28,5'), 28.5);
      expect(ifr(' 28.5% '), 28.5);
    });

    test('fora de 0 a 100 ou com texto em volta vira null', () {
      expect(ifr(150), isNull);
      expect(ifr(-3), isNull);
      expect(ifr('IFR14: 28,5'), isNull);
      expect(ifr('abc'), isNull);
    });

    test('faixaIfr fora de 0 a 100 não classifica', () {
      expect(faixaIfr(150), isNull);
      expect(faixaIfr(-1), isNull);
      expect(faixaIfr(0), FaixaIfr.sobrevendido);
      expect(faixaIfr(100), FaixaIfr.sobrecomprado);
    });
  });

  group('Medida.razao', () {
    test('"25" e 25 dão o mesmo resultado', () {
      final a = Medida.razao('25')!, b = Medida.razao(25)!;
      expect((a.texto, a.valor), (b.texto, b.valor));
      expect(a.valor, isNull);
      expect(Medida.razao('2,1')!.valor, 2.1);
    });

    test('texto com número no meio não vira a razão (20 em "20 dias")', () {
      final m = Medida.razao('média de 20 dias: 1,8x');
      expect(m?.valor, isNull);
      expect(m?.texto, 'média de 20 dias: 1,8x');
    });
  });

  group('volumeRelativoDe', () {
    double? vol(Object? dia, Object? media) => volumeRelativoDe(
      Relatorio.deJson({
        'schemaVersion': 3,
        'data': '2026-01-02',
        'ativos': [
          {
            'ticker': 'A',
            'trading': {
              'volume': {'dia': dia, 'media20': media},
            },
          },
        ],
      }).ativos.single,
    );

    test('fallback só com os dois como número JSON', () {
      expect(vol(3000000, 1500000), closeTo(2, 1e-9));
      expect(vol('3.000.000', 1500000), isNull);
      expect(vol(3000000, '1.500.000'), isNull);
    });
  });

  group('textoRanking baixas', () {
    test('número positivo aparece negativo', () {
      expect(
        textoRanking(
          RankingTrading.baixas,
          const ParRanking(ticker: 'A', bruto: 2.4),
        ),
        '-2,40%',
      );
      expect(
        textoRanking(
          RankingTrading.baixas,
          const ParRanking(ticker: 'A', bruto: -2.4),
        ),
        '-2,40%',
      );
      expect(
        textoRanking(
          RankingTrading.altas,
          const ParRanking(ticker: 'A', bruto: 2.4),
        ),
        '+2,40%',
      );
    });
  });

  group('régua', () {
    const preco = Medida(texto: '38,50', valor: 38.5);

    test('só uma ponta de 52 semanas monta a escala com o preço', () {
      final r = montarRegua(preco: preco, maximo52: Medida.preco(42.0));
      expect(r, isNotNull);
      expect(r!.marcas.map((m) => m.rotulo), contains('Máx. 52s'));
      expect(r.dominioMax, greaterThan(42.0));
    });

    test('analista a 3x do preço fica fora da escala', () {
      final r = montarRegua(
        preco: preco,
        pivos: PivosTrading(s1: Medida.preco(37.0), r1: Medida.preco(40.0)),
        niveis: [
          NivelAnalista(tipo: TipoNivel.alvoTecnico, valor: Medida.preco(115.5)),
          NivelAnalista(tipo: TipoNivel.resistencia, valor: Medida.preco(41.0)),
        ],
      )!;
      expect(r.dominioMax, lessThan(50));
      expect(r.marcas.any((m) => m.tipo == TipoMarca.alvoTecnico), isFalse);
      expect(r.foraDaEscala.map((m) => m.tipo), [TipoMarca.alvoTecnico]);
      expect(r.foraDaEscala.single.valor, 115.5);
      expect(r.foraDaEscala.single.texto, 'R\$ 115,50');
    });
  });
}
