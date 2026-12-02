import 'package:calculadoradarf/nucleo/relatorios/filtros_relatorio.dart';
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
}
