import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/radar_trading.dart';
import 'package:calculadoradarf/app/telas/relatorios/selos_trading.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/trading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _pcAlto = Size(1366, 20000);
const _celular = Size(360, 800);

Relatorio _v3() => Relatorio.deJson(fixtureAberturaV3());

/// O radar sobre a lista na ordem do JSON; [aoAbrir] guarda os índices.
Future<List<int>> _montar(
  WidgetTester t, {
  RadarTrading? radar,
  Size tamanho = _pcAlto,
}) async {
  final r = _v3();
  final aberturas = <int>[];
  await montarComponente(
    t,
    SingleChildScrollView(
      child: RadarTradingWidget(
        radar: radar ?? r.radarTrading!,
        ativos: r.ativos,
        aoAbrir: aberturas.add,
      ),
    ),
    tamanho: tamanho,
    envolver: null,
  );
  return aberturas;
}

double _y(WidgetTester t, String k) => t.getTopLeft(find.byKey(Key(k))).dy;

Finder _em(String k, Finder f) =>
    find.descendant(of: find.byKey(Key(k)), matching: f);

Future<void> _aba(WidgetTester t, String aba) async {
  final f = find.byKey(Key('radar-aba-$aba'));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('título e observação; sem observação a chave some', (t) async {
    await _montar(t);
    expect(find.byKey(const Key('secao-radar-trading')), findsOneWidget);
    expect(find.text('Radar de trading'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('radar-observacao'))).data,
      'Rankings calculados sobre os 7 ativos do Radar.',
    );
    final json = fixtureAberturaV3();
    (json['radarTrading']! as Map<String, Object?>).remove('observacao');
    await _montar(t, radar: Relatorio.deJson(json).radarTrading);
    expect(find.byKey(const Key('radar-observacao')), findsNothing);
  });

  group('alertas', () {
    testWidgets('blocos na ordem dos ativos, um chip por código', (t) async {
      await _montar(t);
      expect(find.text('Alertas'), findsOneWidget);
      final ordem = ['PETR4', 'VALE3', 'T1TW34', 'ZZZZ3'];
      for (final tk in ordem) {
        expect(find.byKey(Key('radar-alertas-$tk')), findsOneWidget);
      }
      for (var i = 1; i < ordem.length; i++) {
        final a = t.getTopLeft(
          find.byKey(Key('radar-alertas-${ordem[i - 1]}')),
        );
        final b = t.getTopLeft(find.byKey(Key('radar-alertas-${ordem[i]}')));
        // lê-se por linha, depois por coluna
        expect(b.dy > a.dy || (b.dy == a.dy && b.dx > a.dx), isTrue);
      }
      expect(find.byKey(const Key('radar-chip-PETR4-1')), findsOneWidget);
      expect(find.byKey(const Key('radar-chip-PETR4-2')), findsOneWidget);
      expect(find.byKey(const Key('radar-chip-VALE3-1')), findsOneWidget);
      expect(find.byKey(const Key('radar-chip-T1TW34-3')), findsOneWidget);
      expect(find.byKey(const Key('radar-chip-ZZZZ3-3')), findsOneWidget);
      expect(_em('radar-chip-PETR4-1', find.text('IFR')), findsOneWidget);
      expect(_em('radar-chip-PETR4-2', find.text('Volume')), findsOneWidget);
    });

    testWidgets('a cor do chip é o tom do código', (t) async {
      await _montar(t);
      final f = find.byKey(const Key('radar-chip-PETR4-1'));
      final texto = find.descendant(of: f, matching: find.text('IFR'));
      expect(
        t.widget<Text>(texto).style?.color,
        corDoTom(t.element(f), tomDoAlerta(1)),
      );
    });

    testWidgets('tocar no bloco abre o ativo; ticker fora da lista, não', (
      t,
    ) async {
      final abertos = await _montar(t);
      await t.tap(find.byKey(const Key('radar-alertas-PETR4')));
      await t.tap(find.byKey(const Key('radar-alertas-T1TW34')));
      expect(abertos, [0, 4]);
      await t.tap(find.byKey(const Key('radar-alertas-ZZZZ3')));
      expect(abertos, [0, 4]);
    });
  });

  group('rankings', () {
    List<String> textos(WidgetTester t, String aba, List<String> tickers) => [
      for (final tk in tickers)
        t
            .widgetList<Text>(_em('radar-item-$aba-$tk', find.byType(Text)))
            .map((x) => x.data)
            .join(' '),
    ];

    testWidgets('altas é o padrão, na ordem do JSON', (t) async {
      await _montar(t);
      expect(textos(t, 'altas', ['T1TW34', 'PETR4', 'ITUB4']), [
        '1. T1TW34 +3,50%',
        '2. PETR4 +1,20%',
        '3. ITUB4 +0,40%',
      ]);
      expect(
        _y(t, 'radar-item-altas-T1TW34'),
        lessThan(_y(t, 'radar-item-altas-PETR4')),
      );
      final valor = _em('radar-item-altas-PETR4', find.text('+1,20%'));
      expect(
        t.widget<Text>(valor).style?.color,
        corLeitura(t.element(valor), Leitura.positiva),
      );
    });

    testWidgets('baixas, volume e amplitude', (t) async {
      await _montar(t);
      await _aba(t, 'baixas');
      expect(textos(t, 'baixas', ['VALE3']), ['1. VALE3 −2,40%']);
      final v = _em('radar-item-baixas-VALE3', find.text('−2,40%'));
      expect(
        t.widget<Text>(v).style?.color,
        corLeitura(t.element(v), Leitura.negativa),
      );
      await _aba(t, 'volume');
      expect(textos(t, 'volume', ['PETR4', 'T1TW34']), [
        '1. PETR4 2,1×',
        '2. T1TW34 1,6×',
      ]);
      await _aba(t, 'amplitude');
      expect(textos(t, 'amplitude', ['PETR4', 'VALE3']), [
        '1. PETR4 2,60%',
        '2. VALE3 3,10%',
      ]);
    });

    testWidgets('IFR tem dois grupos', (t) async {
      await _montar(t);
      await _aba(t, 'ifr');
      expect(find.text('Sobrevendidos (IFR abaixo de 30)'), findsOneWidget);
      expect(find.text('Sobrecomprados (IFR acima de 70)'), findsOneWidget);
      expect(textos(t, 'ifr', ['PETR4', 'VALE3']), [
        '1. PETR4 27,8',
        '1. VALE3 74,1',
      ]);
    });

    testWidgets('52 semanas: grupo vazio mostra a mensagem', (t) async {
      await _montar(t);
      await _aba(t, 'semanas52');
      expect(find.text('Perto da máxima de 52 semanas'), findsOneWidget);
      expect(find.text('Perto da mínima de 52 semanas'), findsOneWidget);
      expect(textos(t, 'semanas52', ['WEGE3']), ['1. WEGE3 1,2%']);
      expect(find.text('Nenhum ativo neste ranking'), findsOneWidget);
    });

    testWidgets('tocar numa linha abre o índice certo', (t) async {
      final abertos = await _montar(t);
      await t.tap(find.byKey(const Key('radar-item-altas-ITUB4')));
      await t.tap(find.byKey(const Key('radar-item-altas-T1TW34')));
      expect(abertos, [2, 4]);
      await _aba(t, 'semanas52');
      await t.tap(find.byKey(const Key('radar-item-semanas52-WEGE3')));
      expect(abertos, [2, 4, 3]);
    });

    testWidgets('Semantics da linha: n, ticker, valor', (t) async {
      final h = t.ensureSemantics();
      await _montar(t);
      expect(find.bySemanticsLabel('1, T1TW34, +3,50%'), findsOneWidget);
      h.dispose();
    });
  });

  group('radar quase vazio', () {
    testWidgets('só observação: sem abas nem alertas', (t) async {
      final radar = RadarTrading.deJson({'observacao': 'Sem dados hoje.'})!;
      await _montar(t, radar: radar);
      expect(find.text('Sem dados hoje.'), findsOneWidget);
      expect(find.byKey(const Key('radar-aba-altas')), findsNothing);
      expect(find.byKey(const Key('radar-alertas')), findsNothing);
      expect(find.text('Alertas'), findsNothing);
    });

    test('temConteudo', () {
      expect(RadarTradingWidget.temConteudo(null), isFalse);
      expect(
        RadarTradingWidget.temConteudo(RadarTrading.deJson({'ladoAlgum': 1})),
        isFalse,
      );
      expect(
        RadarTradingWidget.temConteudo(
          RadarTrading.deJson({'observacao': 'x'}),
        ),
        isTrue,
      );
    });
  });

  testWidgets('360 px: sem overflow e abas rolam na horizontal', (t) async {
    await _montar(t, tamanho: _celular);
    expect(t.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
      ),
      findsOneWidget,
    );
    await _aba(t, 'ifr');
    await _aba(t, 'semanas52');
    expect(t.takeException(), isNull);
  });

  group('alertas: chips de um mesmo ticker', () {
    RadarTrading radarCom(List<(int, String)> l) => RadarTrading(
      alertas: [
        for (final (c, tx) in l)
          AlertaRadar(ticker: 'PETR4', codigo: c, texto: tx),
      ],
    );

    testWidgets('360 px, 5 códigos: o Wrap quebra linha, sem overflow', (
      t,
    ) async {
      await _montar(
        t,
        radar: radarCom([
          (1, 'IFR abaixo de 30'),
          (2, 'Volume acima da média'),
          (3, 'Variação forte no dia'),
          (4, 'Perto da máxima'),
          (5, 'Perto do suporte'),
        ]),
        tamanho: _celular,
      );
      expect(t.takeException(), isNull);
      final caixa = t.getRect(find.byKey(const Key('radar-alertas-PETR4')));
      for (var c = 1; c <= 5; c++) {
        final f = find.byKey(Key('radar-chip-PETR4-$c'));
        expect(f, findsOneWidget);
        final r = t.getRect(f);
        expect(r.right, lessThanOrEqualTo(caixa.right), reason: 'chip $c');
      }
    });

    testWidgets('mesmo código repetido: chaves com sufixo -2', (t) async {
      await _montar(
        t,
        radar: radarCom([(7, 'A'), (7, 'B'), (0, 'C'), (0, 'D')]),
        tamanho: _celular,
      );
      expect(t.takeException(), isNull);
      for (final k in ['7', '7-2', '0', '0-2']) {
        expect(find.byKey(Key('radar-chip-PETR4-$k')), findsOneWidget);
      }
    });
  });
}
