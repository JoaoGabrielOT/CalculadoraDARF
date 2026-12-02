import 'package:calculadoradarf/app/componentes/cartao.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/app/telas/relatorios/cartao_ativo.dart';
import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/vista_relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/destaques.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _celularAlto = Size(360, 20000);
const _celular = Size(360, 800);
const _pcAlto = Size(1366, 20000);
const _pc = Size(1366, 900);

Relatorio _fixture() => Relatorio.deJson(fixtureRelatorio());
Relatorio _guia() => Relatorio.deJson(fixtureRelatorioGuia());

Widget _vista(Relatorio r, {void Function(AtivoRelatorio)? aoVerNoRadar}) =>
    VistaRelatorio(
      relatorio: r,
      aoAbrirLink: (_) {},
      aoVerNoRadar: aoVerNoRadar,
    );

Finder _vertical() => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

Finder _card(String tk) => find.byKey(Key('grade-$tk'));

final _cards = find.byWidgetPredicate(
  (w) =>
      w is Cartao &&
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('grade-'),
);

/// Tickers dos cards na ordem de leitura (linha, depois coluna).
List<String> _ordem(WidgetTester t) {
  final pos =
      [
        for (final e in _cards.evaluate())
          (
            (e.widget.key! as ValueKey<String>).value.substring(6),
            t.getTopLeft(find.byWidget(e.widget)),
          ),
      ]..sort((a, b) {
        final dy = a.$2.dy.compareTo(b.$2.dy);
        return dy != 0 ? dy : a.$2.dx.compareTo(b.$2.dx);
      });
  return [for (final p in pos) p.$1];
}

Finder _em(String tk, Finder f) => find.descendant(of: _card(tk), matching: f);

final _aberto = find.byKey(const Key('relatorio-ativo'));
final _paginas = find.byKey(const Key('ativo-paginas'));
final _verNoRadar = find.byKey(const Key('ativo-radar'));

/// Desliza o relatório aberto: para a esquerda (dx < 0) vem o próximo.
Future<void> _deslizar(WidgetTester t, double dx) async {
  await t.fling(_paginas, Offset(dx, 0), 1500);
  await t.pumpAndSettle();
}

/// O ticker no título do relatório aberto (o cartão não repete o ticker).
Finder _titulo(String tk) =>
    find.descendant(of: _aberto, matching: find.text(tk));

Future<void> _abrir(WidgetTester t, String tk) async {
  final card = _card(tk);
  await t.scrollUntilVisible(
    card,
    300,
    scrollable: _vertical().first,
    maxScrolls: 200,
  );
  await t.pumpAndSettle();
  await t.tap(card);
  await t.pumpAndSettle();
}

/// O IconButton do `BotaoIcone` com este tooltip.
IconButton _botao(WidgetTester t, String tooltip) => t.widget<IconButton>(
  find.descendant(
    of: find.byTooltip(tooltip),
    matching: find.byType(IconButton),
  ),
);

