import 'package:calculadoradarf/app/componentes/controles.dart' show Selo;
import 'package:calculadoradarf/app/tema/cores_app.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/selos_trading.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/trading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apoio/montar_componente.dart';

const _temas = [
  TemaVisual.carteira,
  TemaVisual.terminal,
  TemaVisual.claro,
  TemaVisual.moderno,
];

/// O contexto de um widget montado no [tema].
Future<BuildContext> _contexto(WidgetTester t, TemaVisual tema) async {
  late BuildContext ctx;
  await montarComponente(
    t,
    Builder(
      builder: (c) {
        ctx = c;
        return const SizedBox();
      },
    ),
    tema: tema,
  );
  return ctx;
}

/// O fundo que o chip realmente tem: o cartão sobre o fundo (no Moderno o
/// cartão é translúcido).
Color _fundo(BuildContext c) {
  final cores = CoresApp.de(c);
  return Color.alphaBlend(cores.cartao, cores.fundo);
}

void main() {
  group('contraste', () {
    test('razaoContraste', () {
      expect(
        razaoContraste(const Color(0xFFFFFFFF), const Color(0xFF000000)),
        closeTo(21, 0.01),
      );
      expect(
        razaoContraste(const Color(0xFF000000), const Color(0xFFFFFFFF)),
        closeTo(21, 0.01),
      );
    });

    test('garantirContraste mantém a cor que já passa', () {
      const cor = Color(0xFF174EA6);
      expect(garantirContraste(cor, const Color(0xFFFFFFFF)), cor);
    });

    test('garantirContraste escurece no fundo claro e clareia no escuro', () {
      const branco = Color(0xFFFFFFFF);
      const cinza = Color(0xFF808080);
      expect(razaoContraste(cinza, branco), lessThan(4.5));
      final escura = garantirContraste(cinza, branco);
      expect(razaoContraste(escura, branco), greaterThanOrEqualTo(4.5));
      expect(escura.computeLuminance(), lessThan(cinza.computeLuminance()));

      const marrom = Color(0xFF241912);
      const escuro = Color(0xFF404040);
      final clara = garantirContraste(escuro, marrom);
      expect(razaoContraste(clara, marrom), greaterThanOrEqualTo(4.5));
      expect(clara.computeLuminance(), greaterThan(escuro.computeLuminance()));
    });

    for (final tema in _temas) {
      testWidgets('os 7 tons passam de 4,5:1 no tema ${tema.chave}', (t) async {
        final ctx = await _contexto(t, tema);
        for (final tom in TomAlerta.values) {
          expect(
            razaoContraste(corDoTom(ctx, tom), _fundo(ctx)),
            greaterThanOrEqualTo(4.5),
            reason: '${tom.name} em ${tema.chave}',
          );
        }
      });
    }

    testWidgets('no claro as cores são as fixas da paleta', (t) async {
      final ctx = await _contexto(t, TemaVisual.claro);
      expect(corDoTom(ctx, TomAlerta.ambar), const Color(0xFFB06000));
      expect(corDoTom(ctx, TomAlerta.azul), const Color(0xFF174EA6));
      expect(corDoTom(ctx, TomAlerta.verde), const Color(0xFF1B7F3B));
      expect(corDoTom(ctx, TomAlerta.vermelho), const Color(0xFFB3261E));
    });
  });

  group('ChipAlerta', () {
    testWidgets('mostra o rótulo do código', (t) async {
      await montarComponente(t, const ChipAlerta(codigo: 1));
      expect(find.text('IFR'), findsOneWidget);
      await montarComponente(t, const ChipAlerta(codigo: 12));
      expect(find.text('Alerta'), findsOneWidget);
      await montarComponente(
        t,
        const ChipAlerta(codigo: 1, rotulo: 'Sobrevenda'),
      );
      expect(find.text('Sobrevenda'), findsOneWidget);
    });

    testWidgets('toque dispara e o Semantics é botão só com toque', (t) async {
      final h = t.ensureSemantics();
      var toques = 0;
      await montarComponente(
        t,
        ChipAlerta(codigo: 2, texto: 'Volume alto', aoTocar: () => toques++),
      );
      await t.tap(find.byType(ChipAlerta));
      expect(toques, 1);
      var s = t.getSemantics(find.byType(ChipAlerta));
      expect(s.label, 'Volume: Volume alto');
      expect(s.flagsCollection.isButton, isTrue);

      await montarComponente(t, const ChipAlerta(codigo: 2, texto: 'Volume'));
      s = t.getSemantics(find.byType(ChipAlerta));
      expect(s.flagsCollection.isButton, isFalse);
      h.dispose();
    });

    testWidgets('a dica leva o texto completo', (t) async {
      await montarComponente(t, const ChipAlerta(codigo: 1, texto: 'IFR 27,8'));
      expect(t.widget<Tooltip>(find.byType(Tooltip)).message, 'IFR 27,8');
      await montarComponente(t, const ChipAlerta(codigo: 1));
      expect(find.byType(Tooltip), findsNothing);
    });

    testWidgets('altura de toque: 32 no PC e 40 no celular', (t) async {
      await montarComponente(
        t,
        ChipAlerta(codigo: 1, aoTocar: () {}),
        tamanho: const Size(1366, 900),
      );
      expect(t.getSize(find.byType(InkWell)).height, 32);
      await montarComponente(
        t,
        ChipAlerta(codigo: 1, aoTocar: () {}),
        tamanho: const Size(360, 800),
      );
      expect(t.getSize(find.byType(InkWell)).height, 40);
    });
  });

  group('seloTendencia e faixa de IFR', () {
    testWidgets('textos e cor da leitura', (t) async {
      await montarComponente(
        t,
        Column(
          children: [
            seloTendencia(TendenciaMedias.alta, key: const Key('a')),
            seloTendencia(TendenciaMedias.baixa),
            seloTendencia(TendenciaMedias.lateral),
          ],
        ),
      );
      expect(find.text('↗ Alta'), findsOneWidget);
      expect(find.text('↘ Baixa'), findsOneWidget);
      expect(find.text('→ Lateral'), findsOneWidget);
      final ctx = t.element(find.byKey(const Key('a')));
      final selo = t.widget<Selo>(
        find.descendant(
          of: find.byKey(const Key('a')),
          matching: find.byType(Selo),
        ),
      );
      expect(selo.cor, corLeitura(ctx, Leitura.positiva));
    });

    testWidgets('semântica da tendência', (t) async {
      final h = t.ensureSemantics();
      await montarComponente(t, seloTendencia(TendenciaMedias.baixa));
      expect(find.bySemanticsLabel('Tendência de baixa'), findsOneWidget);
      h.dispose();
    });

    testWidgets('corFaixaIfr usa a cor da leitura', (t) async {
      final ctx = await _contexto(t, TemaVisual.carteira);
      expect(
        corFaixaIfr(ctx, FaixaIfr.sobrevendido),
        corLeitura(ctx, Leitura.positiva),
      );
      expect(
        corFaixaIfr(ctx, FaixaIfr.neutro),
        corLeitura(ctx, Leitura.neutra),
      );
      expect(
        corFaixaIfr(ctx, FaixaIfr.sobrecomprado),
        corLeitura(ctx, Leitura.negativa),
      );
    });
  });
}
