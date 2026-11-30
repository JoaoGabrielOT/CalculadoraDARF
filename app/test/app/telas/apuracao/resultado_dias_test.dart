import 'dart:async';

import 'package:calculadoradarf/app/estado/estado_app.dart';
import 'package:calculadoradarf/app/regras/apresentacao.dart';
import 'package:calculadoradarf/app/regras/resultado_dia.dart';
import 'package:calculadoradarf/app/tema/cores_app.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/app/servicos/api.dart';
import 'package:calculadoradarf/app/telas/apuracao/resultado_dias.dart';
import 'package:calculadoradarf/app/telas/apuracao/tela_apuracao.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../apoio/dados_exemplo.dart';
import '../../apoio/montar.dart';
import '../../apoio/plataforma_falsa.dart';
import '../../apoio/servicos_falsos.dart';

const _pc = Size(1366, 1400);
const _celular = Size(360, 3000);

Lote _lote(
  String id,
  String ticker,
  String compra,
  double preco,
  List<Venda> v, {
  int qtd = 100,
}) => Lote(
  id: id,
  ticker: ticker,
  tipo: 'Ação',
  dataCompra: compra,
  qtd: qtd,
  preco: preco,
  vendas: v,
);

/// 05/10: duas vendas com lucro; 08/10: venda com prejuízo e day trade
/// (comprada no mesmo dia); 26/10: lucro.
Mes _mesMisto() => Mes(
  mes: '2026-10',
  lotes: [
    _lote('A', 'PETR4', '2026-10-01', 30, [
      Venda(id: 'A1', data: '2026-10-05', qtd: 20, preco: 35),
      Venda(id: 'A2', data: '2026-10-05', qtd: 10, preco: 34),
      Venda(id: 'A3', data: '2026-10-26', qtd: 10, preco: 32),
    ]),
    _lote('B', 'VALE3', '2026-10-08', 60, [
      Venda(id: 'B1', data: '2026-10-08', qtd: 50, preco: 55),
    ]),
  ],
);

Mes _mesSoLucro() => Mes(
  mes: '2026-10',
  lotes: [
    _lote('A', 'PETR4', '2026-10-01', 30, [
      Venda(id: 'A1', data: '2026-10-05', qtd: 20, preco: 35),
      Venda(id: 'A2', data: '2026-10-06', qtd: 10, preco: 34),
    ]),
  ],
);

Mes _mesUmDia() => Mes(
  mes: '2026-10',
  lotes: [
    _lote('A', 'PETR4', '2026-10-01', 30, [
      Venda(id: 'A1', data: '2026-10-05', qtd: 20, preco: 35),
    ]),
  ],
);

Mes _mesSemVendas() =>
    Mes(mes: '2026-10', lotes: [_lote('A', 'PETR4', '2026-10-01', 30, [])]);

Widget _conteudo(BuildContext c) =>
    ListView(children: const [ResultadoPorDia()]);

List<Widget> _slivers(BuildContext c) => const [ResultadoPorDia(sliver: true)];

Future<ServicosFalsos> _montar(
  WidgetTester t,
  Mes mes, {
  Size tamanho = _pc,
  String? amigo,
  ServicosFalsos? servicos,
  TemaVisual tema = TemaVisual.claro,
}) async {
  final s = servicos ?? ServicosFalsos();
  s.visoes[mes.mes] = visaoExemplo(mes, amigo: amigo);
  await montarApp(
    t,
    servicos: s,
    plataforma: PlataformaFalsa(windows: tamanho == _pc),
    tamanho: tamanho,
    tema: tema,
    tela: TelaApuracao(conteudo: _conteudo, sliversCompactos: _slivers),
  );
  await t.pumpAndSettle();
  return s;
}

ResumoDias _resumo(Mes m) => resumirPorDia(apurar(m).ops);

String _mesCartao(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('contagem-resultado-dia'))).data!;

final _diaTrade = find.descendant(
  of: find.byType(ResultadoPorDia),
  matching: find.textContaining('day trade'),
);

String _ddmm(String iso) => fmtData(iso).substring(0, 5);

