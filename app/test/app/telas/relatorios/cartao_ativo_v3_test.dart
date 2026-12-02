// Cartão do ativo no layout de trading (schema 3): ordem das seções, régua,
// medidor, pivôs da manhã, pré-mercado, especialistas recolhíveis e o layout
// v2 intacto para ativos sem `trading` e para os relatórios reais v2.

import 'package:calculadoradarf/app/telas/relatorios/cartao_ativo.dart';
import 'package:calculadoradarf/app/telas/relatorios/regua_precos_widget.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _pc = Size(1366, 4000);
const _celular = Size(360, 4000);

final _links = <Uri>[];

AtivoRelatorio _de(Map<String, Object?> json, String ticker) =>
    Relatorio.deJson(json).ativos.firstWhere((a) => a.ticker == ticker);

AtivoRelatorio _abertura(String ticker) => _de(fixtureAberturaV3(), ticker);
AtivoRelatorio _fechamento(String ticker) => _de(fixtureFechamentoV3(), ticker);

Future<void> _montar(
  WidgetTester t,
  AtivoRelatorio a, {
  TipoRelatorio tipo = TipoRelatorio.abertura,
  Size tamanho = _celular,
  TemaVisual tema = TemaVisual.claro,
}) => montarComponente(
  t,
  SingleChildScrollView(
    child: CartaoAtivo(a, aoAbrirLink: _links.add, tipoRelatorio: tipo),
  ),
  tema: tema,
  tamanho: tamanho,
);

double _y(WidgetTester t, Finder f) => t.getTopLeft(f).dy;
Finder _k(String chave) => find.byKey(Key(chave));

