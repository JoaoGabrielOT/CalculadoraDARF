// Blocos de trading do ativo, isolados, sobre as fixtures sintéticas v3.

import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/selos_trading.dart';
import 'package:calculadoradarf/app/telas/relatorios/trading_ativo.dart';
import 'package:calculadoradarf/app/telas/relatorios/medidor_ifr.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _celular = Size(360, 1600);

final _links = <Uri>[];

Trading _trading(String ticker) {
  final a = Relatorio.deJson(fixtureAberturaV3()).ativos
      .firstWhere((a) => a.ticker == ticker);
  return a.trading!;
}

Future<void> _montar(WidgetTester t, Widget w, {Size tam = _celular}) =>
    montarComponente(
      t,
      SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(16), child: w),
      ),
      tamanho: tam,
    );

Finder _em(String chave, String texto) =>
    find.descendant(of: find.byKey(Key(chave)), matching: find.text(texto));

void main() {
  setUp(_links.clear);

  group('ResumoTraderAtivo', () {
    testWidgets('PETR4: resumo e dois chips com o texto de cada alerta', (
      t,
    ) async {
      await _montar(t, ResumoTraderAtivo('PETR4', _trading('PETR4')));
      expect(
        find.text(
          'PETR4 em alta com volume forte e IFR em sobrevenda; o preço está '
          'entre o pivô e o R1.',
        ),
        findsOneWidget,
      );
      expect(find.byType(ChipAlerta), findsNWidgets(2));
      expect(_em('trading-alertas-PETR4', 'IFR'), findsOneWidget);
      expect(_em('trading-alertas-PETR4', 'Volume'), findsOneWidget);
      expect(
        find.text('IFR(14) em 27,8: região de sobrevenda.'),
        findsOneWidget,
      );
      expect(find.text('Nenhum alerta para este ativo'), findsNothing);
      expect(t.takeException(), isNull);
    });

    for (final tk in ['WEGE3', 'ITUB4']) {
      testWidgets('$tk sem alertas', (t) async {
        await _montar(t, ResumoTraderAtivo(tk, _trading(tk)));
        expect(find.text('Nenhum alerta para este ativo'), findsOneWidget);
        expect(find.byType(ChipAlerta), findsNothing);
      });
    }

    testWidgets('sem resumo: sem a caixa azul, com os alertas', (t) async {
      await _montar(
        t,
        const ResumoTraderAtivo(
          'X',
          Trading(alertas: [AlertaTrading(codigo: 1, texto: 'IFR baixo')]),
        ),
      );
      final ctx = t.element(find.byType(ResumoTraderAtivo));
      final azul = find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color ==
                PaletaRelatorio.azulFundoDe(ctx),
      );
      expect(azul, findsNothing);
      expect(find.byType(ChipAlerta), findsOneWidget);
    });
  });

  group('UltimoPregaoAtivo', () {
    testWidgets('PETR4 completo', (t) async {
      await _montar(t, UltimoPregaoAtivo('PETR4', _trading('PETR4')));
      for (final s in [
        '02/12/2026',
        'R\$ 38,20',
        'R\$ 38,90',
        'R\$ 37,90',
        'R\$ 38,50',
        '▲ +1,20%',
        '2,60%',
        '+0,30%',
        '45.678.900',
        '21.750.000',
        '2,1× a média',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(
        find.textContaining('ATR(14): R\$ 0,85 (2,21% do preço)'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Volatilidade moderada: o ativo se move cerca de 2,2% por dia.',
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('ITUB4 parcial: só Fechamento e Variação', (t) async {
      await _montar(t, UltimoPregaoAtivo('ITUB4', _trading('ITUB4')));
      expect(find.text('Fechamento'), findsOneWidget);
      expect(find.text('Variação'), findsOneWidget);
      expect(find.text('Abertura'), findsNothing);
      expect(find.text('Volume'), findsNothing);
      expect(find.textContaining('ATR'), findsNothing);
    });

    testWidgets('sem último pregão, volume nem volatilidade: vazio', (t) async {
      await _montar(
        t,
        const UltimoPregaoAtivo('X', Trading(resumoTrader: 'a')),
      );
      expect(find.byKey(const Key('ultimo-pregao-X')), findsNothing);
    });
  });

  group('IndicadoresAtivo', () {
    testWidgets('PETR4: medidor, médias, tendência, variações e fonte', (
      t,
    ) async {
      await _montar(t, IndicadoresAtivo('PETR4', _trading('PETR4'), 38.5));
      expect(find.byType(MedidorIfr), findsOneWidget);
      expect(find.text('IFR(14): 27,8'), findsOneWidget);
      expect(find.text('MM9 R\$ 38,10 · acima (+1,0%)'), findsOneWidget);
      expect(find.text('MM21 R\$ 38,90 · abaixo (-1,0%)'), findsOneWidget);
      expect(find.text('MM200 R\$ 36,50 · acima (+5,5%)'), findsOneWidget);
      expect(find.text('acima da MM9, abaixo da MM21'), findsOneWidget);
      expect(find.text('↗ Alta'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('indicadores-PETR4')),
          matching: find.byType(PilulaDirecao),
        ),
        findsNWidgets(4),
      );
      expect(
        find.text('Fonte: Yahoo Finance · Referência: 02/12/2026'),
        findsOneWidget,
      );
    });

    testWidgets('ITUB4 parcial: medidor e selo lateral, sem médias', (t) async {
      await _montar(t, IndicadoresAtivo('ITUB4', _trading('ITUB4'), 32.1));
      expect(find.text('IFR(14): 55,2'), findsOneWidget);
      expect(find.text('→ Lateral'), findsOneWidget);
      expect(find.text('Médias'), findsNothing);
      expect(find.text('Variações'), findsOneWidget);
    });

    testWidgets('sem indicadores nem variações: vazio', (t) async {
      await _montar(
        t,
        const IndicadoresAtivo('X', Trading(resumoTrader: 'a'), 1),
      );
      expect(find.byKey(const Key('indicadores-X')), findsNothing);
    });

    testWidgets('sem preço, as médias não trazem a posição', (t) async {
      await _montar(t, IndicadoresAtivo('PETR4', _trading('PETR4'), null));
      expect(find.text('MM9 R\$ 38,10'), findsOneWidget);
    });
  });

  group('Níveis e resumo técnico', () {
    testWidgets('PETR4: 3 níveis; valor, fonte e data; link seguro só https', (
      t,
    ) async {
      final tr = _trading('PETR4');
      await _montar(
        t,
        NiveisAnalistasAtivo(
          'PETR4',
          tr.niveisAnalistas,
          aoAbrirLink: _links.add,
        ),
      );
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(Key('nivel-analista-PETR4-$i')), findsOneWidget);
      }
      expect(
        find.text('Suporte · R\$ 37,00 · XP · 01/12/2026'),
        findsOneWidget,
      );
      expect(
        find.text('Resistência · R\$ 41,00 · BTG · 01/12/2026'),
        findsOneWidget,
      );
      // Genial: sem valor e com URL perigosa, só texto.
      expect(find.text('Alvo técnico · Genial · 30/11/2026'), findsOneWidget);
      expect(find.text('Alvo técnico na região de R\$ 43'), findsOneWidget);
      await t.tap(find.text('Alvo técnico · Genial · 30/11/2026'));
      expect(_links, isEmpty);
      await t.tap(find.text('Suporte · R\$ 37,00 · XP · 01/12/2026'));
      expect(_links, [Uri.parse('https://exemplo.com/xp')]);
    });

    testWidgets('lista vazia: vazio', (t) async {
      await _montar(
        t,
        NiveisAnalistasAtivo('X', const [], aoAbrirLink: _links.add),
      );
      expect(find.byKey(const Key('niveis-analistas-X')), findsNothing);
    });

    testWidgets('resumo técnico: dois itens com link https', (t) async {
      await _montar(
        t,
        ResumoTecnicoAtivo(
          'PETR4',
          _trading('PETR4').resumoTecnicoTerceiros,
          aoAbrirLink: _links.add,
        ),
      );
      expect(find.text('TradingView · curto prazo'), findsOneWidget);
      expect(find.text('Compra forte'), findsOneWidget);
      await t.tap(find.text('Investing · diário'));
      expect(_links, [Uri.parse('https://exemplo.com/inv')]);
    });
  });

  group('Catalisadores e liquidez', () {
    testWidgets('PETR4: catalisadores com a data curta', (t) async {
      await _montar(
        t,
        CatalisadoresAtivo('PETR4', _trading('PETR4').catalisadoresCurtoPrazo),
      );
      expect(find.text('03/12/2026 · Produção de novembro'), findsOneWidget);
      expect(find.text('05/12/2026 · Reunião da Opep'), findsOneWidget);
    });

    testWidgets('RURA11: liquidez', (t) async {
      final liq = _trading('RURA11').liquidez!;
      await _montar(t, LiquidezAtivo('RURA11', liq));
      expect(
        find.text(
          'Baixa: negocia em média R\$ 120 mil por dia; spreads largos.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('vazios somem', (t) async {
      await _montar(t, const CatalisadoresAtivo('X', []));
      expect(find.byKey(const Key('catalisadores-X')), findsNothing);
      await _montar(t, const LiquidezAtivo('X', ' '));
      expect(find.byKey(const Key('liquidez-X')), findsNothing);
    });
  });

  testWidgets('todos cabem em 360 px sem overflow', (t) async {
    final tr = _trading('PETR4');
    await _montar(
      t,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResumoTraderAtivo('PETR4', tr),
          UltimoPregaoAtivo('PETR4', tr),
          IndicadoresAtivo('PETR4', tr, 38.5),
          NiveisAnalistasAtivo(
            'PETR4',
            tr.niveisAnalistas,
            aoAbrirLink: _links.add,
          ),
          ResumoTecnicoAtivo(
            'PETR4',
            tr.resumoTecnicoTerceiros,
            aoAbrirLink: _links.add,
          ),
          CatalisadoresAtivo('PETR4', tr.catalisadoresCurtoPrazo),
          LiquidezAtivo('PETR4', tr.liquidez!),
        ],
      ),
    );
    expect(t.takeException(), isNull);
  });
}
