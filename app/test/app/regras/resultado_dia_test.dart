import 'package:calculadoradarf/app/regras/resultado_dia.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter_test/flutter_test.dart';

var _n = 0;

Operacao _op(String data, double liquido, {bool dt = false, int? qtdDt}) {
  _n++;
  final o = Operacao(
    c: ResultadoVenda(
      dt: dt,
      compra: 0,
      venda: 0,
      taxas: 0,
      corretagem: 0,
      bruto: liquido,
      liquido: liquido,
    ),
    ticker: 'PETR4',
    tipo: 'Ação',
    data: data,
    qtd: 10,
    preco: 10,
    loteId: 'L$_n',
    vendaId: 'V$_n',
  );
  o.qtdDt = qtdDt;
  return o;
}

void main() {
  group('resumirPorDia', () {
    test('lista vazia', () {
      final r = resumirPorDia([]);
      expect(r.dias, isEmpty);
      expect(r.total, 0);
      expect(r.positivos, 0);
      expect(r.negativos, 0);
      expect(r.melhor, isNull);
      expect(r.pior, isNull);
    });

    test('um dia só: sem melhor nem pior', () {
      final r = resumirPorDia([_op('2026-10-05', 100)]);
      expect(r.dias, hasLength(1));
      expect(r.dias.single.data, '2026-10-05');
      expect(r.dias.single.liquido, 100);
      expect(r.dias.single.vendas, 1);
      expect(r.total, 100);
      expect(r.positivos, 1);
      expect(r.melhor, isNull);
      expect(r.pior, isNull);
    });

    test('vários dias fora de ordem saem em ordem de data', () {
      final r = resumirPorDia([
        _op('2026-10-26', 39.9),
        _op('2026-10-05', 222),
        _op('2026-10-08', -340),
      ]);
      expect(
        [for (final d in r.dias) d.data],
        ['2026-10-05', '2026-10-08', '2026-10-26'],
      );
      expect(r.total, closeTo(-78.1, 1e-9));
      expect(r.positivos, 2);
      expect(r.negativos, 1);
      expect(r.melhor!.data, '2026-10-05');
      expect(r.pior!.data, '2026-10-08');
    });

    test('mesma data soma e conta as vendas (parciais do mesmo lote)', () {
      final r = resumirPorDia([
        _op('2026-10-05', 100),
        _op('2026-10-06', 50),
        _op('2026-10-05', 22.5),
      ]);
      expect(r.dias, hasLength(2));
      expect(r.dias.first.liquido, 122.5);
      expect(r.dias.first.vendas, 2);
      expect(r.dias.first.ops, hasLength(2));
      expect(r.dias.last.vendas, 1);
    });

    test('dia zero não é positivo nem negativo', () {
      final r = resumirPorDia([
        _op('2026-10-05', 0),
        _op('2026-10-06', 10),
        _op('2026-10-07', -10),
      ]);
      expect(r.positivos, 1);
      expect(r.negativos, 1);
    });

    test('só positivos: pior nulo, melhor definido', () {
      final r = resumirPorDia([_op('2026-10-05', 10), _op('2026-10-06', 30)]);
      expect(r.negativos, 0);
      expect(r.pior, isNull);
      expect(r.melhor!.data, '2026-10-06');
    });

    test('só negativos: melhor nulo, pior definido', () {
      final r = resumirPorDia([_op('2026-10-05', -10), _op('2026-10-06', -30)]);
      expect(r.melhor, isNull);
      expect(r.pior!.data, '2026-10-06');
    });

    test('day trade por dt e por qtdDt', () {
      final r = resumirPorDia([
        _op('2026-10-05', 1, dt: true),
        _op('2026-10-06', 1, qtdDt: 5),
        _op('2026-10-07', 1, qtdDt: 0),
        _op('2026-10-08', 1),
        _op('2026-10-09', 1),
        _op('2026-10-09', 1, dt: true),
      ]);
      expect(
        [for (final d in r.dias) d.dayTrade],
        [true, true, false, false, true],
      );
    });

    test('total é a soma dos dias arredondados a centavos', () {
      // 3 dias de 0,004: cada um arredonda para 0,00; soma crua daria 0,012
      final r = resumirPorDia([
        _op('2026-10-05', 0.004),
        _op('2026-10-06', 0.004),
        _op('2026-10-07', 0.004),
      ]);
      expect(r.total, 0);
      // 0,125 + 0,125 no mesmo dia = 0,25; em dias distintos cada um arredonda
      final s = resumirPorDia([
        _op('2026-10-05', 10.005),
        _op('2026-10-06', 10.005),
      ]);
      expect(s.total, closeTo(s.dias[0].liquido + s.dias[1].liquido, 1e-9));
      expect((s.total * 100).round() / 100, s.total);
    });
  });
}
