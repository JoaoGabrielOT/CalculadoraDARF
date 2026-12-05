// Régua de preços: marcadores, posições, legenda, linhas sem sobreposição e
// 360 px sem overflow. A régua vem de `montarRegua` sobre as fixtures v3.

import 'package:calculadoradarf/app/telas/relatorios/regua_precos_widget.dart';
import 'package:calculadoradarf/nucleo/relatorios/regua_precos.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _celular = Size(360, 900);
const _pc = Size(1366, 900);

ReguaPrecos? _reguaDe(AtivoRelatorio a, {PivosTrading? pivos}) {
  final t = a.trading!;
  final i = t.indicadores;
  return montarRegua(
    preco: t.ultimoPregao?.fechamento ?? Medida(valor: a.preco?.valor),
    pivos: pivos ?? t.pivos,
    niveis: t.niveisAnalistas,
    minimo52: i?.minima52s,
    maximo52: i?.maxima52s,
    distanciaMin52: i?.distanciaMin52s,
    distanciaMax52: i?.distanciaMax52s,
  );
}

AtivoRelatorio _ativo(String ticker) =>
    Relatorio.deJson(fixtureAberturaV3()).ativos
        .firstWhere((a) => a.ticker == ticker);

Future<void> _montar(
  WidgetTester t,
  ReguaPrecos r, {
  Size tamanho = _celular,
  String ticker = 'PETR4',
}) => montarComponente(
  t,
  SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: ReguaPrecosWidget(ticker, r),
    ),
  ),
  tamanho: tamanho,
);

Rect _barra(WidgetTester t, [String tk = 'PETR4']) =>
    t.getRect(find.byKey(Key('regua-barra-$tk')));

double _xDoPonto(WidgetTester t, String nome, [String tk = 'PETR4']) =>
    t.getCenter(find.byKey(Key('regua-ponto-$tk-$nome'))).dx -
    _barra(t, tk).left;