void main() {
  group('grade', () {
    testWidgets('360 px: 3 colunas da mesma largura e altura na linha', (
      t,
    ) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _celularAlto);
      final ordem = _ordem(t);
      expect(ordem, hasLength(22));
      final r = [for (final tk in ordem.take(4)) t.getRect(_card(tk))];
      expect(r[1].top, r[0].top);
      expect(r[2].top, r[0].top);
      expect(r[3].top, greaterThan(r[0].bottom));
      for (final x in r.skip(1).take(2)) {
        expect(x.width, moreOrLessEquals(r[0].width, epsilon: 0.01));
        expect(x.height, moreOrLessEquals(r[0].height, epsilon: 0.01));
      }
      expect(r[0].width, lessThan(120));
      expect(t.takeException(), isNull);
    });

    testWidgets('1366 px: várias colunas iguais, cada uma com 200 px ou mais', (
      t,
    ) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
      final ordem = _ordem(t);
      final primeira = t.getRect(_card(ordem.first)).top;
      final linha = [
        for (final tk in ordem)
          if (t.getRect(_card(tk)).top == primeira) t.getRect(_card(tk)),
      ];
      expect(linha.length, greaterThanOrEqualTo(4));
      for (final x in linha) {
        expect(x.width, moreOrLessEquals(linha.first.width, epsilon: 0.01));
        expect(x.width, greaterThanOrEqualTo(200));
        // com 400 px caberia mais uma coluna
        expect(x.width, lessThan(400));
      }
    });

    testWidgets('ordem de ordenarParaExibicao', (t) async {
      final r = _fixture();
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      expect(_ordem(t), [
        for (final a in ordenarParaExibicao(r.ativos)) a.ticker,
      ]);
    });

    testWidgets('a grade fica na seção Ativos, sem os relatórios completos', (
      t,
    ) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
      expect(
        find.descendant(
          of: find.byKey(const Key('secao-h')),
          matching: find.text('Ativos'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('cartao-TAEE11')), findsNothing);
      expect(find.text('Quem é dono'), findsNothing);
    });
  });

  group('card', () {
    // um ativo com variação no preço, na ordem da fixture
    AtivoRelatorio comVariacao(Relatorio r) =>
        r.ativos.firstWhere((a) => a.preco?.variacao != null);

    testWidgets('celular: ticker, variação colorida e selo da leitura', (
      t,
    ) async {
      final r = _fixture();
      final a = comVariacao(r);
      await montarComponente(t, _vista(r), tamanho: _celularAlto);
      final tk = a.ticker;
      expect(_em(tk, find.text(tk)), findsOneWidget);
      final variacao = _em(
        tk,
        find.text(textoVariacao(a.preco!.variacao!, a.preco!.direcao)),
      );
      expect(variacao, findsOneWidget);
      final ctx = t.element(variacao);
      expect(
        t.widget<Text>(variacao).style?.color,
        corDirecao(ctx, a.preco!.direcao),
      );
      final selo = _em(tk, find.byType(SeloLeitura));
      expect(selo, findsOneWidget);
      expect(t.widget<SeloLeitura>(selo).leitura, a.leitura);
      // no celular, sem empresa, preço nem consenso
      if (a.empresa case final e?) expect(_em(tk, find.text(e)), findsNothing);
      expect(_em(tk, find.text(a.preco!.texto!)), findsNothing);
      expect(_em(tk, find.textContaining('Maioria')), findsNothing);
      // ticker e variação numa linha, com reticências
      for (final f in [_em(tk, find.text(tk)), variacao]) {
        final w = t.widget<Text>(f);
        expect(w.maxLines, 1);
        expect(w.overflow, TextOverflow.ellipsis);
      }
    });

    testWidgets('PC: mais empresa (1 linha), último preço e consenso', (
      t,
    ) async {
      final r = _fixture();
      final a = r.ativos.firstWhere((a) => a.ticker == 'TAEE11');
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      final empresa = _em('TAEE11', find.text(a.empresa!));
      expect(empresa, findsOneWidget);
      expect(t.widget<Text>(empresa).maxLines, 1);
      expect(t.widget<Text>(empresa).overflow, TextOverflow.ellipsis);
      expect(_em('TAEE11', find.text(a.preco!.texto!)), findsOneWidget);
      expect(_em('TAEE11', find.byType(SeloLeitura)), findsOneWidget);
    });

    testWidgets('PC: textos do consenso', (t) async {
      Map<String, Object?> ativo(String tk, String consenso) => {
        'ticker': tk,
        'leitura': 'neutra',
        'especialistas': {'consenso': consenso},
      };
      await montarComponente(
        t,
        _vista(
          Relatorio.deJson({
            'ativos': [
              ativo('AAAA3', 'compra'),
              ativo('BBBB3', 'dividido'),
              ativo('CCCC3', 'sem_dados'),
              ativo('DDDD3', 'venda'),
              ativo('EEEE3', 'neutra'),
            ],
          }),
        ),
        tamanho: _pcAlto,
      );
      expect(_em('AAAA3', find.text('Maioria compra')), findsOneWidget);
      expect(_em('BBBB3', find.text('Opiniões divididas')), findsOneWidget);
      expect(_em('CCCC3', find.text('Sem análise')), findsOneWidget);
      expect(_em('DDDD3', find.text('Maioria venda')), findsOneWidget);
      expect(_em('EEEE3', find.text('Maioria neutra')), findsOneWidget);
    });

    testWidgets('destaque: estrela e a borda verde de hoje', (t) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
      expect(find.byKey(const Key('estrela-grade-RENT3')), findsOneWidget);
      expect(find.byKey(const Key('estrela-grade-TAEE11')), findsNothing);
      Finder borda(String tk) => _em(
        tk,
        find.byWidgetPredicate((w) {
          if (w is! DecoratedBox) return false;
          final d = w.decoration;
          final b = d is BoxDecoration ? d.border : null;
          return b is Border &&
              b.top.width == 2 &&
              b.top.color == PaletaRelatorio.positivaTexto;
        }),
      );
      expect(borda('RENT3'), findsOneWidget);
      expect(borda('TAEE11'), findsNothing);
    });

    testWidgets('ticker repetido não quebra a grade', (t) async {
      final item = {'ticker': 'DUPL3', 'leitura': 'positiva'};
      await montarComponente(
        t,
        _vista(
          Relatorio.deJson({
            'ativos': [item, item],
          }),
        ),
        tamanho: _pcAlto,
      );
      expect(t.takeException(), isNull);
      expect(_card('DUPL3'), findsNWidgets(2));
    });
  });

  group('filtros', () {
    final campo = find.byKey(const Key('filtro-busca'));

    testWidgets('a busca reduz a grade', (t) async {
      await montarComponente(t, _vista(_guia()), tamanho: _celularAlto);
      expect(_cards, findsNWidgets(23));
      await t.enterText(campo, 'itau');
      await t.pumpAndSettle();
      expect(_card('RURA11'), findsOneWidget);
      expect(_card('PETR4'), findsNothing);
      expect(_cards, findsNWidgets(1));
    });

    testWidgets('o chip de leitura reduz a grade', (t) async {
      final r = _guia();
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      await t.tap(find.byKey(const Key('chip-leitura-negativa')));
      await t.pumpAndSettle();
      final negativas = [
        for (final a in ordenarParaExibicao(r.ativos))
          if (a.leitura == Leitura.negativa) a.ticker,
      ];
      expect(_ordem(t), negativas);
    });

    testWidgets('nada passa: mensagem e grade vazia', (t) async {
      await montarComponente(t, _vista(_guia()), tamanho: _celularAlto);
      await t.enterText(campo, 'zzzz');
      await t.pumpAndSettle();
      expect(find.text('Nenhum ativo com esses filtros'), findsOneWidget);
      expect(_cards, findsNothing);
    });
  });

  group('abrir', () {
    testWidgets('celular: tela cheia com o ativo certo e voltar', (t) async {
      final r = _fixture();
      final a = r.ativos.firstWhere((a) => a.ticker == 'TAEE11');
      await montarComponente(t, _vista(r), tamanho: _celular);
      await _abrir(t, 'TAEE11');
      expect(_aberto, findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byKey(const Key('cartao-TAEE11')), findsOneWidget);
      expect(
        find.descendant(of: _aberto, matching: find.text('TAEE11')),
        findsWidgets,
      );
      expect(
        find.descendant(of: _aberto, matching: find.text(a.empresa!)),
        findsOneWidget,
      );
      // o relatório ocupa a tela toda
      expect(t.getSize(_aberto).width, 360);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(_aberto, findsNothing);
      expect(_card('TAEE11'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('PC: janela grande e Fechar volta à grade', (t) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _pc);
      await _abrir(t, 'TAEE11');
      expect(find.byType(Dialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byKey(const Key('cartao-TAEE11')),
        ),
        findsOneWidget,
      );
      expect(t.getSize(_aberto).width, greaterThanOrEqualTo(720));
      await t.tap(find.byTooltip('Fechar'));
      await t.pumpAndSettle();
      expect(_aberto, findsNothing);
      expect(_card('TAEE11'), findsOneWidget);
    });

    testWidgets('as abas e os especialistas do relatório de hoje', (t) async {
      await montarComponente(t, _vista(_guia()), tamanho: _pc);
      await _abrir(t, 'BPAC11');
      expect(find.byKey(const Key('abas-BPAC11')), findsOneWidget);
      expect(find.byKey(const Key('regua-BPAC11')), findsOneWidget);
      expect(find.byKey(const Key('graficos-BPAC11')), findsNothing);
    });

    for (final tamanho in [_celular, _pc]) {
      testWidgets('‹ › navegam na ordem e param nas pontas '
          '(${tamanho.width.toInt()} px)', (t) async {
        final r = _fixture();
        final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
        await montarComponente(t, _vista(r), tamanho: tamanho);
        await _abrir(t, ordem.first);
        expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
        expect(_botao(t, 'Ativo anterior').onPressed, isNull);
        expect(_botao(t, 'Próximo ativo').onPressed, isNotNull);
        await t.tap(find.byTooltip('Próximo ativo'));
        await t.pumpAndSettle();
        expect(find.byKey(Key('cartao-${ordem[1]}')), findsOneWidget);
        expect(find.byKey(Key('cartao-${ordem.first}')), findsNothing);
        await t.tap(find.byTooltip('Ativo anterior'));
        await t.pumpAndSettle();
        expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
        for (var i = 1; i < ordem.length; i++) {
          await t.tap(find.byTooltip('Próximo ativo'));
          await t.pumpAndSettle();
        }
        expect(find.byKey(Key('cartao-${ordem.last}')), findsOneWidget);
        expect(_botao(t, 'Próximo ativo').onPressed, isNull);
        expect(_botao(t, 'Ativo anterior').onPressed, isNotNull);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('‹ › seguem os filtros da grade', (t) async {
      final r = _guia();
      await montarComponente(t, _vista(r), tamanho: _pc);
      final chip = find.byKey(const Key('chip-leitura-negativa'));
      await t.scrollUntilVisible(chip, 300, scrollable: _vertical().first);
      await t.pumpAndSettle();
      await t.tap(chip);
      await t.pumpAndSettle();
      final ordem = _ordem(t);
      expect(ordem.length, greaterThanOrEqualTo(2));
      await _abrir(t, ordem[0]);
      await t.tap(find.byTooltip('Próximo ativo'));
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem[1]}')), findsOneWidget);
      for (var i = 2; i < ordem.length; i++) {
        await t.tap(find.byTooltip('Próximo ativo'));
        await t.pumpAndSettle();
      }
      expect(_botao(t, 'Próximo ativo').onPressed, isNull);
    });

    testWidgets('PC: ← → navegam e Esc fecha', (t) async {
      final r = _fixture();
      final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
      await montarComponente(t, _vista(r), tamanho: _pc);
      await _abrir(t, ordem.first);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem[1]}')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
      // na ponta, ← não faz nada
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(_aberto, findsNothing);
    });
  });

  group('deslizar', () {
    for (final tamanho in [_celular, _pc]) {
      final px = tamanho.width.toInt();
      testWidgets('para a esquerda vem o próximo; na ponta não dá a volta '
          '($px px)', (t) async {
        final r = _fixture();
        final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
        await montarComponente(t, _vista(r), tamanho: tamanho);
        await _abrir(t, ordem.first);
        // o primeiro não tem anterior: deslizar para a direita não muda nada
        await _deslizar(t, 200);
        expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
        expect(_titulo(ordem.first), findsOneWidget);
        await _deslizar(t, -200);
        expect(find.byKey(Key('cartao-${ordem[1]}')), findsOneWidget);
        expect(find.byKey(Key('cartao-${ordem.first}')), findsNothing);
        expect(_titulo(ordem[1]), findsOneWidget);
        expect(_botao(t, 'Ativo anterior').onPressed, isNotNull);
        // ‹ › seguem a página em que o gesto parou
        await t.tap(find.byTooltip('Ativo anterior'));
        await t.pumpAndSettle();
        expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
        expect(_titulo(ordem.first), findsOneWidget);
        expect(_botao(t, 'Ativo anterior').onPressed, isNull);
        await t.tap(find.byTooltip('Próximo ativo'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Próximo ativo'));
        await t.pumpAndSettle();
        expect(find.byKey(Key('cartao-${ordem[2]}')), findsOneWidget);
        await _deslizar(t, 200);
        expect(find.byKey(Key('cartao-${ordem[1]}')), findsOneWidget);
        expect(_titulo(ordem[1]), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('no último, deslizar para a esquerda não dá a volta '
          '($px px)', (t) async {
        final r = _fixture();
        final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
        await montarComponente(t, _vista(r), tamanho: tamanho);
        await _abrir(t, ordem.last);
        await _deslizar(t, -200);
        expect(find.byKey(Key('cartao-${ordem.last}')), findsOneWidget);
        expect(_botao(t, 'Próximo ativo').onPressed, isNull);
      });
    }

    testWidgets('PC: ← → continuam navegando depois do gesto', (t) async {
      final r = _fixture();
      final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
      await montarComponente(t, _vista(r), tamanho: _pc);
      await _abrir(t, ordem.first);
      await _deslizar(t, -200);
      expect(find.byKey(Key('cartao-${ordem[1]}')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem[2]}')), findsOneWidget);
      expect(_titulo(ordem[2]), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem.first}')), findsOneWidget);
      expect(_titulo(ordem.first), findsOneWidget);
    });

    testWidgets('a rolagem vertical do relatório continua', (t) async {
      await montarComponente(t, _vista(_guia()), tamanho: _celular);
      await _abrir(t, 'BPAC11');
      final vertical = find.descendant(
        of: _paginas,
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      expect(vertical, findsOneWidget);
      final posicao = t.state<ScrollableState>(vertical).position;
      expect(posicao.pixels, 0);
      await t.drag(vertical, const Offset(0, -300));
      await t.pumpAndSettle();
      expect(posicao.pixels, greaterThan(0));
      expect(find.byKey(const Key('cartao-BPAC11')), findsOneWidget);
    });
  });

  group('Ver no Radar', () {
    testWidgets('sem quem receba o pedido, o botão não aparece', (t) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _pc);
      await _abrir(t, 'TAEE11');
      expect(_verNoRadar, findsNothing);
    });

    for (final tamanho in [_celular, _pc]) {
      testWidgets('fecha o relatório e pede o ativo da página '
          '(${tamanho.width.toInt()} px)', (t) async {
        final r = _fixture();
        final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
        final pedidos = <String>[];
        await montarComponente(
          t,
          _vista(r, aoVerNoRadar: (a) => pedidos.add(a.ticker)),
          tamanho: tamanho,
        );
        await _abrir(t, ordem.first);
        // no celular só o ícone (com a dica); no PC, o botão com o texto
        expect(
          tamanho == _pc
              ? find.text('Ver no Radar')
              : find.byTooltip('Ver no Radar'),
          findsOneWidget,
        );
        await _deslizar(t, -200);
        await t.tap(_verNoRadar);
        await t.pumpAndSettle();
        expect(pedidos, [ordem[1]]);
        expect(_aberto, findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('sem overflow', () {
    for (final largura in [360.0, 840.0, 1366.0]) {
      for (final tema in [TemaVisual.claro, TemaVisual.terminal]) {
        testWidgets('${largura.toInt()} px, tema ${tema.chave}', (t) async {
          for (final r in [_fixture(), _guia()]) {
            await montarComponente(
              t,
              _vista(r),
              tamanho: Size(largura, 20000),
              tema: tema,
            );
            expect(t.takeException(), isNull);
          }
          // e o relatório aberto
          await montarComponente(
            t,
            _vista(_guia(), aoVerNoRadar: (_) {}),
            tamanho: Size(largura, 800),
            tema: tema,
          );
          await _abrir(t, 'BPAC11');
          expect(_aberto, findsOneWidget);
          expect(_verNoRadar, findsOneWidget);
          expect(t.takeException(), isNull);
        });
      }
    }

    testWidgets('320 px: relatório aberto com título, Ver no Radar e ‹ ›', (
      t,
    ) async {
      for (final tema in [TemaVisual.claro, TemaVisual.terminal]) {
        await montarComponente(
          t,
          _vista(_guia(), aoVerNoRadar: (_) {}),
          tamanho: const Size(320, 640),
          tema: tema,
        );
        await _abrir(t, 'BPAC11');
        expect(_aberto, findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(_verNoRadar, findsOneWidget);
        expect(find.byTooltip('Próximo ativo'), findsOneWidget);
        expect(t.takeException(), isNull);
        // o título não some atrás dos botões
        final titulo = t.getRect(_titulo('BPAC11'));
        expect(titulo.width, greaterThan(40));
        expect(titulo.right, lessThanOrEqualTo(t.getRect(_verNoRadar).left));
        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();
      }
    });

    testWidgets('textos longos no card de 360 px', (t) async {
      await montarComponente(
        t,
        _vista(
          Relatorio.deJson({
            'ativos': [
              {
                'ticker': 'TICKERMUITOLONGO11',
                'empresa': 'Uma empresa com um nome comprido demais para caber',
                'leitura': 'negativa',
                'preco': {
                  'texto': 'R\$ 123.456,78',
                  'variacao': '-123,45%',
                  'direcao': 'queda',
                },
              },
            ],
          }),
        ),
        tamanho: _celularAlto,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('leitor de tela e foco', () {
    testWidgets('celular: o card é um botão com ticker, leitura, destaque e '
        'variação', (t) async {
      final semantica = t.ensureSemantics();
      await montarComponente(t, _vista(_fixture()), tamanho: _celularAlto);
      expect(
        find.bySemanticsLabel('RENT3, Positiva, em destaque'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('EMBJ3, Mista, variação -4,00%'),
        findsOneWidget,
      );
      final no = t.getSemantics(
        find.bySemanticsLabel('RENT3, Positiva, em destaque'),
      );
      expect(no.flagsCollection.isButton, isTrue);
      // a ★ e os textos do card não são lidos à parte
      expect(no.childrenCount, 0);
      semantica.dispose();
    });

    testWidgets('PC: o rótulo inclui empresa, preço e consenso', (t) async {
      final semantica = t.ensureSemantics();
      await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
      expect(
        find.bySemanticsLabel(
          'RENT3, Positiva, em destaque, Localiza Rent a Car S.A., '
          'R\$ 29,58, Maioria compra',
        ),
        findsOneWidget,
      );
      semantica.dispose();
    });

    testWidgets('tocar pelo leitor de tela abre o ativo', (t) async {
      final semantica = t.ensureSemantics();
      await montarComponente(t, _vista(_fixture()), tamanho: _celularAlto);
      t.semantics.tap(find.semantics.byLabel('RENT3, Positiva, em destaque'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('cartao-RENT3')), findsOneWidget);
      semantica.dispose();
    });

    testWidgets('PC: com o foco no › da penúltima posição, ← volta depois de '
        'chegar à ponta', (t) async {
      final r = _fixture();
      final ordem = [for (final a in ordenarParaExibicao(r.ativos)) a.ticker];
      final n = ordem.length;
      await montarComponente(t, _vista(r), tamanho: _pc);
      await _abrir(t, ordem.first);
      for (var i = 0; i < n - 2; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
      }
      expect(find.byKey(Key('cartao-${ordem[n - 2]}')), findsOneWidget);
      // foco no botão › e Enter: chega ao último, e o botão se desabilita
      Focus.of(
        t.element(
          find.descendant(
            of: find.byTooltip('Próximo ativo'),
            matching: find.byType(Icon),
          ),
        ),
      ).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem.last}')), findsOneWidget);
      expect(_botao(t, 'Próximo ativo').onPressed, isNull);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await t.pumpAndSettle();
      expect(find.byKey(Key('cartao-${ordem[n - 2]}')), findsOneWidget);
    });

    testWidgets('fora do relatório aberto, o cartão mantém o ticker', (
      t,
    ) async {
      final a = _fixture().ativos.firstWhere((a) => a.ticker == 'TAEE11');
      await montarComponente(
        t,
        SingleChildScrollView(child: CartaoAtivo(a, aoAbrirLink: (_) {})),
        tamanho: _celular,
      );
      expect(find.text('TAEE11'), findsOneWidget);
    });

    testWidgets('relatório aberto: o ticker aparece só no título', (t) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _celular);
      await _abrir(t, 'TAEE11');
      expect(
        find.descendant(of: _aberto, matching: find.text('TAEE11')),
        findsOneWidget,
      );
      // o selo da leitura e a descrição continuam no cartão
      final cartao = find.byKey(const Key('cartao-TAEE11'));
      expect(
        find.descendant(
          of: cartao,
          matching: find.byWidgetPredicate(
            (w) => w is SeloLeitura && w.texto == null,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cartao,
          matching: find.text('Taesa · transmissão de energia'),
        ),
        findsOneWidget,
      );
    });
  });

  group('card de trading', () {
    Relatorio v3() => Relatorio.deJson(fixtureAberturaV3());

    Color? corDe(WidgetTester t, Finder f) => t.widget<Text>(f).style?.color;

    testWidgets('PETR4: fechamento, variação, tendência, IFR e alertas', (
      t,
    ) async {
      await montarComponente(t, _vista(v3()), tamanho: _celularAlto);
      expect(_em('PETR4', find.text('R\$ 38,50')), findsOneWidget);
      final variacao = _em('PETR4', find.text('▲ +1,20%'));
      expect(variacao, findsOneWidget);
      expect(
        corDe(t, variacao),
        corDirecao(t.element(variacao), Direcao.alta),
      );
      expect(find.byKey(const Key('grade-variacao-PETR4')), findsOneWidget);
      expect(_em('PETR4', find.text('↗ Alta')), findsOneWidget);
      expect(find.byKey(const Key('grade-tendencia-PETR4')), findsOneWidget);
      final ifr = _em('PETR4', find.text('IFR 27,8'));
      expect(ifr, findsOneWidget);
      expect(
        corDe(t, ifr),
        corLeitura(t.element(ifr), Leitura.positiva),
      );
      expect(find.byKey(const Key('grade-ifr-PETR4')), findsOneWidget);
      expect(_em('PETR4', find.text('2 alertas')), findsOneWidget);
      expect(find.byKey(const Key('grade-alertas-PETR4')), findsOneWidget);
      // o selo da leitura sai do card de trading
      expect(_em('PETR4', find.byType(SeloLeitura)), findsNothing);
    });

    testWidgets('VALE3: IFR sobrecomprado na cor negativa, tendência de baixa, '
        '1 alerta', (t) async {
      await montarComponente(t, _vista(v3()), tamanho: _celularAlto);
      final ifr = _em('VALE3', find.text('IFR 74,1'));
      expect(ifr, findsOneWidget);
      expect(corDe(t, ifr), corLeitura(t.element(ifr), Leitura.negativa));
      expect(_em('VALE3', find.text('↘ Baixa')), findsOneWidget);
      expect(_em('VALE3', find.text('1 alerta')), findsOneWidget);
      expect(_em('VALE3', find.text('▼ −2,40%')), findsOneWidget);
    });

    testWidgets('WEGE3: IFR neutro sem linha de alertas; RURA11 sem tendência', (
      t,
    ) async {
      await montarComponente(t, _vista(v3()), tamanho: _celularAlto);
      final ifr = _em('WEGE3', find.text('IFR 50,0'));
      expect(ifr, findsOneWidget);
      expect(corDe(t, ifr), corLeitura(t.element(ifr), Leitura.neutra));
      expect(find.byKey(const Key('grade-alertas-WEGE3')), findsNothing);
      expect(find.byKey(const Key('grade-alertas-ITUB4')), findsNothing);
      expect(find.byKey(const Key('grade-tendencia-RURA11')), findsNothing);
      expect(find.byKey(const Key('grade-tendencia-WEGE3')), findsOneWidget);
    });

    testWidgets('MGLU3 sem trading: card antigo com o selo da leitura', (
      t,
    ) async {
      await montarComponente(t, _vista(v3()), tamanho: _celularAlto);
      expect(_em('MGLU3', find.byType(SeloLeitura)), findsOneWidget);
      expect(find.byKey(const Key('grade-ifr-MGLU3')), findsNothing);
      expect(find.byKey(const Key('grade-tendencia-MGLU3')), findsNothing);
      expect(find.byKey(const Key('grade-alertas-MGLU3')), findsNothing);
      expect(_em('MGLU3', find.text('+5,10%')), findsOneWidget);
    });

    testWidgets('relatório v2: nenhum card muda', (t) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _celularAlto);
      for (final tk in _ordem(t)) {
        expect(find.byKey(Key('grade-ifr-$tk')), findsNothing);
        expect(find.byKey(Key('grade-tendencia-$tk')), findsNothing);
        expect(find.byKey(Key('grade-alertas-$tk')), findsNothing);
        expect(_em(tk, find.byType(SeloLeitura)), findsOneWidget);
      }
    });

    testWidgets('Semantics do PETR4 traz IFR e alertas', (t) async {
      final h = t.ensureSemantics();
      await montarComponente(t, _vista(v3()), tamanho: _celularAlto);
      final rotulo = t
          .getSemantics(find.bySemanticsLabel(RegExp(r'^PETR4, .*IFR 27,8')))
          .label;
      expect(rotulo, contains('IFR 27,8'));
      expect(rotulo, contains('2 alertas'));
      expect(rotulo, contains('tendência alta'));
      expect(rotulo, contains('fechamento R\$ 38,50'));
      expect(rotulo, contains('variação +1,20%'));
      h.dispose();
    });

    testWidgets('360 px com 7 cards: sem overflow; PC também', (t) async {
      await montarComponente(t, _vista(v3()), tamanho: _celularAlto);
      expect(_ordem(t), hasLength(7));
      expect(t.takeException(), isNull);
      await montarComponente(t, _vista(v3()), tamanho: _pcAlto);
      expect(_ordem(t), hasLength(7));
      expect(t.takeException(), isNull);
      // PC: empresa e consenso continuam
      expect(_em('PETR4', find.textContaining('Maioria')), findsWidgets);
    });
  });
}
