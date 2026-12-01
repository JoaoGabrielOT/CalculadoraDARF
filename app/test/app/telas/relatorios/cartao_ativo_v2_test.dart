// Cartão do ativo com os campos do schema 2: selos de consenso e previsão,
// régua dos alvos, mudanças recentes, previsões dos analistas, pregão e
// comparação com a manhã. Ativos das fixtures sintéticas de 01/12.

import 'package:calculadoradarf/app/telas/relatorios/cartao_ativo.dart';
import 'package:calculadoradarf/app/telas/relatorios/especialistas_ativo.dart';
import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/previsoes_ativo.dart';
import 'package:calculadoradarf/app/telas/relatorios/selos_relatorio.dart';
import 'package:calculadoradarf/app/tema/cores_app.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/nucleo/relatorios/destaques.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _pc = Size(1366, 3000);
const _celular = Size(360, 4000);

final _links = <Uri>[];

AtivoRelatorio _de(Map<String, Object?> json, String ticker) =>
    Relatorio.deJson(json).ativos.firstWhere((a) => a.ticker == ticker);

AtivoRelatorio _abertura(String ticker) => _de(fixtureAberturaV2(), ticker);
AtivoRelatorio _fechamento(String ticker) => _de(fixtureFechamentoV2(), ticker);

Future<void> _montar(
  WidgetTester t,
  AtivoRelatorio a, {
  TemaVisual tema = TemaVisual.claro,
  Size tamanho = _pc,
}) => montarComponente(
  t,
  SingleChildScrollView(child: CartaoAtivo(a, aoAbrirLink: _links.add)),
  tema: tema,
  tamanho: tamanho,
);

Finder _em(String chave, String texto) =>
    find.descendant(of: find.byKey(Key(chave)), matching: find.text(texto));

Color? _corTexto(WidgetTester t, Finder f) => t.widget<Text>(f).style?.color;