void main() {
  for (final (nome, tamanho) in [('PC', _pc), ('celular', _celular)]) {
    group(nome, () {
      testWidgets('título, uma linha por dia e rodapé com os totais', (
        t,
      ) async {
        await _montar(t, _mesMisto(), tamanho: tamanho);
        final r = _resumo(_mesMisto());
        expect(r.dias, hasLength(3));
        expect(find.text('Resultado por dia'), findsOneWidget);
        expect(_mesCartao(t), '10/2026');
        for (final d in r.dias) {
          expect(find.byKey(Key('dia-${d.data}')), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(Key('dia-${d.data}')),
              matching: find.text(textoResultado(d.liquido, null)),
            ),
            findsOneWidget,
          );
        }
        expect(
          find.descendant(
            of: find.byKey(const Key('dia-2026-10-05')),
            matching: find.textContaining('2 vendas'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('dia-2026-10-26')),
            matching: find.textContaining('1 venda'),
          ),
          findsOneWidget,
        );
        expect(find.text('Total do mês (após taxas)'), findsOneWidget);
        expect(
          t.widget<Text>(find.byKey(const Key('total-resultado-dia'))).data,
          textoResultado(r.total, null),
        );
        expect(
          t
              .widget<Text>(find.byKey(const Key('conferencia-resultado-dia')))
              .data,
          'Bruto ${brl(r.bruto)} - taxas ${brl(r.taxas)} = ${brl(r.total)}',
        );
        expect(
          find.text('${r.positivos} dias no azul · ${r.negativos} no vermelho'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Melhor dia ${_ddmm(r.melhor!.data)} '
            '${brlComSinal(r.melhor!.liquido)} · '
            'Pior dia ${_ddmm(r.pior!.data)} '
            '${brlComSinal(r.pior!.liquido)}',
          ),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      });

      testWidgets('day trade marcado só no dia certo', (t) async {
        await _montar(t, _mesMisto(), tamanho: tamanho);
        expect(
          find.descendant(
            of: find.byKey(const Key('dia-2026-10-08')),
            matching: find.textContaining(' · day trade'),
          ),
          findsOneWidget,
        );
        expect(_diaTrade, findsOneWidget);
      });

      testWidgets('tocar no dia mostra as vendas e tocar de novo recolhe', (
        t,
      ) async {
        await _montar(t, _mesMisto(), tamanho: tamanho);
        expect(find.byKey(const Key('vendas-dia-2026-10-05')), findsNothing);
        await t.tap(find.byKey(const Key('dia-2026-10-05')));
        await t.pumpAndSettle();
        final detalhe = find.byKey(const Key('vendas-dia-2026-10-05'));
        expect(detalhe, findsOneWidget);
        final ops = _resumo(_mesMisto()).dias.first.ops;
        expect(ops, hasLength(2));
        expect(
          find.descendant(of: detalhe, matching: find.textContaining('PETR4')),
          findsNWidgets(2),
        );
        expect(
          find.descendant(of: detalhe, matching: find.textContaining('20 un.')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: detalhe,
            matching: find.text(brlComSinal(ops.first.liquido)),
          ),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('dia-2026-10-05')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('vendas-dia-2026-10-05')), findsNothing);
      });

      testWidgets('valor grande com day trade não estoura a linha', (t) async {
        final m = Mes(
          mes: '2026-10',
          lotes: [
            _lote('G', 'PETR4', '2026-10-08', 30, [
              Venda(id: 'G1', data: '2026-10-08', qtd: 100000, preco: 29.9),
            ], qtd: 100000),
          ],
        );
        await _montar(t, m, tamanho: tamanho);
        final d = _resumo(m).dias.single;
        expect(d.liquido, lessThan(-1000));
        expect(_diaTrade, findsOneWidget);
        expect(t.takeException(), isNull);
      });
    });
  }

  testWidgets('venda de vários lotes: 1 venda, 1 linha com a qtd somada', (
    t,
  ) async {
    final m = Mes(
      mes: '2026-10',
      lotes: [
        _lote('A', 'ITUB4', '2026-10-02', 30, [
          Venda(id: 'G1.1', data: '2026-10-03', qtd: 10, preco: 31),
        ], qtd: 10),
        _lote('B', 'ITUB4', '2026-10-02', 28, [
          Venda(id: 'G1.2', data: '2026-10-03', qtd: 6, preco: 31),
        ], qtd: 6),
        _lote('C', 'VALE3', '2026-10-01', 60, [
          Venda(id: 'V9', data: '2026-10-03', qtd: 5, preco: 61),
        ], qtd: 5),
      ],
    );
    await _montar(t, m);
    final dia = find.byKey(const Key('dia-2026-10-03'));
    expect(
      find.descendant(of: dia, matching: find.textContaining('2 vendas')),
      findsOneWidget,
    );
    await t.tap(dia);
    await t.pumpAndSettle();
    final detalhe = find.byKey(const Key('vendas-dia-2026-10-03'));
    expect(
      find.descendant(of: detalhe, matching: find.text('ITUB4 · 16 un.')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detalhe, matching: find.textContaining('ITUB4')),
      findsOneWidget,
    );
  });

  for (final tema in [
    TemaVisual.carteira,
    TemaVisual.claro,
    TemaVisual.terminal,
    TemaVisual.moderno,
  ]) {
    testWidgets('linha do dia é clicável (${tema.chave}): cursor de mão e '
        'realce visível ao passar o mouse', (t) async {
      await _montar(t, _mesMisto(), tema: tema);
      final linha = find.byKey(const Key('dia-2026-10-05'));
      final ink = t.widget<InkWell>(linha);
      expect(ink.mouseCursor, SystemMouseCursors.click);
      final cores = CoresApp.de(t.element(linha));
      final realce = ink.hoverColor!;
      // o realce sobre o cartão tem de mudar a cor do fundo de forma visível
      final sobre = Color.alphaBlend(realce, cores.cartao);
      expect(sobre, isNot(cores.cartao));
      expect(
        (sobre.computeLuminance() - cores.cartao.computeLuminance()).abs(),
        greaterThan(0.01),
      );
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(t.getCenter(linha));
      await t.pumpAndSettle();
      final material = find
          .ancestor(of: linha, matching: find.byType(Material))
          .first;
      expect(t.renderObject(material), paints..rrect(color: realce));
    });
  }

  testWidgets('só dias no azul: sem "Pior dia" nem "no vermelho"', (t) async {
    await _montar(t, _mesSoLucro());
    expect(find.text('2 dias no azul'), findsOneWidget);
    expect(find.textContaining('no vermelho'), findsNothing);
    expect(find.textContaining('Pior dia'), findsNothing);
    expect(find.textContaining('Melhor dia'), findsOneWidget);
  });

  testWidgets('um dia só: sem melhor nem pior', (t) async {
    await _montar(t, _mesUmDia());
    expect(find.text('1 dia no azul'), findsOneWidget);
    expect(find.textContaining('Melhor dia'), findsNothing);
    expect(find.textContaining('Pior dia'), findsNothing);
  });

  testWidgets('mês sem vendas mostra o estado vazio', (t) async {
    await _montar(t, _mesSemVendas());
    expect(find.text('Resultado por dia'), findsOneWidget);
    expect(find.text('Nenhuma venda neste mês.'), findsOneWidget);
    expect(find.text('Total do mês (após taxas)'), findsNothing);
  });

  testWidgets('sem visão (mês ainda carregando) não desenha nada', (t) async {
    final s = ServicosFalsos();
    final espera = Completer<VisaoMes>();
    await _montar(t, _mesMisto(), servicos: s);
    expect(find.text('Resultado por dia'), findsOneWidget);
    s.carregarMesFn = (mes, amigo) => espera.future;
    Provider.of<EstadoApp>(
      t.element(find.byType(TelaApuracao)),
      listen: false,
    ).trocarMes('2026-09');
    await t.pump();
    expect(find.text('Resultado por dia'), findsNothing);
    espera.complete(visaoExemplo(mesFechadoExemplo()));
    await t.pumpAndSettle();
    expect(find.text('Resultado por dia'), findsOneWidget);
  });

  testWidgets('trocar o mês atualiza o cartão', (t) async {
    final s = ServicosFalsos();
    s.visoes['2026-09'] = visaoExemplo(mesFechadoExemplo());
    await _montar(t, _mesMisto(), servicos: s);
    expect(_mesCartao(t), '10/2026');
    Provider.of<EstadoApp>(
      t.element(find.byType(TelaApuracao)),
      listen: false,
    ).trocarMes('2026-09');
    await t.pumpAndSettle();
    expect(_mesCartao(t), '09/2026');
    expect(find.byKey(const Key('dia-2026-09-18')), findsOneWidget);
    expect(find.byKey(const Key('dia-2026-10-05')), findsNothing);
  });

  testWidgets('visão de amigo mostra o cartão', (t) async {
    await _montar(t, _mesMisto(), amigo: 'ana');
    expect(find.text('Resultado por dia'), findsOneWidget);
    expect(find.byKey(const Key('dia-2026-10-05')), findsOneWidget);
  });
}
