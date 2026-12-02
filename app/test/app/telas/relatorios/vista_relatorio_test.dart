import 'package:calculadoradarf/app/componentes/cartao.dart';
import 'package:calculadoradarf/app/componentes/controles.dart' show Selo;
import 'package:calculadoradarf/app/tema/cores_app.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/app/telas/relatorios/paleta_relatorio.dart';
import 'package:calculadoradarf/app/telas/relatorios/vista_relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/destaques.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/montar_componente.dart';

const _pc = Size(1366, 900);

/// Janela alta: os cartões preguiçosos ficam todos construídos.
const _pcAlto = Size(1366, 20000);
const _celular = Size(360, 800);
const _vazio = <String, Object?>{};

final _links = <Uri>[];

Widget _vista(Relatorio r) =>
    VistaRelatorio(relatorio: r, aoAbrirLink: _links.add);

Relatorio _fixture() => Relatorio.deJson(fixtureRelatorio());

Color? _fundo(WidgetTester t, Finder f) =>
    (t.widget<DecoratedBox>(f).decoration as BoxDecoration).color;

/// Cor do `Selo` chapado de [f] (o próprio ou um descendente).
Color _corSeloLeitura(WidgetTester t, Finder f) {
  final selo = find.descendant(
    of: f,
    matching: find.byType(Selo),
    matchRoot: true,
  );
  expect(selo, findsOneWidget);
  return t.widget<Selo>(selo).cor;
}

Finder _vertical() => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

/// Os cards da grade dos ativos.
final _cardsGrade = find.byWidgetPredicate(
  (w) =>
      w is Cartao &&
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('grade-'),
);