void main() {
  setUp(_links.clear);

  for (final (nome, tam) in [('celular', _celular), ('PC', _pc)]) {
    testWidgets('PETR4 abertura em $nome: ordem das seções de trading', (
      t,
    ) async {
      await _montar(t, _abertura('PETR4'), tamanho: tam);
      final ordem = [
        _k('trading-resumo-PETR4'),
        _k('ultimo-pregao-PETR4'),
        _k('regua-PETR4'),
        _k('indicadores-PETR4'),
        _k('niveis-analistas-PETR4'),
        _k('resumo-tecnico-PETR4'),
        _k('catalisadores-PETR4'),
        _k('liquidez-PETR4'),
        _k('explicacao-PETR4'),
        find.text('Notícias'),
        find.text('Riscos'),
        _k('recolhivel-especialistas-PETR4'),
      ];
      var anterior = double.negativeInfinity;
      for (final f in ordem) {
        expect(f, findsOneWidget, reason: '$f');
        final y = _y(t, f);
        expect(y, greaterThan(anterior), reason: '$f em y=$y');
        anterior = y;
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('especialistas e previsões só dentro do recolhível', (t) async {
    await _montar(t, _abertura('PETR4'));
    expect(find.text('O que dizem os especialistas'), findsNothing);
    expect(find.text('Previsões dos analistas'), findsNothing);
    expect(_k('placar-PETR4'), findsNothing);
    expect(find.text('Especialistas e previsões'), findsOneWidget);

    await t.tap(_k('recolhivel-especialistas-PETR4-cabecalho'));
    await t.pumpAndSettle();
    expect(find.text('O que dizem os especialistas'), findsOneWidget);
    expect(_k('placar-PETR4'), findsOneWidget);
  });

  testWidgets('cabeçalho mantido; o recolhível sobrevive à troca de aba', (
    t,
  ) async {
    await _montar(t, _abertura('PETR4'));
    expect(_k('consenso-PETR4'), findsOneWidget);
    expect(_k('previsao-PETR4'), findsOneWidget);
    expect(_k('abas-PETR4'), findsOneWidget);

    await t.tap(_k('recolhivel-especialistas-PETR4-cabecalho'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gráficos'));
    await t.pump();
    expect(_k('trading-resumo-PETR4'), findsNothing);
    await t.tap(find.text('Relatório'));
    await t.pumpAndSettle();
    expect(_k('recolhivel-especialistas-PETR4-conteudo'), findsOneWidget);
    expect(_k('placar-PETR4'), findsOneWidget);
  });

  group('fechamento', () {
    testWidgets('PETR4: pregão só com o motivo; pivôs da manhã', (t) async {
      await _montar(t, _fechamento('PETR4'), tipo: TipoRelatorio.fechamento);
      expect(find.text('Pregão de hoje'), findsOneWidget);
      expect(find.text('Alta com o petróleo e o dólar.'), findsOneWidget);
      expect(
        find.descendant(
          of: _k('pregao-PETR4'),
          matching: find.text('Fechamento'),
        ),
        findsNothing,
      );
      expect(find.text('Comparação com a manhã'), findsOneWidget);
      expect(find.text('Coerente'), findsOneWidget);
      expect(
        find.text(
          'Pivôs da manhã: Pivô da manhã R\$ 38,00; o preço fechou acima do '
          'R1 (R\$ 38,80).',
        ),
        findsOneWidget,
      );
      // Pregão de hoje e comparação vêm antes da explicação.
      expect(
        _y(t, _k('pregao-PETR4')),
        lessThan(_y(t, _k('explicacao-PETR4'))),
      );
      expect(_y(t, _k('liquidez-PETR4')), lessThan(_y(t, _k('pregao-PETR4'))));
    });

    testWidgets('VALE3: não coerente e sem pivôs da manhã', (t) async {
      await _montar(t, _fechamento('VALE3'), tipo: TipoRelatorio.fechamento);
      expect(find.text('Não coerente'), findsOneWidget);
      expect(_k('pivos-manha-VALE3'), findsNothing);
    });

    testWidgets('T1TW34: after-hours no fechamento, pré-mercado na abertura', (
      t,
    ) async {
      await _montar(t, _fechamento('T1TW34'), tipo: TipoRelatorio.fechamento);
      expect(
        find.text('After-hours (EUA): US\$ 219,80 (−0,9%) no after-hours'),
        findsOneWidget,
      );
      expect(find.textContaining('Pré-mercado'), findsNothing);
      await _montar(t, _abertura('T1TW34'));
      expect(
        find.text('Pré-mercado (EUA): US\$ 221,40 (+2,1%) no pré-mercado'),
        findsOneWidget,
      );
      expect(find.textContaining('After-hours'), findsNothing);
    });
  });

  group('parciais e ausentes', () {
    testWidgets('VALE3 sem pivôs: régua com Suporte, Resistência e legenda', (
      t,
    ) async {
      await _montar(t, _abertura('VALE3'));
      expect(find.text('Régua de preços'), findsOneWidget);
      for (final r in ['S2', 'S1', 'Pivô', 'R1', 'R2']) {
        expect(_k('regua-marca-VALE3-$r'), findsNothing, reason: r);
      }
      expect(_k('regua-marca-VALE3-Suporte'), findsOneWidget);
      expect(_k('regua-marca-VALE3-Resistência'), findsOneWidget);
      expect(find.text(legendaRegua), findsOneWidget);
    });

    testWidgets('ITUB4: pregão parcial, medidor 55,2, sem níveis', (t) async {
      await _montar(t, _abertura('ITUB4'));
      expect(_k('ultimo-pregao-ITUB4'), findsOneWidget);
      expect(find.text('Abertura'), findsNothing);
      expect(find.text('IFR(14): 55,2'), findsOneWidget);
      expect(_k('niveis-analistas-ITUB4'), findsNothing);
      expect(find.text('Nenhum alerta para este ativo'), findsOneWidget);
    });

    testWidgets('WEGE3: sem alertas e sem régua', (t) async {
      await _montar(t, _abertura('WEGE3'));
      expect(find.text('Nenhum alerta para este ativo'), findsOneWidget);
      expect(_k('regua-WEGE3'), findsNothing);
      expect(find.text(legendaRegua), findsNothing);
    });

    testWidgets('RURA11: liquidez', (t) async {
      await _montar(t, _abertura('RURA11'));
      expect(
        find.text(
          'Baixa: negocia em média R\$ 120 mil por dia; spreads largos.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('trading sem preço nem fechamento: sem régua nem legenda', (
      t,
    ) async {
      const a = AtivoRelatorio(
        ticker: 'ZZZZ3',
        trading: Trading(
          resumoTrader: 'Resumo.',
          pivos: PivosTrading(pivo: Medida(texto: '38,00', valor: 38)),
        ),
      );
      await _montar(t, a);
      expect(_k('trading-resumo-ZZZZ3'), findsOneWidget);
      expect(_k('regua-ZZZZ3'), findsNothing);
      expect(find.text(legendaRegua), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('MGLU3 sem trading: ordem e layout da v2', (t) async {
      await _montar(t, _abertura('MGLU3'));
      expect(_k('trading-resumo-MGLU3'), findsNothing);
      expect(_k('recolhivel-especialistas-MGLU3'), findsNothing);
      final ordem = [
        _k('explicacao-MGLU3'),
        find.text('Preço'),
        find.text('Notícias'),
        find.text('O que dizem os especialistas'),
        find.text('Riscos'),
      ];
      var anterior = double.negativeInfinity;
      for (final f in ordem) {
        expect(f, findsOneWidget, reason: '$f');
        final y = _y(t, f);
        expect(y, greaterThan(anterior), reason: '$f');
        anterior = y;
      }
    });
  });

  testWidgets('link inseguro da Genial não é tocável; https abre', (t) async {
    await _montar(t, _abertura('PETR4'));
    await t.tap(find.text('Alvo técnico · Genial · 30/11/2026'));
    expect(_links, isEmpty);
    await t.tap(find.text('TradingView · curto prazo'));
    expect(_links, [Uri.parse('https://exemplo.com/tv')]);
  });

  group('relatórios reais v2', () {
    for (final (nome, json, tipo) in [
      ('abertura', fixtureRealAberturaV2(), TipoRelatorio.abertura),
      ('fechamento', fixtureRealFechamentoV2(), TipoRelatorio.fechamento),
    ]) {
      testWidgets('$nome: os ativos montam no layout v2', (t) async {
        final ativos = Relatorio.deJson(json).ativos;
        expect(ativos, hasLength(23));
        for (final a in ativos) {
          await _montar(t, a, tipo: tipo);
          expect(t.takeException(), isNull, reason: a.ticker);
          expect(_k('trading-resumo-${a.ticker}'), findsNothing);
          expect(_k('recolhivel-especialistas-${a.ticker}'), findsNothing);
          expect(_k('cartao-${a.ticker}'), findsOneWidget);
        }
      });
    }

    testWidgets('fechamento: pregão de hoje completo como antes', (t) async {
      final a = Relatorio.deJson(fixtureRealFechamentoV2()).ativos
          .firstWhere((a) => a.pregao != null && !a.pregao!.vazio);
      await _montar(t, a, tipo: TipoRelatorio.fechamento);
      expect(find.text('Pregão de hoje'), findsOneWidget);
      expect(
        find.descendant(
          of: _k('pregao-${a.ticker}'),
          matching: find.text('Fechamento'),
        ),
        a.pregao!.fechamento != null || a.pregao!.variacao != null
            ? findsOneWidget
            : findsNothing,
      );
    });
  });
}