void main() {
  setUp(_links.clear);

  group('funções', () {
    test('seta da direção prevista', () {
      expect(setaPrevista(DirecaoPrevista.subida), '▲');
      expect(setaPrevista(DirecaoPrevista.queda), '▼');
      expect(setaPrevista(DirecaoPrevista.estavel), '■');
      expect(setaPrevista(null), '');
    });

    test('rótulo do tipo de previsão', () {
      expect(TipoPrevisao.values.map(rotuloTipoPrevisao), [
        'Preço-alvo',
        'Análise técnica',
        'Projeção de resultado',
        'Comentário',
      ]);
    });

    test('sem previsão (ou sem_dados), sem selo', () {
      expect(seloPrevisao(null), isNull);
      expect(seloPrevisao(PrevisaoConsenso.semDados), isNull);
      expect(seloPrevisao(PrevisaoConsenso.subida), isNotNull);
    });
  });

  group('selos do cabeçalho', () {
    for (final (tk, consenso, previsao) in [
      ('PETR4', 'Compra', '▲ Subida'),
      ('VALE3', 'Venda', '▼ Queda'),
      ('ITUB4', 'Dividido', 'Previsões divididas'),
    ]) {
      testWidgets('$tk: $consenso e $previsao', (t) async {
        await _montar(t, _abertura(tk));
        expect(_em('consenso-$tk', consenso), findsOneWidget);
        expect(_em('previsao-$tk', previsao), findsOneWidget);
      });
    }

    testWidgets('MGLU3: Sem recomendação em contorno, sem previsão', (t) async {
      await _montar(t, _abertura('MGLU3'));
      expect(_em('consenso-MGLU3', 'Sem recomendação'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('consenso-MGLU3')),
          matching: find.byType(SeloContorno),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('previsao-MGLU3')), findsNothing);
    });

    testWidgets('WEGE3 sem especialistas: nenhum dos dois selos', (t) async {
      await _montar(t, _abertura('WEGE3'));
      expect(find.byKey(const Key('consenso-WEGE3')), findsNothing);
      expect(find.byKey(const Key('previsao-WEGE3')), findsNothing);
    });

    testWidgets('leitor de tela: consenso e previsão das casas', (t) async {
      final h = t.ensureSemantics();
      await _montar(t, _abertura('PETR4'));
      expect(find.bySemanticsLabel('Consenso das casas: Compra'), findsWidgets);
      expect(find.bySemanticsLabel('Previsão das casas: subida'), findsWidgets);
      h.dispose();
    });
  });

  group('cores', () {
    testWidgets('claro: as cores fixas do pedido', (t) async {
      for (final (tk, texto, cor) in [
        ('PETR4', 'Compra', const Color(0xFF1B7F3B)),
        ('VALE3', 'Venda', const Color(0xFFB3261E)),
        ('ITUB4', 'Dividido', const Color(0xFFB06000)),
      ]) {
        await _montar(t, _abertura(tk));
        expect(_corTexto(t, _em('consenso-$tk', texto)), cor, reason: tk);
      }
      await _montar(t, _abertura('MGLU3'));
      final contorno = find.descendant(
        of: find.byKey(const Key('consenso-MGLU3')),
        matching: find.byType(DecoratedBox),
      );
      final deco =
          t.widget<DecoratedBox>(contorno.first).decoration as BoxDecoration;
      expect(deco.color, isNull);
      expect(deco.border!.top.width, 1);
      expect(deco.border!.top.color, const Color(0xFF5F6368));
    });

    testWidgets('carteira: as cores do tema', (t) async {
      await _montar(t, _abertura('PETR4'), tema: TemaVisual.carteira);
      final c = CoresApp.de(t.element(find.byType(CartaoAtivo)));
      expect(_corTexto(t, _em('consenso-PETR4', 'Compra')), c.alta);
      expect(_corTexto(t, _em('previsao-PETR4', '▲ Subida')), c.alta);
      await _montar(t, _abertura('VALE3'), tema: TemaVisual.carteira);
      expect(_corTexto(t, _em('consenso-VALE3', 'Venda')), c.queda);
      await _montar(t, _abertura('ITUB4'), tema: TemaVisual.carteira);
      expect(_corTexto(t, _em('consenso-ITUB4', 'Dividido')), c.aviso);
      await _montar(t, _abertura('MGLU3'), tema: TemaVisual.carteira);
      expect(
        _corTexto(t, _em('consenso-MGLU3', 'Sem recomendação')),
        c.textoSuave,
      );
    });
  });

  group('especialistas', () {
    testWidgets('PETR4: título novo, régua e mudanças recentes', (t) async {
      await _montar(t, _abertura('PETR4'));
      expect(find.text('O que dizem os especialistas'), findsOneWidget);
      expect(find.text('Especialistas'), findsNothing);
      expect(find.byKey(const Key('regua-PETR4')), findsOneWidget);
      // a régua ocupa o lugar da comparação em texto
      expect(find.byKey(const Key('comparacao-PETR4')), findsNothing);
      for (final s in [
        'Último preço',
        'R\$ 38,50',
        'Alvo médio',
        'R\$ 45,00',
        '+16,9%',
        'Faixa dos alvos: R\$ 40,00 a R\$ 50,00',
      ]) {
        expect(_em('regua-PETR4', s), findsOneWidget, reason: s);
      }
      // 38,5 antes da faixa (40 a 50); o alvo médio (45) no meio dela
      double x(String k) => t.getCenter(find.byKey(Key(k))).dx;
      final faixa = t.getRect(find.byKey(const Key('regua-faixa-PETR4')));
      expect(x('regua-preco-PETR4'), lessThan(faixa.left));
      expect(x('regua-alvo-PETR4'), closeTo(faixa.center.dx, 2));
      expect(
        _em('mudancas-PETR4', 'BTG elevou o alvo de R\$ 42 para R\$ 48.'),
        findsOneWidget,
      );
      expect(_em('mudancas-PETR4', 'Mudanças recentes'), findsOneWidget);
      expect(
        (t
                    .widget<DecoratedBox>(
                      find.byKey(const Key('mudancas-PETR4')),
                    )
                    .decoration
                as BoxDecoration)
            .color,
        PaletaRelatorio.ambarFundo,
      );
    });

    testWidgets('PETR4: potencial positivo em verde', (t) async {
      await _montar(t, _abertura('PETR4'));
      expect(
        _corTexto(t, _em('regua-PETR4', '+16,9%')),
        PaletaRelatorio.positivaTexto,
      );
    });

    testWidgets(
      'PETR4: placar, consenso em texto e casas com analista e seta',
      (t) async {
        await _montar(t, _abertura('PETR4'));
        expect(find.byKey(const Key('placar-PETR4')), findsOneWidget);
        expect(
          find.text(
            '2 de 3 casas recomendam compra. · '
            'Levantamento das casas citadas abaixo.',
          ),
          findsOneWidget,
        );
        expect(_em('casa-PETR4-0', 'Ana Souza'), findsOneWidget);
        expect(_em('casa-PETR4-0', '▲'), findsOneWidget);
        // XP: sem analista e sem direção esperada
        expect(_em('casa-PETR4-1', '▲'), findsNothing);
        expect(_em('casa-PETR4-1', '▼'), findsNothing);
        expect(_em('casa-PETR4-1', '■'), findsNothing);
      },
    );

    testWidgets('VALE3: sem régua; comparação em texto com o alvo', (t) async {
      await _montar(t, _abertura('VALE3'));
      expect(find.byKey(const Key('regua-VALE3')), findsNothing);
      expect(_em('comparacao-VALE3', '52,30'), findsOneWidget);
      expect(find.byKey(const Key('mudancas-VALE3')), findsNothing);
    });

    testWidgets('WEGE3: nenhum campo de especialistas', (t) async {
      await _montar(t, _abertura('WEGE3'));
      expect(find.text('O que dizem os especialistas'), findsNothing);
      expect(find.text('Previsões dos analistas'), findsNothing);
      expect(find.byKey(const Key('regua-WEGE3')), findsNothing);
    });

    test('régua desenhável só com preço, mínimo, médio e máximo', () {
      final e = _abertura('PETR4').especialistas;
      expect(ReguaAlvos.desenhavel(e, null), isTrue);
      const sem = Especialistas(
        alvoMedioValor: 10,
        alvoMinValor: 9,
        alvoMaxValor: 11,
      );
      expect(ReguaAlvos.desenhavel(sem, null), isFalse);
      expect(ReguaAlvos.desenhavel(sem, 8), isTrue);
      const invertida = Especialistas(
        precoReferenciaValor: 10,
        alvoMedioValor: 10,
        alvoMinValor: 12,
        alvoMaxValor: 9,
      );
      expect(ReguaAlvos.desenhavel(invertida, null), isFalse);
    });

    testWidgets('régua com tudo no mesmo valor não quebra', (t) async {
      final a = _de({
        'ativos': [
          {
            'ticker': 'ZZZ3',
            'especialistas': {
              'precoReferencia': 10,
              'alvoMedio': 10,
              'alvoMin': 10,
              'alvoMax': 10,
            },
          },
        ],
      }, 'ZZZ3');
      await _montar(t, a, tamanho: _celular);
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('regua-ZZZ3')), findsOneWidget);
      expect(_em('regua-ZZZ3', 'Faixa dos alvos: 10,00'), findsOneWidget);
    });

    testWidgets('alvo médio fora da faixa não sai da régua', (t) async {
      for (final (ticker, medio) in [('AAA3', 60), ('BBB3', 30)]) {
        final a = _de({
          'ativos': [
            {
              'ticker': ticker,
              'especialistas': {
                'precoReferencia': 45,
                'alvoMedio': medio,
                'alvoMin': 40,
                'alvoMax': 50,
              },
            },
          ],
        }, ticker);
        await _montar(t, a, tamanho: _celular);
        expect(t.takeException(), isNull);
        final regua = t.getRect(find.byKey(Key('regua-$ticker')));
        final alvo = t.getRect(find.byKey(Key('regua-alvo-$ticker')));
        expect(alvo.left, greaterThanOrEqualTo(regua.left), reason: ticker);
        expect(alvo.right, lessThanOrEqualTo(regua.right), reason: ticker);
      }
    });
  });

  group('previsões', () {
    testWidgets('PETR4: rótulo, tipos, horizonte e níveis', (t) async {
      await _montar(t, _abertura('PETR4'));
      expect(find.text('Previsões dos analistas'), findsOneWidget);
      const k = 'previsoes-PETR4';
      expect(_em(k, textoPrevisaoTerceiros), findsOneWidget);
      expect(textoPrevisaoTerceiros, 'Previsão de terceiros, não garantia.');
      for (final s in ['Preço-alvo', 'Análise técnica', '12 meses']) {
        expect(_em(k, s), findsOneWidget, reason: s);
      }
      expect(
        find.descendant(
          of: find.byKey(const Key(k)),
          matching: find.textContaining('37,00 · 40,00'),
        ),
        findsOneWidget,
      );
      expect(_em(k, '▲'), findsOneWidget);
      expect(_em(k, '■'), findsOneWidget);
    });

    testWidgets('link só com http(s)', (t) async {
      await _montar(t, _abertura('PETR4'));
      const k = 'previsoes-PETR4';
      await t.tap(_em(k, 'BTG Pactual'));
      expect(_links, [Uri.parse('https://exemplo.com/btg')]);
      _links.clear();
      await t.tap(_em(k, 'Análise gráfica'));
      expect(_links, isEmpty);
    });

    testWidgets('VALE3 sem previsões: sem o bloco e sem o rótulo', (t) async {
      await _montar(t, _abertura('VALE3'));
      expect(find.byKey(const Key('previsoes-VALE3')), findsNothing);
      expect(find.text(textoPrevisaoTerceiros), findsNothing);
      expect(find.text('Previsões dos analistas'), findsNothing);
    });
  });

  group('fechamento', () {
    testWidgets('PETR4: pregão de hoje e comparação coerente', (t) async {
      await _montar(t, _fechamento('PETR4'));
      expect(find.text('Pregão de hoje'), findsOneWidget);
      for (final s in [
        'R\$ 39,69',
        'R\$ 38,40',
        'R\$ 39,90',
        '45.678.900',
        '1,8× a média',
      ]) {
        expect(_em('pregao-PETR4', s), findsOneWidget, reason: s);
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('pregao-PETR4')),
          matching: find.textContaining('Brent em alta'),
        ),
        findsOneWidget,
      );
      expect(find.text('Comparação com a manhã'), findsOneWidget);
      expect(_em('comparacao-manha-PETR4', 'Coerente'), findsOneWidget);
      expect(
        _em('comparacao-manha-PETR4', 'A manhã apontava alta e a ação subiu.'),
        findsOneWidget,
      );
    });

    testWidgets('pregão e comparação acima de quem é dono e do preço', (
      t,
    ) async {
      await _montar(t, _fechamento('PETR4'));
      double y(Finder f) => t.getTopLeft(f).dy;
      expect(
        y(find.byKey(const Key('pregao-PETR4'))),
        lessThan(y(find.byKey(const Key('comparacao-manha-PETR4')))),
      );
      expect(
        y(find.byKey(const Key('comparacao-manha-PETR4'))),
        lessThan(y(find.text('Preço'))),
      );
    });

    for (final (tk, selo) in [
      ('VALE3', 'Não coerente'),
      ('ITUB4', 'Inconclusivo'),
      ('MGLU3', 'Inconclusivo'),
    ]) {
      testWidgets('$tk: $selo', (t) async {
        await _montar(t, _fechamento(tk));
        expect(_em('comparacao-manha-$tk', selo), findsOneWidget);
      });
    }

    testWidgets('cores da coerência no claro', (t) async {
      await _montar(t, _fechamento('PETR4'));
      expect(
        _corTexto(t, _em('comparacao-manha-PETR4', 'Coerente')),
        PaletaRelatorio.positivaTexto,
      );
      await _montar(t, _fechamento('VALE3'));
      expect(
        _corTexto(t, _em('comparacao-manha-VALE3', 'Não coerente')),
        PaletaRelatorio.negativaTexto,
      );
    });

    testWidgets('MGLU3: pregão só com a variação', (t) async {
      await _montar(t, _fechamento('MGLU3'));
      expect(find.byKey(const Key('pregao-MGLU3')), findsOneWidget);
      expect(_em('pregao-MGLU3', '▼ -1,10%'), findsOneWidget);
    });

    testWidgets('WEGE3: sem comparação com a manhã', (t) async {
      await _montar(t, _fechamento('WEGE3'));
      expect(find.byKey(const Key('pregao-WEGE3')), findsOneWidget);
      expect(find.byKey(const Key('comparacao-manha-WEGE3')), findsNothing);
      expect(find.text('Comparação com a manhã'), findsNothing);
    });

    testWidgets('abertura: sem pregão nem comparação', (t) async {
      await _montar(t, _abertura('PETR4'));
      expect(find.byKey(const Key('pregao-PETR4')), findsNothing);
      expect(find.byKey(const Key('comparacao-manha-PETR4')), findsNothing);
      expect(find.text('Pregão de hoje'), findsNothing);
    });

    testWidgets('pregão vazio some', (t) async {
      final a = _de({
        'ativos': [
          {
            'ticker': 'ZZZ3',
            'pregao': {'direcao': 'alta'},
          },
        ],
      }, 'ZZZ3');
      await _montar(t, a);
      expect(find.byKey(const Key('pregao-ZZZ3')), findsNothing);
      expect(find.text('Pregão de hoje'), findsNothing);
    });
  });

  testWidgets('preço com a variação da semana e do mês', (t) async {
    await _montar(t, _abertura('PETR4'));
    expect(find.text('Semana: +2,10%'), findsOneWidget);
    expect(find.text('Mês: −3,40%'), findsOneWidget);
    await _montar(t, _abertura('VALE3'));
    expect(find.textContaining('Semana:'), findsNothing);
    expect(find.textContaining('Mês:'), findsNothing);
  });

  testWidgets('próximos eventos', (t) async {
    await _montar(t, _abertura('PETR4'));
    expect(find.text('Próximos eventos'), findsOneWidget);
    expect(find.text('Resultado do 4º tri em 25/02/2026'), findsOneWidget);
    await _montar(t, _abertura('VALE3'));
    expect(find.text('Próximos eventos'), findsNothing);
  });

  testWidgets('ordem dos campos do relatório do ativo', (t) async {
    await _montar(t, _abertura('PETR4'));
    double y(String s) => t.getTopLeft(find.text(s)).dy;
    final ordem = [
      'Preço',
      'Notícias',
      'O que dizem os especialistas',
      'Previsões dos analistas',
      'Próximos eventos',
      'Riscos',
      'Fontes',
    ];
    for (var i = 1; i < ordem.length; i++) {
      expect(y(ordem[i]), greaterThan(y(ordem[i - 1])), reason: ordem[i]);
    }
  });

  testWidgets('tipos errados: monta sem exceção e sem os blocos', (t) async {
    final a = _de({
      'ativos': [
        {
          'ticker': 'ZZZ3',
          'pregao': 'x',
          'comparacaoManha': 5,
          'proximosEventos': 'z',
          'especialistas': {
            'previsoes': <String, Object?>{},
            'mudancasRecentes': 'y',
          },
        },
      ],
    }, 'ZZZ3');
    await _montar(t, a, tamanho: _celular);
    expect(t.takeException(), isNull);
    for (final k in [
      'pregao-ZZZ3',
      'comparacao-manha-ZZZ3',
      'previsoes-ZZZ3',
      'mudancas-ZZZ3',
      'regua-ZZZ3',
    ]) {
      expect(find.byKey(Key(k)), findsNothing, reason: k);
    }
  });

  testWidgets('v1 (26/11): nada dos blocos novos; título novo', (t) async {
    final r = Relatorio.deJson(fixtureRelatorio());
    for (final a in r.ativos) {
      await _montar(t, a);
      final tk = a.ticker;
      for (final k in [
        'previsao-$tk',
        'regua-$tk',
        'previsoes-$tk',
        'pregao-$tk',
        'comparacao-manha-$tk',
        'mudancas-$tk',
      ]) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
      // o selo do consenso só onde há dado das casas (aqui, os itens)
      expect(
        find.byKey(Key('consenso-$tk')),
        a.especialistas.temDados ? findsOneWidget : findsNothing,
        reason: tk,
      );
      expect(find.text('Especialistas'), findsNothing, reason: tk);
    }
    final taee = r.ativos.firstWhere((a) => a.ticker == 'TAEE11');
    await _montar(t, taee);
    expect(find.text('O que dizem os especialistas'), findsOneWidget);
    expect(
      _em('consenso-TAEE11', switch (consensoDe(taee.especialistas)) {
        Consenso.compra => 'Compra',
        Consenso.neutra => 'Manter',
        Consenso.venda => 'Venda',
        Consenso.dividido => 'Dividido',
        Consenso.semDados => 'Sem recomendação',
      }),
      findsOneWidget,
    );
  });

  for (final tema in TemaVisual.values) {
    for (final (nome, json) in [
      ('abertura', fixtureAberturaV2),
      ('fechamento', fixtureFechamentoV2),
    ]) {
      testWidgets('360 px sem overflow: $nome, ${tema.chave}', (t) async {
        for (final a in Relatorio.deJson(json()).ativos) {
          await _montar(t, a, tema: tema, tamanho: _celular);
          expect(t.takeException(), isNull, reason: a.ticker);
        }
      });
    }
  }
}