/// Abre o relatório completo do ativo pelo card da grade (no PC, a janela).
Future<void> _abrir(WidgetTester t, String tk) async {
  final card = find.byKey(Key('grade-$tk'));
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

/// Fecha a janela do relatório aberto (PC).
Future<void> _fechar(WidgetTester t) async {
  await t.tap(find.byTooltip('Fechar'));
  await t.pumpAndSettle();
}

/// Passa pelo relatório aberto de cada ativo, do primeiro da grade ao último,
/// pelo "Próximo ativo"; [ver] recebe o ticker de cada um.
Future<void> _percorrer(
  WidgetTester t,
  List<String> ordem,
  void Function(String) ver,
) async {
  await _abrir(t, ordem.first);
  for (final (i, tk) in ordem.indexed) {
    if (i > 0) {
      await t.tap(find.byTooltip('Próximo ativo'));
      await t.pumpAndSettle();
    }
    expect(find.byKey(Key('cartao-$tk')), findsOneWidget, reason: tk);
    ver(tk);
  }
  await _fechar(t);
}

/// [a] vem antes de [b] na grade (linha, depois coluna).
bool _antes(WidgetTester t, String a, String b) {
  final pa = t.getTopLeft(find.byKey(Key('grade-$a')));
  final pb = t.getTopLeft(find.byKey(Key('grade-$b')));
  return pa.dy < pb.dy || (pa.dy == pb.dy && pa.dx < pb.dx);
}

void main() {
  setUp(_links.clear);

  group('funções', () {
    test('rótulo de cada leitura', () {
      expect(Leitura.values.map(rotuloLeitura), [
        'Positiva',
        'Mista',
        'Neutra',
        'Negativa',
      ]);
    });

    test('texto do termômetro, com singular', () {
      expect(
        textoTermometro(
          const Termometro(positiva: 7, mista: 7, neutra: 3, negativa: 5),
        ),
        '7 positivas · 7 mistas · 3 neutras · 5 negativas',
      );
      expect(
        textoTermometro(
          const Termometro(positiva: 1, mista: 1, neutra: 1, negativa: 1),
        ),
        '1 positiva · 1 mista · 1 neutra · 1 negativa',
      );
    });

    test('link seguro: só http e https com host', () {
      expect(linkSeguro('https://a.com/x'), Uri.parse('https://a.com/x'));
      expect(linkSeguro('HTTP://a.com'), isNotNull);
      for (final u in [
        null,
        '',
        '   ',
        'javascript:alert(1)',
        'file:///c:/x',
        'mailto:a@b.com',
        'https://',
        'a.com/x',
      ]) {
        expect(linkSeguro(u), isNull, reason: '$u');
      }
    });

    test('cores: leitura e direção pela paleta', () {
      expect(PaletaRelatorio.coresLeitura(Leitura.positiva), (
        const Color(0xFF1B7F3B),
        const Color(0xFFE6F4EA),
      ));
      expect(PaletaRelatorio.coresLeitura(Leitura.negativa), (
        const Color(0xFFB3261E),
        const Color(0xFFFCE8E6),
      ));
      expect(PaletaRelatorio.coresLeitura(Leitura.mista), (
        const Color(0xFFB06000),
        const Color(0xFFFEF7E0),
      ));
      expect(PaletaRelatorio.coresLeitura(Leitura.neutra), (
        const Color(0xFF5F6368),
        const Color(0xFFF1F3F4),
      ));
      expect(
        PaletaRelatorio.coresDirecao(Direcao.alta),
        PaletaRelatorio.coresLeitura(Leitura.positiva),
      );
      expect(
        PaletaRelatorio.coresDirecao(Direcao.queda),
        PaletaRelatorio.coresLeitura(Leitura.negativa),
      );
      expect(
        PaletaRelatorio.coresDirecao(Direcao.neutra),
        PaletaRelatorio.coresLeitura(Leitura.neutra),
      );
    });
  });

  testWidgets('seções na ordem a–k', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
    double y(String l) => t.getTopLeft(find.byKey(Key('secao-$l'))).dy;
    final letras = ['a', 'b', 'c', 'd', 'e', 'f', 'h', 'i', 'j', 'k'];
    for (var i = 1; i < letras.length; i++) {
      expect(y(letras[i]), greaterThan(y(letras[i - 1])), reason: letras[i]);
    }
  });

  testWidgets('cabeçalho, avisos, legenda e textos fixos', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
    expect(find.text('Quinta-feira, 26 de novembro de 2026'), findsOneWidget);
    expect(find.text('22 ativos do Radar'), findsOneWidget);
    expect(find.textContaining('Edição gerada às 15h40'), findsOneWidget);
    expect(find.textContaining('Bolsas dos EUA fechadas hoje'), findsOneWidget);
    for (final s in [
      'Positiva: notícias e números do dia favoráveis à empresa.',
      'Mista: sinais favoráveis e desfavoráveis ao mesmo tempo.',
      'Neutra: nada relevante para o preço no dia.',
      'Negativa: notícias e números do dia desfavoráveis à empresa.',
      'A leitura resume as notícias e os dados do dia. Não é previsão de '
          'preço nem recomendação de compra ou venda.',
      'Termômetro',
      'Fontes do cenário',
    ]) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    expect(find.textContaining('Como limitar o risco'), findsOneWidget);
    expect(find.textContaining('Este relatório é educacional'), findsOneWidget);
    expect(find.byKey(const Key('versao-nova')), findsNothing);
  });

  testWidgets('cabeçalho: 1 ativo, lista reserva e sem quantidade', (t) async {
    Future<void> com(Object? origem) async {
      await montarComponente(
        t,
        _vista(
          Relatorio.deJson({...fixtureRelatorio(), 'origemAtivos': origem}),
        ),
        tamanho: _pc,
      );
    }

    await com({'aba': 'Radar', 'quantidade': 1});
    expect(find.text('1 ativo do Radar'), findsOneWidget);
    await com({'aba': 'reserva', 'quantidade': 22});
    expect(find.text('22 ativos da lista reserva'), findsOneWidget);
    await com({'aba': 'Radar'});
    expect(find.textContaining('do Radar'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'termômetro: positivas, mistas, neutras, negativas e a contagem do JSON',
    (t) async {
      final r = _fixture();
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      final selos = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('selo-termometro-'),
      );
      expect(selos, findsNWidgets(22));
      final posicoes =
          [
            for (final e in selos.evaluate())
              (
                (e.widget.key! as ValueKey<String>).value.substring(16),
                t.getTopLeft(find.byKey(e.widget.key!)),
              ),
          ]..sort((a, b) {
            final dy = a.$2.dy.compareTo(b.$2.dy);
            return dy != 0 ? dy : a.$2.dx.compareTo(b.$2.dx);
          });
      final ordem = [for (final p in posicoes) p.$1];
      final exibicao = ordenarParaExibicao(r.ativos);
      expect(ordem, [for (final a in exibicao) a.ticker]);
      // Grupos fixos da fixture: 7 positivas, 7 mistas, 3 neutras, 5 negativas.
      final leitura = {for (final a in r.ativos) a.ticker: a.leitura};
      for (final (ini, fim, l) in [
        (0, 7, Leitura.positiva),
        (7, 14, Leitura.mista),
        (14, 17, Leitura.neutra),
        (17, 22, Leitura.negativa),
      ]) {
        expect(
          ordem.sublist(ini, fim).map((tk) => leitura[tk]),
          everyElement(l),
          reason: l.name,
        );
      }
      expect(ordem.first, 'RENT3');
      expect(ordem.last, 'HAPV3');
      expect(
        find.text('7 positivas · 7 mistas · 3 neutras · 5 negativas'),
        findsOneWidget,
      );
    },
  );

  testWidgets('termômetro divergente mostra o texto do JSON', (t) async {
    final json = fixtureRelatorio()
      ..['termometro'] = {
        'positiva': 1,
        'mista': 0,
        'neutra': 0,
        'negativa': 0,
      };
    await montarComponente(t, _vista(Relatorio.deJson(json)), tamanho: _pcAlto);
    expect(
      find.text('1 positiva · 0 mistas · 0 neutras · 0 negativas'),
      findsOneWidget,
    );
  });

  testWidgets('cartões na ordem de leitura, com explicação só nos 3', (
    t,
  ) async {
    final r = _fixture();
    await montarComponente(t, _vista(r), tamanho: _pcAlto);
    expect(_antes(t, 'T1TW34', 'CSNA3'), isTrue);
    final comExplicacao = <String>[];
    await _percorrer(
      t,
      [for (final a in ordenarParaExibicao(r.ativos)) a.ticker],
      (tk) {
        if (find.byKey(Key('explicacao-$tk')).evaluate().isNotEmpty) {
          comExplicacao.add(tk);
        }
      },
    );
    expect(comExplicacao, unorderedEquals(['T1TW34', 'GOGL34', 'RURA11']));
    await _abrir(t, 'T1TW34');
    expect(
      _fundo(t, find.byKey(const Key('explicacao-T1TW34'))),
      const Color(0xFFE8F0FE),
    );
  });

  testWidgets('cartão: rótulos, especialista, preço no exterior', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
    await _abrir(t, 'TAEE11');
    final taee = find.byKey(const Key('cartao-TAEE11'));
    for (final s in [
      'Quem é dono',
      'Preço',
      'Notícias',
      'O que dizem os especialistas',
      'Riscos',
      'Fontes',
    ]) {
      expect(
        find.descendant(of: taee, matching: find.text(s)),
        findsOneWidget,
        reason: s,
      );
    }
    expect(
      find.descendant(
        of: taee,
        matching: find.text(
          'BTG Pactual · venda · alvo R\$ 40,00 · 11/11/2026',
        ),
      ),
      findsOneWidget,
    );
    await _fechar(t);
    await _abrir(t, 'VBBR3');
    // Data AAAA-MM vira MM/AAAA; partes ausentes somem.
    expect(
      find.descendant(
        of: find.byKey(const Key('cartao-VBBR3')),
        matching: find.text('Ativa Investimentos · neutra · 11/2026'),
      ),
      findsOneWidget,
    );
    await _fechar(t);
    await _abrir(t, 'T1TW34');
    expect(
      find.descendant(
        of: find.byKey(const Key('cartao-T1TW34')),
        matching: find.text('TTWO (Nasdaq): US\$ 216,54 · 18/11/2026'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('direção: ▲ na alta, ▼ na queda, neutra sem seta', (t) async {
    final json = fixtureRelatorio();
    (json['indicadores'] as List).add({
      'nome': 'Estável',
      'valor': '1',
      'variacao': '0,00%',
      'direcao': 'neutra',
    });
    await montarComponente(t, _vista(Relatorio.deJson(json)), tamanho: _pcAlto);
    final d = find.byKey(const Key('secao-d'));
    expect(
      find.descendant(of: d, matching: find.text('▲ +4,51%')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: d, matching: find.text('▼ -1,78%')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: d, matching: find.text('0,00%')),
      findsOneWidget,
    );
    final alta = find.ancestor(
      of: find.text('▲ +4,51%'),
      matching: find.byType(Selo),
    );
    expect(t.widget<Selo>(alta.first).cor, PaletaRelatorio.positivaTexto);
  });

  testWidgets('selo Positiva com a cor da paleta', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
    final selo = find.ancestor(
      of: find.text('Positiva').first,
      matching: find.byType(Selo),
    );
    expect(t.widget<Selo>(selo.first).cor, PaletaRelatorio.positivaTexto);
  });

  for (final tema in [
    TemaVisual.terminal,
    TemaVisual.claro,
    TemaVisual.moderno,
  ]) {
    testWidgets('tema ${tema.chave}: selos mantêm a paleta', (t) async {
      await montarComponente(
        t,
        _vista(_fixture()),
        tamanho: _pcAlto,
        tema: tema,
      );
      // claro: o texto escuro da paleta; escuros: as cores do tema
      final cores = CoresApp.de(t.element(find.byType(VistaRelatorio)));
      final claro = tema == TemaVisual.claro;
      expect(
        _corSeloLeitura(t, find.byKey(const Key('selo-termometro-T1TW34'))),
        claro ? PaletaRelatorio.positivaTexto : cores.alta,
      );
      expect(
        _corSeloLeitura(t, find.byKey(const Key('selo-termometro-HAPV3'))),
        claro ? PaletaRelatorio.negativaTexto : cores.queda,
      );
    });
  }

  testWidgets('tocar uma fonte do cenário abre a URL', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pc);
    final fonte = find.descendant(
      of: find.byKey(const Key('secao-k')),
      matching: find.text('InfoMoney'),
    );
    await t.scrollUntilVisible(fonte, 600, scrollable: _vertical());
    await t.ensureVisible(fonte);
    await t.pumpAndSettle();
    await t.tap(fonte);
    expect(_links, [
      Uri.parse(
        'https://www.infomoney.com.br/mercados/'
        'ibovespa-hoje-bolsa-de-valores-ao-vivo-26112026/',
      ),
    ]);
  });

  testWidgets('tocar uma fonte do cartão abre a URL dela', (t) async {
    final r = _fixture();
    await montarComponente(t, _vista(r), tamanho: _pc);
    await _abrir(t, 'CSNA3');
    final fonte = find.descendant(
      of: find.byKey(const Key('cartao-CSNA3')),
      matching: find.text('InfoMoney'),
    );
    await t.ensureVisible(fonte);
    await t.pumpAndSettle();
    await t.tap(fonte);
    expect(_links, [Uri.parse(r.ativos.first.fontes.first.url)]);
  });

  testWidgets('fonte sem http(s) aparece como texto e não abre', (t) async {
    final r = Relatorio(
      schemaVersion: 1,
      data: '2026-11-26',
      termometro: const Termometro(),
      termometroDoJson: false,
      ativos: const [
        AtivoRelatorio(
          ticker: 'XPTO3',
          fontes: [Fonte(nome: 'Vazia', url: '')],
        ),
      ],
      fontesCenario: const [Fonte(nome: 'Script', url: 'javascript:alert(1)')],
    );
    await montarComponente(t, _vista(r), tamanho: _pcAlto);
    // "Script" fica na vista; "Vazia", no relatório aberto do ativo
    for (final nome in ['Script', 'Vazia']) {
      if (nome == 'Vazia') await _abrir(t, 'XPTO3');
      expect(find.text(nome), findsOneWidget);
      await t.tap(find.text(nome));
    }
    expect(_links, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('relatório mínimo monta e mostra que não há ativos', (t) async {
    await montarComponente(
      t,
      _vista(Relatorio.deJson({}, dataDoArquivo: '2026-11-26')),
      tamanho: _pc,
    );
    expect(t.takeException(), isNull);
    expect(find.text('Nenhum ativo neste relatório.'), findsOneWidget);
    expect(find.text('Ativo'), findsNothing);
  });

  testWidgets('ativo sem nenhum campo além do ticker não trava', (t) async {
    await montarComponente(
      t,
      _vista(
        Relatorio.deJson({
          'ativos': [
            {'ticker': 'ABCD3'},
            {'ticker': 'ABCD3', 'preco': _vazio, 'precoExterior': _vazio},
            _vazio,
            _vazio,
          ],
          'educacaoRisco': _vazio,
        }),
      ),
      tamanho: _celular,
    );
    expect(t.takeException(), isNull);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('schemaVersion 4 mostra o aviso de versão nova', (t) async {
    await montarComponente(
      t,
      _vista(Relatorio.deJson({...fixtureRelatorio(), 'schemaVersion': 4})),
      tamanho: _pc,
    );
    expect(find.byKey(const Key('versao-nova')), findsOneWidget);
    expect(
      find.text(
        'Este relatório usa um formato mais novo que esta versão do app; '
        'algumas partes podem não aparecer.',
      ),
      findsOneWidget,
    );
  });

  for (final n in [0, 1, 60]) {
    testWidgets('$n ativos no celular sem overflow', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureComAtivos(n))),
        tamanho: _celular,
      );
      expect(t.takeException(), isNull);
      if (n == 0) {
        await t.scrollUntilVisible(
          find.text('Nenhum ativo neste relatório.'),
          400,
          scrollable: _vertical(),
        );
      }
      // Rola até o fim: cada cartão construído passa pelo layout.
      await t.scrollUntilVisible(
        find.byKey(const Key('secao-k')),
        400,
        scrollable: _vertical(),
        maxScrolls: 2000,
      );
      expect(t.takeException(), isNull);
      if (n == 60) {
        await t.drag(_vertical(), const Offset(0, 3000));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.byKey(const Key('grade-ATV59')),
          400,
          scrollable: _vertical(),
          maxScrolls: 2000,
        );
        expect(find.byKey(const Key('grade-ATV59')), findsOneWidget);
      }
    });
  }

  testWidgets('fixture no celular sem overflow', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _celular);
    await t.scrollUntilVisible(
      find.byKey(const Key('secao-k')),
      400,
      scrollable: _vertical(),
      maxScrolls: 2000,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('vista estreita no PC: indicadores ocupam a largura', (t) async {
    await montarComponente(
      t,
      SizedBox(width: 310, child: _vista(_fixture())),
      tamanho: _pc,
    );
    final ibov = find.ancestor(
      of: find.text('Ibovespa'),
      matching: find.byType(Cartao),
    );
    expect(t.getSize(ibov).width, 310 - 2 * 24);
    expect(t.takeException(), isNull);
  });

  testWidgets('vista larga no PC: indicadores de 240', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
    final ibov = find.ancestor(
      of: find.text('Ibovespa'),
      matching: find.byType(Cartao),
    );
    expect(t.getSize(ibov).width, 240);
  });

  testWidgets('títulos das seções, dentro de cada uma', (t) async {
    await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
    for (final (l, titulo) in [
      ('d', 'Indicadores'),
      ('e', 'Resumo'),
      ('f', 'Termômetro'),
      ('h', 'Ativos'),
      ('i', 'Como limitar o risco a 1% do capital'),
      ('k', 'Fontes do cenário'),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(Key('secao-$l')),
          matching: find.text(titulo),
        ),
        findsOneWidget,
        reason: titulo,
      );
    }
  });

  testWidgets('seção vazia não mostra título', (t) async {
    await montarComponente(
      t,
      _vista(Relatorio.deJson({}, dataDoArquivo: '2026-11-26')),
      tamanho: _pcAlto,
    );
    for (final s in ['Indicadores', 'Resumo', 'Ativos', 'Fontes do cenário']) {
      expect(find.text(s), findsNothing, reason: s);
    }
  });

  testWidgets('especialista só com url mostra a url como link', (t) async {
    const url = 'https://exemplo.com/analise';
    final r = Relatorio(
      schemaVersion: 1,
      data: '2026-11-26',
      termometro: const Termometro(),
      termometroDoJson: false,
      ativos: const [
        AtivoRelatorio(
          ticker: 'XPTO3',
          especialistas: Especialistas(
            itens: [
              ItemEspecialista(url: url),
              ItemEspecialista(),
            ],
          ),
        ),
      ],
    );
    await montarComponente(t, _vista(r), tamanho: _pcAlto);
    await _abrir(t, 'XPTO3');
    await t.tap(find.text(url));
    expect(_links, [Uri.parse(url)]);
  });

  group('destaques e placar', () {
    Relatorio r27() => Relatorio.deJson(fixtureRelatorio27());
    double y(WidgetTester t, String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    Finder textoEm(String k, String s) =>
        find.descendant(of: find.byKey(Key(k)), matching: find.text(s));

    testWidgets('seção de destaques entre o termômetro e os ativos', (t) async {
      await montarComponente(t, _vista(r27()), tamanho: _pcAlto);
      final sec = find.byKey(const Key('secao-destaques'));
      expect(sec, findsOneWidget);
      expect(
        find.descendant(of: sec, matching: find.text('Sinais mais favoráveis')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sec,
          matching: find.text(
            'Leitura positiva e especialistas indicando compra. Não é '
            'previsão nem recomendação.',
          ),
        ),
        findsOneWidget,
      );
      expect(y(t, 'destaque-EMBJ3'), lessThan(y(t, 'destaque-PRIO3')));
      expect(y(t, 'secao-destaques'), greaterThan(y(t, 'secao-f')));
      expect(y(t, 'secao-destaques'), lessThan(y(t, 'secao-h')));
      expect(find.text('★ EMBJ3'), findsOneWidget);
    });

    testWidgets('linha do destaque: resumo; sem preço, "—"', (t) async {
      await montarComponente(t, _vista(r27()), tamanho: _pcAlto);
      final a = r27().ativos.firstWhere((a) => a.ticker == 'EMBJ3');
      expect(
        textoEm('destaque-EMBJ3', a.especialistas.resumo!),
        findsOneWidget,
      );
      final json = fixtureRelatorio27();
      for (final x in json['ativos'] as List) {
        if ((x as Map)['ticker'] == 'EMBJ3') x.remove('preco');
      }
      await montarComponente(
        t,
        _vista(Relatorio.deJson(json)),
        tamanho: _pcAlto,
      );
      expect(textoEm('destaque-EMBJ3', '—'), findsOneWidget);
    });

    testWidgets('sem destaque, a seção some', (t) async {
      final json = fixtureRelatorio27();
      for (final a in json['ativos'] as List) {
        (a as Map)['leitura'] = 'negativa';
      }
      await montarComponente(t, _vista(Relatorio.deJson(json)), tamanho: _pc);
      expect(find.byKey(const Key('secao-destaques')), findsNothing);
      expect(find.text('Sinais mais favoráveis'), findsNothing);
    });

    testWidgets('cartões ordenados e selo de destaque', (t) async {
      await montarComponente(t, _vista(r27()), tamanho: _pcAlto);
      expect(_antes(t, 'EMBJ3', 'TAEE11'), isTrue);
      expect(_antes(t, 'TAEE11', 'T1TW34'), isTrue);
      for (final tk in ['CSNA3', 'BBAS3', 'LREN3', 'VALE3']) {
        expect(_antes(t, tk, 'NVDC34'), isTrue, reason: tk);
      }
      Finder borda(String k) => find.descendant(
        of: find.byKey(Key(k)),
        matching: find.byWidgetPredicate((w) {
          if (w is! DecoratedBox) return false;
          final d = w.decoration;
          final b = d is BoxDecoration ? d.border : null;
          return b is Border &&
              b.top.width == 2 &&
              b.top.color == PaletaRelatorio.positivaTexto;
        }),
      );
      await _abrir(t, 'EMBJ3');
      expect(textoEm('selo-destaque-EMBJ3', '★ Destaque'), findsOneWidget);
      expect(borda('cartao-EMBJ3'), findsOneWidget);
      await _fechar(t);
      await _abrir(t, 'WEGE3');
      expect(find.byKey(const Key('selo-destaque-WEGE3')), findsNothing);
      await _fechar(t);
      await _abrir(t, 'TAEE11');
      expect(borda('cartao-TAEE11'), findsNothing);
    });

    testWidgets('estrela na grade só nos destaques', (t) async {
      await montarComponente(t, _vista(r27()), tamanho: _pcAlto);
      expect(find.byKey(const Key('estrela-grade-PRIO3')), findsOneWidget);
      expect(find.byKey(const Key('estrela-grade-RENT3')), findsNothing);
    });

    testWidgets('placar e potencial no cartão', (t) async {
      await montarComponente(t, _vista(r27()), tamanho: _pcAlto);
      await _abrir(t, 'RURA11');
      expect(find.byKey(const Key('placar-RURA11')), findsNothing);
      await _fechar(t);
      await _abrir(t, 'LREN3');
      expect(
        textoEm('cartao-LREN3', '+79,6% até o alvo, com o preço de 26/11'),
        findsOneWidget,
      );
      await _fechar(t);
      await _abrir(t, 'GOGL34');
      expect(textoEm('placar-GOGL34', '3 compra'), findsOneWidget);
      expect(textoEm('placar-GOGL34', '1 neutra'), findsOneWidget);
      expect(textoEm('placar-GOGL34', '0 venda'), findsOneWidget);
      final selo = find
          .descendant(
            of: find.byKey(const Key('placar-GOGL34')),
            matching: find.byType(Selo),
          )
          .first;
      expect(t.widget<Selo>(selo).cor, PaletaRelatorio.positivaTexto);
    });

    testWidgets('fixture de 26/11: destaques e placar contado', (t) async {
      final r = _fixture();
      expect(
        [
          for (final a in ordenarParaExibicao(r.ativos).where(emDestaque))
            a.ticker,
        ],
        ['RENT3', 'BPAC11'],
      );
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      expect(y(t, 'destaque-RENT3'), lessThan(y(t, 'destaque-BPAC11')));
      await _abrir(t, 'RENT3');
      expect(textoEm('placar-RENT3', '1 compra'), findsOneWidget);
    });

    testWidgets('tema escuro: ★ e fundo do destaque mais claros', (t) async {
      Color? estrela(WidgetTester t) => t
          .widget<Text>(find.byKey(const Key('estrela-grade-PRIO3')))
          .style
          ?.color;
      await montarComponente(
        t,
        _vista(r27()),
        tamanho: _pcAlto,
        tema: TemaVisual.terminal,
      );
      expect(estrela(t), const Color(0xFF81C995));
      expect(
        t.widget<Text>(find.text('★ PRIO3')).style?.color,
        const Color(0xFF81C995),
      );
      await montarComponente(t, _vista(r27()), tamanho: _pcAlto);
      await t.pumpAndSettle(); // o tema anima a troca
      expect(estrela(t), PaletaRelatorio.positivaTexto);
    });

    testWidgets('potencial aparece sem casa, alvo nem url', (t) async {
      final r = Relatorio.deJson({
        'ativos': [
          {
            'ticker': 'POTE3',
            'especialistas': {
              'itens': [
                {'potencial': '+10,0% até o alvo, com o preço de 26/11'},
              ],
            },
          },
        ],
      });
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      await _abrir(t, 'POTE3');
      expect(
        textoEm('cartao-POTE3', '+10,0% até o alvo, com o preço de 26/11'),
        findsOneWidget,
      );
    });

    testWidgets('ticker repetido em destaque não quebra', (t) async {
      final item = {
        'ticker': 'DUPL3',
        'leitura': 'positiva',
        'especialistas': {
          'consenso': 'compra',
          'placar': {'compra': 2, 'neutra': 0, 'venda': 0},
        },
      };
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
      expect(find.text('★ DUPL3'), findsNWidgets(2));
    });
  });

  testWidgets('cores: aviso, faixas, alerta e direções', (t) async {
    final json = fixtureRelatorio();
    (json['indicadores'] as List).add({
      'nome': 'Estável',
      'valor': '1',
      'variacao': '0,00%',
      'direcao': 'neutra',
    });
    await montarComponente(
      t,
      _vista(Relatorio.deJson(json)),
      tamanho: _pcAlto,
      tema: TemaVisual.terminal,
    );
    expect(
      _fundo(t, find.byKey(const Key('secao-j'))),
      const Color(0xFFFFF4E5),
    );
    final faixas = find.descendant(
      of: find.byKey(const Key('secao-b')),
      matching: find.byType(DecoratedBox),
    );
    expect(faixas, findsNWidgets(2));
    for (final e in faixas.evaluate()) {
      expect(
        ((e.widget as DecoratedBox).decoration as BoxDecoration).color,
        const Color(0xFFFEF7E0),
      );
    }
    expect(
      t.widget<Text>(find.textContaining('Se o preço abrir')).style?.color,
      const Color(0xFFB3261E),
    );
    Finder selo(String s) =>
        find.ancestor(of: find.text(s), matching: find.byType(Selo));
    expect(find.byType(Pilula), findsNothing);
    // terminal é escuro: as cores do tema
    final c = CoresApp.de(t.element(find.byType(VistaRelatorio)));
    expect(t.widget<Selo>(selo('▼ -1,78%')).cor, c.queda);
    expect(t.widget<Selo>(selo('0,00%')).cor, c.textoSuave);
  });

  testWidgets('variação no tema escuro: selo com as cores do tema', (t) async {
    await montarComponente(
      t,
      const Column(
        children: [
          PilulaDirecao('+1%', Direcao.alta),
          PilulaDirecao('-1%', Direcao.queda),
          PilulaDirecao('0%', Direcao.neutra),
        ],
      ),
      tema: TemaVisual.moderno,
    );
    final c = CoresApp.de(t.element(find.byType(Column).first));
    final cores = [
      for (final w in t.widgetList<Selo>(find.byType(Selo))) w.cor,
    ];
    expect(cores, [c.alta, c.queda, c.textoSuave]);
    expect(find.byType(Pilula), findsNothing);
  });

  testWidgets('os selos de leitura são Selo chapado, sem borda', (t) async {
    await montarComponente(
      t,
      const Column(
        children: [
          SeloLeitura(Leitura.positiva),
          SeloLeitura(Leitura.mista),
          SeloLeitura(Leitura.neutra),
          SeloLeitura(Leitura.negativa, texto: 'Venda'),
        ],
      ),
    );
    expect(find.byType(Selo), findsNWidgets(4));
    expect(find.byType(Pilula), findsNothing);
    final cores = [
      for (final w in t.widgetList<Selo>(find.byType(Selo))) w.cor,
    ];
    expect(cores, [
      PaletaRelatorio.positivaTexto,
      PaletaRelatorio.mistaTexto,
      PaletaRelatorio.neutraTexto,
      PaletaRelatorio.negativaTexto,
    ]);
    final caixa = t.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(Selo).first,
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((caixa.decoration as BoxDecoration).border, isNull);
  });

  group('guia dos especialistas', () {
    Relatorio guia() => Relatorio.deJson(fixtureRelatorioGuia());
    double y(WidgetTester t, String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    Finder em(String k, String s) =>
        find.descendant(of: find.byKey(Key(k)), matching: find.text(s));
    Finder emContendo(String k, String s) => find.descendant(
      of: find.byKey(Key(k)),
      matching: find.textContaining(s),
    );
    Finder pilulaDe(Finder texto) =>
        find.ancestor(of: texto, matching: find.byType(Selo));
    const explicacao =
        'Preço-alvo é quanto a casa acha que a ação vai valer no prazo '
        'indicado (em geral 12 meses). Não é preço para comprar nem para '
        'vender.';

    /// Um ativo só, com os especialistas montados no teste.
    Relatorio um(Map<String, Object?> esp, {Object? preco}) =>
        Relatorio.deJson({
          'schemaVersion': 1,
          'ativos': [
            {'ticker': 'ZZZ3', 'preco': ?preco, 'especialistas': esp},
          ],
        });

    testWidgets('explicação no topo, entre o cabeçalho e a legenda', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: _pcAlto);
      expect(em('explicacao-preco-alvo', explicacao), findsOneWidget);
      expect(
        _fundo(t, find.byKey(const Key('explicacao-preco-alvo'))),
        PaletaRelatorio.azulFundo,
      );
      expect(y(t, 'explicacao-preco-alvo'), greaterThan(y(t, 'secao-a')));
      expect(y(t, 'explicacao-preco-alvo'), lessThan(y(t, 'secao-f')));
    });

    testWidgets('guiaLeigo no cartão, em caixa azul', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: _pcAlto);
      final e = guia().ativos.firstWhere((a) => a.ticker == 'BPAC11');
      await _abrir(t, 'BPAC11');
      expect(em('guia-BPAC11', e.especialistas.guiaLeigo!), findsOneWidget);
      expect(
        _fundo(t, find.byKey(const Key('guia-BPAC11'))),
        PaletaRelatorio.azulFundo,
      );
      expect(find.byKey(const Key('placar-BPAC11')), findsOneWidget);
      await _fechar(t);
      await _abrir(t, 'CSNA3');
      expect(find.byKey(const Key('guia-CSNA3')), findsOneWidget);
    });

    for (final tema in [TemaVisual.terminal, TemaVisual.moderno]) {
      testWidgets('${tema.name}: caixas azuis translúcidas com o texto do '
          'tema', (t) async {
        await montarComponente(t, _vista(guia()), tema: tema, tamanho: _pcAlto);
        await _abrir(t, 'BPAC11');
        final c = CoresApp.de(t.element(find.byKey(const Key('guia-BPAC11'))));
        for (final k in [
          'guia-BPAC11',
          'explicacao-BPAC11',
          'explicacao-preco-alvo',
        ]) {
          final fundo = _fundo(t, find.byKey(Key(k)))!;
          expect(fundo, isNot(PaletaRelatorio.azulFundo), reason: k);
          expect(fundo.a, lessThan(0.5), reason: k);
          final texto = t.widget<Text>(
            find
                .descendant(of: find.byKey(Key(k)), matching: find.byType(Text))
                .first,
          );
          expect(texto.style?.color, c.texto, reason: k);
        }
      });
    }

    // Preço, mínimo, médio e máximo em número: a régua no lugar da
    // comparação em texto, com os mesmos textos.
    testWidgets('régua do BPAC11', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: _pcAlto);
      await _abrir(t, 'BPAC11');
      for (final s in [
        'Último preço',
        'R\$ 56,90 em 26/11',
        'Alvo médio',
        'R\$ 67,67',
        '+18,9%',
        'Faixa dos alvos: R\$ 60,00 a R\$ 72,00',
      ]) {
        expect(em('regua-BPAC11', s), findsOneWidget, reason: s);
      }
      expect(find.byKey(const Key('comparacao-BPAC11')), findsNothing);
      expect(
        t.widget<Selo>(pilulaDe(em('regua-BPAC11', '+18,9%'))).cor,
        PaletaRelatorio.positivaTexto,
      );
    });

    testWidgets('faixa com min igual a max; sem alvo médio, sem comparação', (
      t,
    ) async {
      await montarComponente(t, _vista(guia()), tamanho: _pcAlto);
      await _abrir(t, 'TAEE11');
      expect(em('regua-TAEE11', 'Faixa dos alvos: R\$ 43,50'), findsOneWidget);
      await _fechar(t);
      await _abrir(t, 'CSNA3');
      expect(find.byKey(const Key('comparacao-CSNA3')), findsNothing);
      expect(find.byKey(const Key('regua-CSNA3')), findsNothing);
    });

    testWidgets('comparação: potencial, faixa e último preço (mapas)', (
      t,
    ) async {
      // Monta e abre o ativo; a janela fecha antes da próxima montagem.
      var aberto = false;
      Future<void> monta(Map<String, Object?> esp, {Object? preco}) async {
        if (aberto) await _fechar(t);
        await montarComponente(
          t,
          _vista(um(esp, preco: preco)),
          tamanho: _pcAlto,
        );
        await _abrir(t, 'ZZZ3');
        aberto = true;
      }

      const k = 'comparacao-ZZZ3';
      await monta({'alvoMedio': 'R\$ 9', 'potencialMedio': '-4,0%'});
      expect(
        t.widget<Selo>(pilulaDe(em(k, '-4,0%'))).cor,
        PaletaRelatorio.negativaTexto,
      );
      await monta({'alvoMedio': 'R\$ 9', 'potencialMedio': '−4,0%'});
      expect(
        t.widget<Selo>(pilulaDe(em(k, '−4,0%'))).cor,
        PaletaRelatorio.negativaTexto,
      );
      await monta({'alvoMedio': 'R\$ 9', 'potencialMedio': 'n/d'});
      expect(
        t.widget<Selo>(pilulaDe(em(k, 'n/d'))).cor,
        PaletaRelatorio.neutraTexto,
      );
      // sem min ou max, a faixa some; sem referência, o preço do ativo
      await monta(
        {'alvoMedio': 'R\$ 9', 'alvoMin': 'R\$ 8'},
        preco: {'texto': 'R\$ 7,00', 'data': '2026-11-26'},
      );
      expect(emContendo(k, 'Faixa dos alvos'), findsNothing);
      expect(em(k, 'R\$ 7,00 · 26/11/2026'), findsOneWidget);
      await monta({
        'alvoMedio': 'R\$ 9',
        'alvoMin': 'R\$ 8',
        'alvoMax': 'R\$ 10',
      });
      expect(em(k, 'Faixa dos alvos: R\$ 8 a R\$ 10'), findsOneWidget);
      expect(em(k, '—'), findsOneWidget);
    });

    testWidgets('sub-cartão da casa do BPAC11', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: _pcAlto);
      await _abrir(t, 'BPAC11');
      const k = 'casa-BPAC11-0';
      expect(em(k, 'Compra'), findsOneWidget);
      expect(em(k, 'Safra'), findsOneWidget);
      expect(em(k, '12/11/2026'), findsOneWidget);
      const motivo =
          'Motivo: Mantém a visão positiva, embora tenha achado as despesas '
          'do trimestre um pouco negativas.';
      expect(em(k, motivo), findsOneWidget);
      expect(emContendo(k, 'Motivo:'), findsOneWidget);
      expect(t.widget<Text>(em(k, motivo)).style?.fontStyle, FontStyle.italic);
      expect(
        emContendo(k, 'O Safra indica COMPRAR. Alvo: R\$ 71,00'),
        findsOneWidget,
      );
      expect(em('casa-BPAC11-1', 'Manter'), findsOneWidget);
      final url = guia().ativos
          .firstWhere((a) => a.ticker == 'BPAC11')
          .especialistas
          .itens[0]
          .url!;
      await t.tap(
        find.descendant(
          of: find.byKey(const Key(k)),
          matching: find.byType(LinkRelatorio),
        ),
      );
      expect(_links, [Uri.parse(url)]);
    });

    testWidgets('sub-cartão: selo pelo texto, sem selo, motivo diferente e '
        'link inseguro (mapas)', (t) async {
      await montarComponente(
        t,
        _vista(
          um({
            'itens': [
              {
                'casa': 'A',
                'recomendacao': 'Venda forte',
                'fraseGuia': 'O A indica VENDER.',
                'url': 'javascript:x',
              },
              {'casa': 'B', 'motivo': 'só motivo'},
              {
                'casa': 'C',
                'classificacao': 'sem_classificacao',
                'fraseGuia': 'O C ficou fora. Motivo: outro texto.',
                'motivo': 'texto diferente',
              },
              {'casa': 'D', 'recomendacao': 'Compra', 'data': '2026-11-01'},
            ],
          }),
        ),
        tamanho: _pcAlto,
      );
      await _abrir(t, 'ZZZ3');
      expect(em('casa-ZZZ3-0', 'Venda'), findsOneWidget);
      expect(em('casa-ZZZ3-0', 'O A indica VENDER.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('casa-ZZZ3-0')),
          matching: find.byType(LinkRelatorio),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('casa-ZZZ3-1')),
          matching: find.byType(Selo),
        ),
        findsNothing,
      );
      expect(em('casa-ZZZ3-1', 'Motivo: só motivo'), findsOneWidget);
      expect(em('casa-ZZZ3-2', 'Sem classificação'), findsOneWidget);
      expect(
        em('casa-ZZZ3-2', 'O C ficou fora. Motivo: outro texto.'),
        findsOneWidget,
      );
      expect(em('casa-ZZZ3-2', 'Motivo: texto diferente'), findsOneWidget);
      // sem frase nem motivo: a linha da 2.8.0, sem sub-cartão
      expect(find.byKey(const Key('casa-ZZZ3-3')), findsNothing);
      expect(find.textContaining('D · Compra · 01/11/2026'), findsOneWidget);
    });

    testWidgets('sub-cartão só com motivo mostra recomendação, alvo e '
        'potencial; frase igual ao motivo não vira Text vazio', (t) async {
      await montarComponente(
        t,
        _vista(
          um({
            'itens': [
              {'casa': 'A', 'fraseGuia': 'Motivo: m.', 'motivo': 'M'},
              {
                'casa': 'B',
                'recomendacao': 'Neutro',
                'precoAlvo': 'R\$ 10,00',
                'potencial': '+5,0%',
                'motivo': 'só motivo',
              },
            ],
          }),
        ),
        tamanho: _pcAlto,
      );
      await _abrir(t, 'ZZZ3');
      expect(
        em('casa-ZZZ3-1', 'Neutro · alvo R\$ 10,00 · +5,0%'),
        findsOneWidget,
      );
      expect(em('casa-ZZZ3-1', 'Motivo: só motivo'), findsOneWidget);
      expect(em('casa-ZZZ3-0', ''), findsNothing);
      expect(em('casa-ZZZ3-0', 'Motivo: M'), findsOneWidget);
    });

    testWidgets('sem os campos, nada do guia aparece', (t) async {
      void nadaDoGuia(String onde) {
        for (final k in [
          'explicacao-preco-alvo',
          'guia-',
          'comparacao-',
          'casa-',
        ]) {
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(k),
            ),
            findsNothing,
            reason: '$onde: $k',
          );
        }
        expect(find.text(explicacao), findsNothing, reason: onde);
      }

      for (final f in [fixtureRelatorio(), fixtureRelatorio27()]) {
        final r = Relatorio.deJson(f);
        await montarComponente(t, _vista(r), tamanho: _pcAlto);
        nadaDoGuia('vista');
        // e no relatório aberto de cada ativo
        await _percorrer(t, [
          for (final a in ordenarParaExibicao(r.ativos)) a.ticker,
        ], nadaDoGuia);
      }
    });
  });

  group('sem resumo por ativo', () {
    final fixtures = {
      'v1': () => fixtureRelatorio(),
      'v2 sintética': () => fixtureAberturaV2(),
      'real v2': () => fixtureRealAberturaV2(),
      'v3': () => fixtureAberturaV3(),
    };

    for (final MapEntry(key: nome, value: f) in fixtures.entries) {
      for (final tam in [_pcAlto, const Size(360, 20000)]) {
        testWidgets('$nome em ${tam.width.toInt()} px: sem tabela nem título', (
          t,
        ) async {
          await montarComponente(
            t,
            _vista(Relatorio.deJson(f())),
            tamanho: tam,
          );
          expect(find.text('Resumo por ativo'), findsNothing);
          expect(find.byKey(const Key('secao-g')), findsNothing);
          expect(find.byType(Table), findsNothing);
          expect(find.byKey(const Key('secao-h')), findsOneWidget);
          expect(_cardsGrade, findsWidgets);
          expect(t.takeException(), isNull);
        });
      }
    }

    testWidgets('a barra de filtros vem antes dos ativos', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureRelatorioGuia())),
        tamanho: _pcAlto,
      );
      double y(String k) => t.getTopLeft(find.byKey(Key(k))).dy;
      expect(y('filtros-ativos'), lessThan(y('secao-h')));
    });

    testWidgets('relatório sem ativos mostra sem-ativos', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson({}, dataDoArquivo: '2026-11-26')),
        tamanho: _pcAlto,
      );
      expect(find.byKey(const Key('sem-ativos')), findsOneWidget);
      expect(find.text('Nenhum ativo neste relatório.'), findsOneWidget);
    });

    testWidgets('celular: destaque ganha estrela no card', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureRelatorio27())),
        tamanho: const Size(360, 20000),
      );
      expect(find.byKey(const Key('estrela-grade-PRIO3')), findsOneWidget);
      expect(find.byKey(const Key('estrela-grade-RENT3')), findsNothing);
    });
  });

  group('ordem dos cards', () {
    Relatorio v3() => Relatorio.deJson(fixtureAberturaV3());

    /// Tickers dos cards na ordem de leitura (linha, depois coluna).
    List<String> ordem(WidgetTester t) {
      final pos =
          [
            for (final e in _cardsGrade.evaluate())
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

    Future<void> toque(WidgetTester t, String chave) async {
      final f = find.byKey(Key(chave));
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    testWidgets('ordem inicial, variação, inverter, IFR e volume', (t) async {
      await montarComponente(t, _vista(v3()), tamanho: _pcAlto);
      expect(find.byKey(const Key('ordem-ativos')), findsOneWidget);
      expect(ordem(t), [
        'PETR4', 'VALE3', 'ITUB4', 'WEGE3', 'T1TW34', 'RURA11', 'MGLU3', //
      ]);
      await toque(t, 'ordem-variacao');
      expect(ordem(t), [
        'MGLU3', 'T1TW34', 'PETR4', 'ITUB4', 'WEGE3', 'RURA11', 'VALE3', //
      ]);
      await toque(t, 'ordem-inverter');
      expect(ordem(t), [
        'VALE3', 'RURA11', 'WEGE3', 'ITUB4', 'PETR4', 'T1TW34', 'MGLU3', //
      ]);
      await toque(t, 'ordem-ifr');
      expect(ordem(t), [
        'PETR4', 'RURA11', 'WEGE3', 'ITUB4', 'T1TW34', 'VALE3', 'MGLU3', //
      ]);
      await toque(t, 'ordem-volume');
      expect(ordem(t), [
        'PETR4', 'T1TW34', 'WEGE3', 'VALE3', 'RURA11', 'ITUB4', 'MGLU3', //
      ]);
      await toque(t, 'ordem-radar');
      expect(ordem(t), [
        'PETR4', 'VALE3', 'ITUB4', 'WEGE3', 'T1TW34', 'RURA11', 'MGLU3', //
      ]);
    });

    testWidgets('v1, v2 sintética e real v2: sem seletor nem chip', (t) async {
      for (final f in [
        fixtureRelatorio(),
        fixtureAberturaV2(),
        fixtureRealAberturaV2(),
      ]) {
        await montarComponente(
          t,
          _vista(Relatorio.deJson(f)),
          tamanho: _pcAlto,
        );
        expect(find.byKey(const Key('ordem-ativos')), findsNothing);
        expect(find.byKey(const Key('filtro-com-alertas')), findsNothing);
      }
    });

    testWidgets('Com alertas (PC): só PETR4, VALE3 e T1TW34; com a ordem', (
      t,
    ) async {
      await montarComponente(t, _vista(v3()), tamanho: _pcAlto);
      await toque(t, 'filtro-com-alertas');
      expect(ordem(t), ['PETR4', 'VALE3', 'T1TW34']);
      expect(find.text('3 de 7 ativos'), findsOneWidget);
      await toque(t, 'ordem-variacao');
      expect(ordem(t), ['T1TW34', 'PETR4', 'VALE3']);
      await toque(t, 'filtro-com-alertas');
      expect(ordem(t), hasLength(7));
    });

    testWidgets('Com alertas no celular: dentro de Filtros (N)', (t) async {
      await montarComponente(t, _vista(v3()), tamanho: const Size(360, 20000));
      expect(find.byKey(const Key('filtro-com-alertas')), findsNothing);
      await t.tap(find.byKey(const Key('filtros-alternar')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('filtro-com-alertas')));
      await t.pumpAndSettle();
      expect(ordem(t), ['PETR4', 'VALE3', 'T1TW34']);
      expect(find.text('Filtros (1)'), findsOneWidget);
    });

    testWidgets('o ‹ › do ativo aberto segue a ordem escolhida', (t) async {
      await montarComponente(t, _vista(v3()), tamanho: _pcAlto);
      await toque(t, 'ordem-variacao');
      // ordem: MGLU3, T1TW34, PETR4, ...
      await _abrir(t, 'MGLU3');
      final aberto = find.byKey(const Key('relatorio-ativo'));
      Finder titulo(String tk) =>
          find.descendant(of: aberto, matching: find.text(tk));
      expect(titulo('MGLU3'), findsOneWidget);
      expect(
        t
            .widget<IconButton>(
              find.descendant(
                of: find.byTooltip('Ativo anterior'),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await t.tap(find.byTooltip('Próximo ativo'));
      await t.pumpAndSettle();
      expect(titulo('T1TW34'), findsOneWidget);
    });
  });

  group('filtros e pesquisa', () {
    const celularAlto = Size(360, 20000);
    Relatorio guia() => Relatorio.deJson(fixtureRelatorioGuia());
    final campo = find.byKey(const Key('filtro-busca'));
    Finder cartao(String tk) => find.byKey(Key('grade-$tk'));

    /// No celular os chips começam recolhidos atrás do botão "Filtros (N)".
    Future<void> abrir(WidgetTester t) async {
      await t.tap(find.byKey(const Key('filtros-alternar')));
      await t.pumpAndSettle();
    }

    testWidgets('digitar filtra os cartões', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      expect(find.text('23 de 23 ativos'), findsOneWidget);
      await t.enterText(campo, 'itau');
      await t.pumpAndSettle();
      expect(cartao('RURA11'), findsOneWidget);
      expect(cartao('PETR4'), findsNothing);
      // o termômetro continua com todos
      expect(find.byKey(const Key('selo-termometro-PETR4')), findsOneWidget);
      expect(find.text('1 de 23 ativos'), findsOneWidget);
      expect(find.text('Limpar filtros'), findsOneWidget);
    });

    testWidgets('chips: tipo E leitura; carteira; Limpar filtros', (t) async {
      await montarComponente(
        t,
        VistaRelatorio(
          relatorio: guia(),
          aoAbrirLink: _links.add,
          carteira: const {'PETR4', 'VALE3'},
        ),
        tamanho: celularAlto,
      );
      await abrir(t);
      await t.tap(find.byKey(const Key('chip-tipo-bdr')));
      await t.pump();
      await t.tap(find.byKey(const Key('chip-leitura-negativa')));
      await t.pumpAndSettle();
      expect(cartao('NVDC34'), findsOneWidget);
      expect(cartao('GOGL34'), findsNothing);
      expect(find.text('1 de 23 ativos'), findsOneWidget);
      await t.tap(find.text('Limpar filtros'));
      await t.pumpAndSettle();
      expect(find.text('23 de 23 ativos'), findsOneWidget);
      await t.tap(find.byKey(const Key('chip-carteira')));
      await t.pumpAndSettle();
      expect(find.text('2 de 23 ativos'), findsOneWidget);
      expect(cartao('PETR4'), findsOneWidget);
      expect(cartao('VALE3'), findsOneWidget);
      await t.tap(find.byKey(const Key('chip-com-analise')));
      await t.pump();
      await t.tap(find.byKey(const Key('chip-sem-analise')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('filtro-vazio')), findsOneWidget);
    });

    testWidgets('sem posições carregadas o chip da carteira some', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      await abrir(t);
      expect(find.byKey(const Key('chip-carteira')), findsNothing);
      expect(find.byKey(const Key('chip-destaque')), findsOneWidget);
    });

    testWidgets('nada passa: mensagem e sem cartões', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      await t.enterText(campo, 'zzzz');
      await t.pumpAndSettle();
      expect(find.text('Nenhum ativo com esses filtros'), findsOneWidget);
      expect(_cardsGrade, findsNothing);
      expect(find.text('0 de 23 ativos'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('barra entre os destaques e os ativos', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      double y(String k) => t.getTopLeft(find.byKey(Key(k))).dy;
      expect(y('secao-destaques'), lessThan(y('filtros-ativos')));
      expect(y('filtros-ativos'), lessThan(y('secao-h')));
      expect(
        find.descendant(
          of: find.byKey(const Key('secao-h')),
          matching: find.byKey(const Key('filtros-ativos')),
        ),
        findsNothing,
      );
    });

    testWidgets('celular: chips recolhidos, botão com a contagem', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      expect(campo, findsOneWidget);
      expect(find.text('Filtros (0)'), findsOneWidget);
      expect(find.byKey(const Key('chip-destaque')), findsNothing);
      await abrir(t);
      expect(find.byKey(const Key('chip-destaque')), findsOneWidget);
      await t.tap(find.byKey(const Key('chip-destaque')));
      await t.pump();
      await t.tap(find.byKey(const Key('chip-leitura-mista')));
      await t.pumpAndSettle();
      expect(find.text('Filtros (2)'), findsOneWidget);
      await abrir(t);
      expect(find.byKey(const Key('chip-destaque')), findsNothing);
    });

    testWidgets('PC: chips sempre à vista, sem botão', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: _pcAlto);
      expect(find.byKey(const Key('filtros-alternar')), findsNothing);
      expect(find.byKey(const Key('chip-destaque')), findsOneWidget);
    });

    testWidgets('resultado vazio mantém a barra à vista', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      await t.enterText(campo, 'zzzz');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('filtros-ativos')), findsOneWidget);
      expect(campo, findsOneWidget);
    });

    testWidgets('Com análise e Sem análise', (t) async {
      await montarComponente(t, _vista(guia()), tamanho: celularAlto);
      await abrir(t);
      await t.tap(find.byKey(const Key('chip-com-analise')));
      await t.pumpAndSettle();
      expect(cartao('T1TW34'), findsNothing);
      expect(cartao('GOGL34'), findsNothing);
      expect(cartao('RURA11'), findsNothing);
      expect(cartao('CSNA3'), findsOneWidget);
      await t.tap(find.byKey(const Key('chip-sem-analise')));
      await t.pumpAndSettle();
      expect(cartao('T1TW34'), findsOneWidget);
      expect(cartao('GOGL34'), findsOneWidget);
      expect(cartao('CSNA3'), findsNothing);
      expect(find.text('3 de 23 ativos'), findsOneWidget);
    });

    testWidgets('carteira que passa a falhar desliga o filtro', (t) async {
      final carteira = ValueNotifier<Set<String>?>({'PETR4'});
      addTearDown(carteira.dispose);
      await montarComponente(
        t,
        ValueListenableBuilder<Set<String>?>(
          valueListenable: carteira,
          builder: (_, c, _) => VistaRelatorio(
            relatorio: guia(),
            aoAbrirLink: _links.add,
            carteira: c,
          ),
        ),
        tamanho: celularAlto,
      );
      await abrir(t);
      await t.tap(find.byKey(const Key('chip-carteira')));
      await t.pumpAndSettle();
      expect(find.text('1 de 23 ativos'), findsOneWidget);
      carteira.value = null;
      await t.pumpAndSettle();
      expect(find.text('23 de 23 ativos'), findsOneWidget);
      expect(find.byKey(const Key('chip-carteira')), findsNothing);
    });

    testWidgets('chip de tipo com texto longo não estoura em 360 px', (
      t,
    ) async {
      final j = fixtureRelatorioGuia();
      ((j['ativos'] as List).first as Map)['tipoAtivo'] =
          'um tipo de ativo com um nome muito mas muito longo mesmo';
      await montarComponente(
        t,
        _vista(Relatorio.deJson(j)),
        tamanho: celularAlto,
      );
      await abrir(t);
      expect(t.takeException(), isNull);
      expect(_cardsGrade, findsWidgets);
    });

    for (final tema in [TemaVisual.terminal, TemaVisual.moderno]) {
      testWidgets('360 px sem overflow, tema ${tema.chave}', (t) async {
        await montarComponente(
          t,
          VistaRelatorio(
            relatorio: guia(),
            aoAbrirLink: _links.add,
            carteira: const {'PETR4'},
          ),
          tamanho: celularAlto,
          tema: tema,
        );
        await abrir(t);
        await t.enterText(campo, 'a');
        await t.tap(find.byKey(const Key('chip-leitura-mista')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(_cardsGrade, findsWidgets);
      });
    }
  });

  group('schema 2', () {
    Relatorio abertura() => Relatorio.deJson(fixtureAberturaV2());
    Relatorio fechamento() => Relatorio.deJson(fixtureFechamentoV2());
    double y(WidgetTester t, String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    Finder em(String k, String s) =>
        find.descendant(of: find.byKey(Key(k)), matching: find.text(s));
    const novas = [
      'secao-paineis',
      'secao-agenda',
      'secao-placar-radar',
      'secao-ibovespa',
      'secao-apos-fechamento',
      'glossario-abrir',
    ];

    testWidgets('abertura: painéis de consenso e previsões', (t) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      for (final k in [
        'painel-compra-PETR4',
        'painel-venda-VALE3',
        'painel-dividido-ITUB4',
        'painel-sem-dados-WEGE3',
        'painel-subida-PETR4',
        'painel-queda-VALE3',
        'painel-divididas-ITUB4',
        'painel-sem-previsao-MGLU3',
      ]) {
        expect(
          find.descendant(
            of: find.byKey(const Key('secao-paineis')),
            matching: find.byKey(Key(k)),
          ),
          findsOneWidget,
          reason: k,
        );
      }
      for (final s in [
        'Consenso das casas',
        'Previsões das casas',
        'Compra',
        'Venda',
        'Dividido',
        'Sem recomendação',
        '▲ Subida',
        '▼ Queda',
        'Divididas',
        'Sem previsão',
      ]) {
        expect(em('secao-paineis', s), findsOneWidget, reason: s);
      }
      // grupos vazios (Manter, Estável) somem
      expect(em('secao-paineis', 'Manter'), findsNothing);
      expect(em('secao-paineis', '■ Estável'), findsNothing);
    });

    testWidgets(
      'tocar o chip do painel abre o ativo; ‹ › pela ordem da grade',
      (t) async {
        await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
        await t.tap(find.byKey(const Key('painel-compra-PETR4')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('cartao-PETR4')), findsOneWidget);
        // ordem de exibição: positiva, mista, neutras, negativa
        await t.tap(find.byTooltip('Próximo ativo'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('cartao-ITUB4')), findsOneWidget);
        await _fechar(t);
        await t.tap(find.byKey(const Key('painel-queda-VALE3')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('cartao-VALE3')), findsOneWidget);
        await t.tap(find.byTooltip('Ativo anterior'));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('cartao-MGLU3')), findsOneWidget);
      },
    );

    testWidgets('ticker fora dos ativos vira chip sem toque', (t) async {
      final j = fixtureAberturaV2();
      (j['painelEspecialistas']! as Map)['compra'] = ['PETR4', 'XXXX3'];
      await montarComponente(t, _vista(Relatorio.deJson(j)), tamanho: _pcAlto);
      await t.tap(find.byKey(const Key('painel-compra-XXXX3')));
      await t.pumpAndSettle();
      expect(find.byTooltip('Fechar'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('painéis vazios somem', (t) async {
      final j = fixtureAberturaV2()
        ..['painelEspecialistas'] = {'compra': <String>[], 'neutra': <String>[]}
        ..['painelPrevisoes'] = null;
      await montarComponente(t, _vista(Relatorio.deJson(j)), tamanho: _pcAlto);
      expect(find.byKey(const Key('secao-paineis')), findsNothing);
    });

    testWidgets('abertura: agenda de hoje, glossário e selo do tipo', (
      t,
    ) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      expect(em('secao-agenda', 'Agenda de hoje'), findsOneWidget);
      expect(em('secao-agenda', 'Decisão do Copom'), findsOneWidget);
      expect(em('secao-agenda', '18:30'), findsOneWidget);
      expect(em('secao-agenda', 'ITUB4'), findsOneWidget);
      expect(find.byKey(const Key('secao-placar-radar')), findsNothing);
      expect(find.byKey(const Key('secao-ibovespa')), findsNothing);
      expect(find.byKey(const Key('secao-apos-fechamento')), findsNothing);
      expect(em('secao-a', 'Abertura'), findsOneWidget);
      expect(find.byTooltip('Glossário'), findsOneWidget);
      await t.tap(find.byKey(const Key('glossario-abrir')));
      await t.pumpAndSettle();
      expect(em('glossario', 'Preço-alvo'), findsOneWidget);
      expect(em('glossario', 'Consenso'), findsOneWidget);
      expect(
        em(
          'glossario',
          'A recomendação mais comum entre as casas que cobrem a ação.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('celular: glossário numa folha inferior', (t) async {
      await montarComponente(
        t,
        _vista(abertura()),
        tamanho: const Size(360, 4000),
      );
      await t.tap(find.byKey(const Key('glossario-abrir')));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(em('glossario', 'Preço-alvo'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('fechamento: placar do Radar em barras, na ordem do JSON', (
      t,
    ) async {
      await montarComponente(t, _vista(fechamento()), tamanho: _pcAlto);
      expect(em('secao-placar-radar', 'Placar do Radar'), findsOneWidget);
      final ordem = ['PETR4', 'ITUB4', 'WEGE3', 'MGLU3', 'VALE3'];
      for (var i = 1; i < ordem.length; i++) {
        expect(
          y(t, 'barra-${ordem[i]}'),
          greaterThan(y(t, 'barra-${ordem[i - 1]}')),
          reason: ordem[i],
        );
      }
      double largura(String tk) =>
          t.getSize(find.byKey(Key('barra-$tk'))).width;
      expect(largura('PETR4'), greaterThan(largura('ITUB4')));
      expect(largura('VALE3'), lessThan(largura('PETR4')));
      expect(largura('VALE3'), greaterThan(largura('MGLU3')));
      expect(em('secao-placar-radar', '▲ +3,10%'), findsOneWidget);
      expect(em('secao-placar-radar', '▼ −2,40%'), findsOneWidget);
    });

    testWidgets('fechamento: Ibovespa, depois do fechamento e agenda', (
      t,
    ) async {
      await montarComponente(t, _vista(fechamento()), tamanho: _pcAlto);
      for (final s in [
        'Maiores altas do Ibovespa',
        'EMBR3',
        'Maiores baixas do Ibovespa',
        'CSNA3',
      ]) {
        expect(em('secao-ibovespa', s), findsOneWidget, reason: s);
      }
      // PC: as duas listas lado a lado
      expect(y(t, 'ibovespa-altas'), y(t, 'ibovespa-baixas'));
      expect(
        em(
          'secao-apos-fechamento',
          'Petrobras divulga a produção de '
              'novembro às 19h.',
        ),
        findsOneWidget,
      );
      expect(
        em('secao-apos-fechamento', 'Depois do fechamento'),
        findsOneWidget,
      );
      expect(em('secao-agenda', 'Agenda do próximo pregão'), findsOneWidget);
      expect(em('secao-agenda', 'IPCA-15'), findsOneWidget);
      expect(find.byKey(const Key('glossario-abrir')), findsNothing);
      expect(em('secao-a', 'Fechamento'), findsOneWidget);
      // só o consenso (o painel de previsões é null)
      expect(em('secao-paineis', 'Consenso das casas'), findsOneWidget);
      expect(em('secao-paineis', 'Previsões das casas'), findsNothing);
    });

    testWidgets('celular: listas do Ibovespa uma embaixo da outra', (t) async {
      await montarComponente(
        t,
        _vista(fechamento()),
        tamanho: const Size(360, 8000),
      );
      expect(y(t, 'ibovespa-baixas'), greaterThan(y(t, 'ibovespa-altas')));
      expect(t.takeException(), isNull);
    });

    testWidgets('ordem dos blocos', (t) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      expect(y(t, 'secao-paineis'), greaterThan(y(t, 'secao-e')));
      expect(y(t, 'secao-paineis'), lessThan(y(t, 'secao-f')));
      expect(y(t, 'secao-agenda'), greaterThan(y(t, 'secao-f')));
      expect(y(t, 'secao-agenda'), lessThan(y(t, 'secao-h')));
      await montarComponente(t, _vista(fechamento()), tamanho: _pcAlto);
      final ordem = [
        'secao-e',
        'secao-paineis',
        'secao-placar-radar',
        'secao-ibovespa',
        'secao-apos-fechamento',
        'secao-f',
        'secao-agenda',
        'secao-h',
        'secao-i',
        'secao-j',
      ];
      for (var i = 1; i < ordem.length; i++) {
        expect(
          y(t, ordem[i]),
          greaterThan(y(t, ordem[i - 1])),
          reason: ordem[i],
        );
      }
    });

    testWidgets('schemaVersion 4: aviso e blocos reconhecidos', (t) async {
      await montarComponente(
        t,
        _vista(
          Relatorio.deJson({
            ...fixtureFechamentoV2(),
            'schemaVersion': 4,
            'novidade': <String, Object?>{},
          }),
        ),
        tamanho: _pcAlto,
      );
      expect(find.byKey(const Key('versao-nova')), findsOneWidget);
      expect(find.byKey(const Key('secao-placar-radar')), findsOneWidget);
      await montarComponente(t, _vista(fechamento()), tamanho: _pcAlto);
      expect(find.byKey(const Key('versao-nova')), findsNothing);
    });

    testWidgets('placar com variação ilegível: só o texto, sem barra', (
      t,
    ) async {
      final j = fixtureFechamentoV2();
      (j['destaques']! as Map)['placarRadar'] = [
        {'ticker': 'X', 'variacao': 'n/d'},
      ];
      await montarComponente(t, _vista(Relatorio.deJson(j)), tamanho: _pcAlto);
      expect(t.takeException(), isNull);
      expect(em('secao-placar-radar', 'X'), findsOneWidget);
      expect(em('secao-placar-radar', 'n/d'), findsOneWidget);
      expect(find.byKey(const Key('barra-X')), findsNothing);
    });

    testWidgets('destaques vazios e tipos errados: nada quebra', (t) async {
      final j = fixtureFechamentoV2()
        ..['destaques'] = {
          'maioresAltasIbovespa': 'x',
          'placarRadar': <Object?>[],
          'aposFechamento': <Object?>[],
        }
        ..['agenda'] = [
          1,
          {'evento': null},
        ]
        ..['glossario'] = [
          {'explicacao': 'sem termo'},
        ];
      await montarComponente(t, _vista(Relatorio.deJson(j)), tamanho: _pcAlto);
      expect(t.takeException(), isNull);
      for (final k in [
        'secao-placar-radar',
        'secao-ibovespa',
        'secao-apos-fechamento',
        'secao-agenda',
        'glossario-abrir',
      ]) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
    });

    testWidgets('v1 (26/11): nenhum bloco novo', (t) async {
      await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
      for (final k in novas) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
      expect(em('secao-a', 'Abertura'), findsOneWidget);
    });

    for (final tema in TemaVisual.values) {
      for (final (nome, rel) in [
        ('abertura', abertura),
        ('fechamento', fechamento),
      ]) {
        testWidgets('360 px sem overflow: $nome, ${tema.chave}', (t) async {
          await montarComponente(
            t,
            _vista(rel()),
            tamanho: const Size(360, 8000),
            tema: tema,
          );
          expect(t.takeException(), isNull);
          expect(find.byKey(const Key('secao-paineis')), findsOneWidget);
        });
      }
    }
  });

  group('radar de trading na vista', () {
    double y(WidgetTester t, String k) => t.getTopLeft(find.byKey(Key(k))).dy;

    testWidgets('abertura v3: depois do resumo, antes da agenda e dos ativos', (
      t,
    ) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureAberturaV3())),
        tamanho: _pcAlto,
      );
      expect(find.byKey(const Key('secao-radar-trading')), findsOneWidget);
      expect(y(t, 'secao-radar-trading'), greaterThan(y(t, 'secao-e')));
      expect(y(t, 'secao-radar-trading'), lessThan(y(t, 'secao-agenda')));
      expect(y(t, 'secao-radar-trading'), lessThan(y(t, 'secao-h')));
    });

    testWidgets('fechamento v3: radar, agenda, placar, ativos', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureFechamentoV3())),
        tamanho: _pcAlto,
      );
      final ordem = [
        'secao-radar-trading',
        'secao-agenda',
        'secao-placar-radar',
        'secao-h',
      ];
      for (final k in ordem) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      for (var i = 1; i < ordem.length; i++) {
        expect(
          y(t, ordem[i]),
          greaterThan(y(t, ordem[i - 1])),
          reason: ordem[i],
        );
      }
    });

    testWidgets('v1, v2 sintética e reais v2: sem radar', (t) async {
      for (final f in [
        fixtureRelatorio(),
        fixtureAberturaV2(),
        fixtureFechamentoV2(),
        fixtureRealAberturaV2(),
        fixtureRealFechamentoV2(),
      ]) {
        await montarComponente(
          t,
          _vista(Relatorio.deJson(f)),
          tamanho: _pcAlto,
        );
        expect(find.byKey(const Key('secao-radar-trading')), findsNothing);
        expect(t.takeException(), isNull);
      }
    });

    testWidgets('tocar num ticker do Radar abre o ativo certo', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureAberturaV3())),
        tamanho: _pcAlto,
      );
      await t.tap(find.byKey(const Key('radar-item-altas-ITUB4')));
      await t.pumpAndSettle();
      final aberto = find.byKey(const Key('relatorio-ativo'));
      expect(aberto, findsOneWidget);
      expect(
        find.descendant(of: aberto, matching: find.text('ITUB4')),
        findsOneWidget,
      );
    });

    testWidgets('o Radar abre pela ordem escolhida, sem filtros', (t) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureAberturaV3())),
        tamanho: _pcAlto,
      );
      await t.tap(find.byKey(const Key('ordem-variacao')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('filtro-com-alertas')));
      await t.pumpAndSettle();
      // WEGE3 não passa no filtro, mas o Radar abre pela lista inteira
      await t.tap(find.byKey(const Key('radar-aba-semanas52')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('radar-item-semanas52-WEGE3')));
      await t.pumpAndSettle();
      final aberto = find.byKey(const Key('relatorio-ativo'));
      expect(
        find.descendant(of: aberto, matching: find.text('WEGE3')),
        findsOneWidget,
      );
    });

    testWidgets('360 px sem overflow (abertura e fechamento v3)', (t) async {
      for (final f in [fixtureAberturaV3(), fixtureFechamentoV3()]) {
        await montarComponente(
          t,
          _vista(Relatorio.deJson(f)),
          tamanho: const Size(360, 8000),
        );
        expect(t.takeException(), isNull);
        expect(find.byKey(const Key('secao-radar-trading')), findsOneWidget);
      }
    });
  });

  group('layout de trading', () {
    Relatorio abertura() => Relatorio.deJson(fixtureAberturaV3());
    Relatorio fechamento() => Relatorio.deJson(fixtureFechamentoV3());
    double y(WidgetTester t, String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    Finder em(String k, Finder f) =>
        find.descendant(of: find.byKey(Key(k)), matching: f);
    Future<void> abrirRecolhivel(WidgetTester t, String id) async {
      final f = find.byKey(Key('recolhivel-$id-cabecalho'));
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    void ordenadas(WidgetTester t, List<String> chaves) {
      for (final k in chaves) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      for (var i = 1; i < chaves.length; i++) {
        expect(
          y(t, chaves[i]),
          greaterThan(y(t, chaves[i - 1])),
          reason: '${chaves[i]} depois de ${chaves[i - 1]}',
        );
      }
    }

    testWidgets('ordem da abertura v3', (t) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      ordenadas(t, [
        'secao-a',
        'secao-e',
        'secao-radar-trading',
        'secao-agenda',
        'filtros-ativos',
        'ordem-ativos',
        'secao-h',
        'recolhivel-leitura',
        'recolhivel-paineis',
        'recolhivel-glossario',
        'secao-i',
        'secao-j',
      ]);
      // a legenda, o termômetro e os painéis não ficam soltos
      for (final k in ['secao-c', 'secao-f', 'secao-paineis']) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
      expect(y(t, 'secao-d'), lessThan(y(t, 'secao-e')));
    });

    testWidgets('ordem do fechamento v3', (t) async {
      await montarComponente(t, _vista(fechamento()), tamanho: _pcAlto);
      ordenadas(t, [
        'secao-radar-trading',
        'secao-agenda',
        'secao-placar-radar',
        'secao-ibovespa',
        'secao-apos-fechamento',
        'secao-h',
        'recolhivel-leitura',
      ]);
    });

    testWidgets('recolhíveis nascem fechados, com o resumo do termômetro', (
      t,
    ) async {
      final r = abertura();
      await montarComponente(t, _vista(r), tamanho: _pcAlto);
      for (final id in ['leitura', 'paineis', 'glossario']) {
        expect(
          find.byKey(Key('recolhivel-$id-conteudo')),
          findsNothing,
          reason: id,
        );
      }
      expect(find.text('Leitura das notícias'), findsOneWidget);
      expect(find.text('Especialistas e previsões das casas'), findsOneWidget);
      expect(find.text('Glossário'), findsWidgets);
      expect(find.text(textoTermometro(r.termometro)), findsOneWidget);
      expect(find.byKey(const Key('secao-f')), findsNothing);
    });

    testWidgets('abrir Leitura das notícias mostra legenda e termômetro', (
      t,
    ) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      await abrirRecolhivel(t, 'leitura');
      expect(
        find.byKey(const Key('recolhivel-leitura-conteudo')),
        findsOneWidget,
      );
      expect(
        em('recolhivel-leitura', find.byKey(const Key('secao-c'))),
        findsOneWidget,
      );
      expect(
        em('recolhivel-leitura', find.byKey(const Key('secao-f'))),
        findsOneWidget,
      );
    });

    testWidgets('abrir os painéis mostra o consenso e o chip abre o ativo', (
      t,
    ) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      await abrirRecolhivel(t, 'paineis');
      expect(find.text('Consenso das casas'), findsOneWidget);
      await t.tap(find.byKey(const Key('painel-compra-PETR4')));
      await t.pumpAndSettle();
      final aberto = find.byKey(const Key('relatorio-ativo'));
      expect(
        find.descendant(of: aberto, matching: find.text('PETR4')),
        findsOneWidget,
      );
    });

    testWidgets('fechamento v3: o painel de previsões não existe', (t) async {
      await montarComponente(t, _vista(fechamento()), tamanho: _pcAlto);
      await abrirRecolhivel(t, 'paineis');
      expect(find.text('Consenso das casas'), findsOneWidget);
      expect(find.text('Previsões das casas'), findsNothing);
    });

    testWidgets('o glossário recolhível mostra os termos', (t) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      await abrirRecolhivel(t, 'glossario');
      expect(em('recolhivel-glossario', find.text('IFR')), findsOneWidget);
      expect(find.byKey(const Key('glossario-abrir')), findsOneWidget);
    });

    for (final (nome, json) in <(String, Map<String, Object?> Function())>[
      ('v1', fixtureRelatorio),
      ('v2 sintética', fixtureAberturaV2),
      ('v2 fechamento sintética', fixtureFechamentoV2),
      ('real v2 abertura', fixtureRealAberturaV2),
      ('real v2 fechamento', fixtureRealFechamentoV2),
    ]) {
      for (final tam in [_pcAlto, const Size(360, 20000)]) {
        testWidgets('compatibilidade: $nome em ${tam.width.toInt()} px', (
          t,
        ) async {
          await montarComponente(
            t,
            _vista(Relatorio.deJson(json())),
            tamanho: tam,
          );
          expect(t.takeException(), isNull);
          for (final k in [
            'secao-radar-trading',
            'ordem-ativos',
            'filtro-com-alertas',
            'recolhivel-leitura',
            'recolhivel-paineis',
            'recolhivel-glossario',
          ]) {
            expect(find.byKey(Key(k)), findsNothing, reason: k);
          }
          // a legenda e o termômetro ficam onde sempre estiveram
          expect(find.byKey(const Key('secao-c')), findsOneWidget);
          expect(find.byKey(const Key('secao-f')), findsOneWidget);
          expect(y(t, 'secao-f'), lessThan(y(t, 'secao-h')));
          if (nome.startsWith('real v2')) {
            expect(_cardsGrade, findsNWidgets(23));
          }
        });
      }
    }

    testWidgets('v2 com painéis: legenda, painéis e termômetro como antes', (
      t,
    ) async {
      await montarComponente(
        t,
        _vista(Relatorio.deJson(fixtureAberturaV2())),
        tamanho: _pcAlto,
      );
      ordenadas(t, [
        'secao-c',
        'secao-e',
        'secao-paineis',
        'secao-f',
        'secao-agenda',
        'filtros-ativos',
        'secao-h',
      ]);
    });

    testWidgets('v3 sem radarTrading mas com trading nos ativos', (t) async {
      final json = fixtureAberturaV3()..remove('radarTrading');
      await montarComponente(
        t,
        _vista(Relatorio.deJson(json)),
        tamanho: _pcAlto,
      );
      expect(find.byKey(const Key('secao-radar-trading')), findsNothing);
      expect(find.byKey(const Key('ordem-ativos')), findsOneWidget);
      expect(find.byKey(const Key('recolhivel-leitura')), findsOneWidget);
      expect(find.byKey(const Key('grade-ifr-PETR4')), findsOneWidget);
    });

    testWidgets('v3 com radarTrading e sem trading nos ativos', (t) async {
      final json = fixtureAberturaV3();
      for (final a in json['ativos']! as List) {
        (a as Map<String, Object?>).remove('trading');
      }
      await montarComponente(
        t,
        _vista(Relatorio.deJson(json)),
        tamanho: _pcAlto,
      );
      expect(find.byKey(const Key('secao-radar-trading')), findsOneWidget);
      expect(find.byKey(const Key('ordem-ativos')), findsOneWidget);
      expect(find.byKey(const Key('grade-ifr-PETR4')), findsNothing);
      // sem trading, a ordem por variação cai para o preço
      await t.tap(find.byKey(const Key('ordem-variacao')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('schemaVersion 3 sem aviso; 4 com aviso e com o Radar', (
      t,
    ) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      expect(find.byKey(const Key('versao-nova')), findsNothing);
      final json = fixtureAberturaV3()..['schemaVersion'] = 4;
      await montarComponente(
        t,
        _vista(Relatorio.deJson(json)),
        tamanho: _pcAlto,
      );
      expect(find.byKey(const Key('versao-nova')), findsOneWidget);
      expect(find.byKey(const Key('secao-radar-trading')), findsOneWidget);
    });

    testWidgets('navegação pela lista filtrada: só entre os filtrados', (
      t,
    ) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      await t.tap(find.byKey(const Key('filtro-com-alertas')));
      await t.pumpAndSettle();
      await _abrir(t, 'PETR4');
      final aberto = find.byKey(const Key('relatorio-ativo'));
      Finder titulo(String tk) =>
          find.descendant(of: aberto, matching: find.text(tk));
      IconButton seta(String dica) => t.widget<IconButton>(
        find.descendant(
          of: find.byTooltip(dica),
          matching: find.byType(IconButton),
        ),
      );
      expect(titulo('PETR4'), findsOneWidget);
      await t.tap(find.byTooltip('Próximo ativo'));
      await t.pumpAndSettle();
      expect(titulo('VALE3'), findsOneWidget);
      await t.tap(find.byTooltip('Próximo ativo'));
      await t.pumpAndSettle();
      expect(titulo('T1TW34'), findsOneWidget);
      expect(seta('Próximo ativo').onPressed, isNull);
    });

    testWidgets('relatório trocado por um sem trading liga o layout v2', (
      t,
    ) async {
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      await t.tap(find.byKey(const Key('filtro-com-alertas')));
      await t.pumpAndSettle();
      expect(find.text('3 de 7 ativos'), findsOneWidget);
      await montarComponente(t, _vista(_fixture()), tamanho: _pcAlto);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('filtro-com-alertas')), findsNothing);
      expect(find.byKey(const Key('ordem-ativos')), findsNothing);
      expect(find.text('22 de 22 ativos'), findsOneWidget);
      // e o filtro não volta ligado quando um relatório com trading chega
      await montarComponente(t, _vista(abertura()), tamanho: _pcAlto);
      await t.pumpAndSettle();
      expect(find.text('7 de 7 ativos'), findsOneWidget);
    });

    testWidgets('360 px sem overflow, nos quatro temas', (t) async {
      for (final tema in TemaVisual.values) {
        for (final r in [abertura(), fechamento()]) {
          await montarComponente(
            t,
            _vista(r),
            tamanho: const Size(360, 8000),
            tema: tema,
          );
          await abrirRecolhivel(t, 'leitura');
          expect(t.takeException(), isNull, reason: tema.chave);
        }
      }
    });
  });
}