void main() {
  testWidgets('PETR4 (pivôs completos): marcadores, pontas e legenda', (
    t,
  ) async {
    final r = _reguaDe(_ativo('PETR4'))!;
    await _montar(t, r);
    for (final s in [
      'S2 R\$ 36,00',
      'S1 R\$ 37,20',
      'Pivô R\$ 38,00',
      'R1 R\$ 38,80',
      'R2 R\$ 40,00',
      'Preço R\$ 38,50',
      'Suporte R\$ 37,00',
      'Resistência R\$ 41,00',
      'Mín. 52s R\$ 28,00',
      'Máx. 52s R\$ 42,00',
      legendaRegua,
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.byKey(const Key('regua-PETR4')), findsOneWidget);
    expect(find.byKey(const Key('regua-legenda-PETR4')), findsOneWidget);
    expect(find.byKey(const Key('regua-pontas-PETR4')), findsOneWidget);
    // A fonte do analista aparece no marcador dele.
    expect(find.text('XP'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('posições: preço no meio, S2 em 0,0689 da barra', (t) async {
    final r = _reguaDe(_ativo('PETR4'))!;
    await _montar(t, r);
    final largura = _barra(t).width;
    expect(_xDoPonto(t, 'Preço'), closeTo(largura * 0.5, 1));
    expect(_xDoPonto(t, 'S2'), closeTo(largura * 0.0689655, 1));
    expect(_xDoPonto(t, 'Resistência'), closeTo(largura * 0.9310345, 1));
  });

  testWidgets('VALE3 (sem pivôs): sem S1, com Suporte, Resistência e legenda', (
    t,
  ) async {
    final r = _reguaDe(_ativo('VALE3'))!;
    await _montar(t, r, ticker: 'VALE3');
    expect(find.byKey(const Key('regua-marca-VALE3-S1')), findsNothing);
    expect(find.byKey(const Key('regua-marca-VALE3-Suporte')), findsOneWidget);
    expect(
      find.byKey(const Key('regua-marca-VALE3-Resistência')),
      findsOneWidget,
    );
    expect(find.text(legendaRegua), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Semantics do conjunto é a descrição da régua', (t) async {
    final h = t.ensureSemantics();
    final r = _reguaDe(_ativo('PETR4'))!;
    await _montar(t, r);
    expect(
      find.bySemanticsLabel(
        'Preço R\$ 38,50, entre Pivô R\$ 38,00 e R1 R\$ 38,80',
      ),
      findsOneWidget,
    );
    h.dispose();
  });

  for (final (nome, tam) in [('celular', _celular), ('PC', _pc)]) {
    testWidgets('marcadores colados em $nome: linhas sem sobreposição', (
      t,
    ) async {
      final r = montarRegua(
        preco: const Medida(texto: '38,50', valor: 38.5),
        pivos: const PivosTrading(
          pivo: Medida(texto: '38,00', valor: 38.0),
          r1: Medida(texto: '38,05', valor: 38.05),
          r2: Medida(texto: '38,10', valor: 38.1),
        ),
        niveis: const [
          NivelAnalista(
            fonte: 'XP',
            tipo: TipoNivel.suporte,
            valor: Medida(texto: '37,00', valor: 37),
          ),
          NivelAnalista(
            tipo: TipoNivel.resistencia,
            valor: Medida(texto: '37,05', valor: 37.05),
          ),
        ],
      )!;
      await _montar(t, r, tamanho: tam);
      expect(t.takeException(), isNull);
      final chaves = ['Pivô', 'R1', 'R2', 'Suporte', 'Resistência'];
      final rects = {
        for (final k in chaves)
          k: t.getRect(find.byKey(Key('regua-marca-PETR4-$k'))),
      };
      for (final a in chaves) {
        for (final b in chaves) {
          if (a.compareTo(b) >= 0) continue;
          expect(
            rects[a]!.overlaps(rects[b]!),
            isFalse,
            reason: '$a x $b: ${rects[a]} ${rects[b]}',
          );
        }
      }
      // No celular, os três de baixo colados ficam em linhas (y) diferentes.
      if (tam == _celular) {
        expect(
          {rects['Pivô']!.top, rects['R1']!.top, rects['R2']!.top}.length,
          3,
        );
      }
      final barra = _barra(t);
      for (final rc in rects.values) {
        expect(rc.left, greaterThanOrEqualTo(barra.left - 0.5));
        expect(rc.right, lessThanOrEqualTo(barra.right + 0.5));
      }
    });
  }

  testWidgets('sem fonte, o marcador de analista não mostra texto extra', (
    t,
  ) async {
    final r = montarRegua(
      preco: const Medida(texto: '10,00', valor: 10),
      niveis: const [
        NivelAnalista(
          tipo: TipoNivel.suporte,
          valor: Medida(texto: '9,20', valor: 9.2),
        ),
      ],
    )!;
    await _montar(t, r);
    final marca = find.byKey(const Key('regua-marca-PETR4-Suporte'));
    expect(
      find.descendant(of: marca, matching: find.byType(Text)),
      findsOneWidget,
    );
  });

  testWidgets('novo topo: o Máx. 52s dentro da escala também vira marcador', (
    t,
  ) async {
    final r = montarRegua(
      preco: const Medida(texto: '46,00', valor: 46),
      pivos: const PivosTrading(
        s2: Medida(texto: '40,00', valor: 40),
        r2: Medida(texto: '44,00', valor: 44),
      ),
      minimo52: const Medida(texto: '25,00', valor: 25),
      maximo52: const Medida(texto: '45,00', valor: 45),
    )!;
    await _montar(t, r);
    expect(find.byKey(const Key('regua-marca-PETR4-Máx.52s')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final (nome, tam) in [('celular', _celular), ('PC', _pc)]) {
    testWidgets('níveis fora da escala em $nome: linha discreta sem overflow', (
      t,
    ) async {
      final r = montarRegua(
        preco: const Medida(texto: '10,00', valor: 10),
        niveis: const [
          NivelAnalista(
            fonte: 'XP',
            tipo: TipoNivel.alvoTecnico,
            valor: Medida(texto: '25,00', valor: 25),
          ),
          NivelAnalista(
            fonte: 'BTG Pactual',
            tipo: TipoNivel.suporte,
            valor: Medida(texto: '2,00', valor: 2),
          ),
          NivelAnalista(
            tipo: TipoNivel.resistencia,
            valor: Medida(texto: '10,50', valor: 10.5),
          ),
        ],
      )!;
      expect(r.foraDaEscala, hasLength(2));
      await _montar(t, r, tamanho: tam);
      final fora = find.byKey(const Key('regua-fora-PETR4'));
      expect(fora, findsOneWidget);
      final s = t.widget<Text>(fora).data!;
      expect(s, startsWith('Fora da escala: '));
      expect(s, contains('R\$ 25,00 (XP)'));
      expect(s, contains('R\$ 2,00 (BTG Pactual)'));
      expect(s, contains(' · '));
      expect(t.getRect(fora).right, lessThanOrEqualTo(tam.width));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('sem níveis fora da escala não mostra a linha', (t) async {
    final r = _reguaDe(_ativo('PETR4'))!;
    expect(r.foraDaEscala, isEmpty);
    await _montar(t, r);
    expect(find.byKey(const Key('regua-fora-PETR4')), findsNothing);
  });

  testWidgets('níveis de analista do mesmo tipo: chaves com sufixo -2', (
    t,
  ) async {
    final r = montarRegua(
      preco: const Medida(texto: '38,50', valor: 38.5),
      niveis: const [
        NivelAnalista(
          fonte: 'XP',
          tipo: TipoNivel.suporte,
          valor: Medida(texto: '37,00', valor: 37),
        ),
        NivelAnalista(
          fonte: 'BTG',
          tipo: TipoNivel.suporte,
          valor: Medida(texto: '35,00', valor: 35),
        ),
      ],
    )!;
    await _montar(t, r);
    expect(t.takeException(), isNull);
    for (final p in ['ponto', 'marca']) {
      expect(find.byKey(Key('regua-$p-PETR4-Suporte')), findsOneWidget);
      expect(find.byKey(Key('regua-$p-PETR4-Suporte-2')), findsOneWidget);
    }
  });
}
