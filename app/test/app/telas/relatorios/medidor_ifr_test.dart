// Medidor de IFR: número, leitura, posição do ponteiro e acessibilidade.

import 'package:calculadoradarf/app/telas/relatorios/medidor_ifr.dart';
import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/selos_trading.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/trading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apoio/montar_componente.dart';

const _celular = Size(360, 800);

Future<void> _montar(WidgetTester t, double ifr, {String? leitura}) =>
    montarComponente(
      t,
      Padding(
        padding: const EdgeInsets.all(16),
        child: MedidorIfr('PETR4', ifr, leitura: leitura),
      ),
      tamanho: _celular,
    );

double _larguraBarra(WidgetTester t) =>
    t.getSize(find.byKey(const Key('medidor-ifr-barra-PETR4'))).width;

double _xPonteiro(WidgetTester t) {
  final barra = t.getTopLeft(find.byKey(const Key('medidor-ifr-barra-PETR4')));
  return t.getCenter(find.byKey(const Key('medidor-ifr-ponteiro-PETR4'))).dx -
      barra.dx;
}

void main() {
  testWidgets('sobrevendido: número, leitura padrão e ponteiro a 27,8%', (
    t,
  ) async {
    await _montar(t, 27.8);
    expect(find.text('IFR(14): 27,8'), findsOneWidget);
    expect(find.text('Sobrevendido (abaixo de 30)'), findsOneWidget);
    expect(_xPonteiro(t), closeTo(0.278 * _larguraBarra(t), 1));
    expect(find.text('30'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('sobrecomprado e neutro', (t) async {
    await _montar(t, 74.1);
    expect(find.text('Sobrecomprado (acima de 70)'), findsOneWidget);
    await _montar(t, 50);
    expect(find.text('Neutro (entre 30 e 70)'), findsOneWidget);
    expect(find.text('IFR(14): 50,0'), findsOneWidget);
  });

  testWidgets('a leitura do JSON troca o texto padrão', (t) async {
    await _montar(t, 27.8, leitura: 'sobrevendido forte');
    expect(find.text('sobrevendido forte'), findsOneWidget);
    expect(find.text('Sobrevendido (abaixo de 30)'), findsNothing);
  });

  testWidgets('fora de 0 a 100: número real, ponteiro preso nas pontas', (
    t,
  ) async {
    await _montar(t, 150);
    expect(find.text('IFR(14): 150,0'), findsOneWidget);
    expect(_xPonteiro(t), closeTo(_larguraBarra(t), 1));
    await _montar(t, -5);
    expect(find.text('IFR(14): -5,0'), findsOneWidget);
    expect(_xPonteiro(t), closeTo(0, 1));
    expect(t.takeException(), isNull);
  });

  testWidgets('o valor usa a cor da faixa', (t) async {
    for (final (ifr, faixa) in [
      (27.8, FaixaIfr.sobrevendido),
      (50.0, FaixaIfr.neutro),
      (74.1, FaixaIfr.sobrecomprado),
    ]) {
      await _montar(t, ifr);
      final ctx = t.element(find.byType(MedidorIfr));
      final texto = t.widget<Text>(find.textContaining('IFR(14):'));
      expect(texto.style?.color, corFaixaIfr(ctx, faixa));
      expect(
        corFaixaIfr(ctx, FaixaIfr.sobrevendido),
        corLeitura(ctx, Leitura.positiva),
      );
    }
  });

  testWidgets('Semantics descreve o valor e a faixa', (t) async {
    final h = t.ensureSemantics();
    await _montar(t, 27.8);
    expect(find.bySemanticsLabel('IFR 27,8, sobrevendido'), findsOneWidget);
    await _montar(t, 74.1);
    expect(find.bySemanticsLabel('IFR 74,1, sobrecomprado'), findsOneWidget);
    await _montar(t, 50);
    expect(find.bySemanticsLabel('IFR 50,0, neutro'), findsOneWidget);
    h.dispose();
  });
}
