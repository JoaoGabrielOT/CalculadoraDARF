import 'package:calculadoradarf/nucleo/relatorios/guia.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio/fixture_relatorio.dart';

void main() {
  test('fixture real: todos os campos, 22 ativos, termômetro somando 22', () {
    final r = Relatorio.deJson(fixtureRelatorio());
    expect(
      (r.schemaVersion, r.tipo, r.data),
      (1, TipoRelatorio.abertura, '2026-11-26'),
    );
    expect(r.dataExtenso, 'Quinta-feira, 26 de novembro de 2026');
    expect(r.titulo, 'Relatório de Abertura de Mercado — 26/11/2026');
    expect(r.geradoEm, '2026-11-26T15:40:00-03:00');
    expect(
      (
        r.origemAtivos!.planilha,
        r.origemAtivos!.aba,
        r.origemAtivos!.quantidade,
      ),
      ('Calculadora DARF', 'Radar', 22),
    );
    expect(
      (r.avisosTopo.length, r.alertas.length, r.indicadores.length),
      (1, 1, 6),
    );
    final i = r.indicadores.first;
    expect(
      (i.nome, i.valor, i.variacao, i.direcao),
      ('Ibovespa', '174.204 pts', '+4,51%', Direcao.alta),
    );
    expect(r.resumo, startsWith('O Ibovespa fechou ontem'));
    expect(r.ativos, hasLength(22));
    expect(r.ativos.map((a) => a.posicao), List.generate(22, (i) => i));
    expect(r.termometro.total, 22);
    expect(
      (
        r.termometro.positiva,
        r.termometro.mista,
        r.termometro.neutra,
        r.termometro.negativa,
      ),
      (7, 7, 3, 5),
    );
    expect(r.termometroDiverge, isFalse);
    final csn = r.ativos.first;
    expect(
      (csn.ticker, csn.leitura, csn.tipoAtivo, csn.explicacao),
      ('CSNA3', Leitura.negativa, 'acao', null),
    );
    expect(
      (
        csn.preco!.texto,
        csn.preco!.valor,
        csn.preco!.data,
        csn.preco!.variacao,
        csn.preco!.direcao,
        csn.preco!.observacao,
      ),
      ('R\$ 3,45', 3.45, '2026-11-25', '+6,48%', Direcao.alta, 'no dia'),
    );
    final ttwo = r.ativos[1];
    expect(ttwo.explicacao, isNotNull);
    expect(
      (
        ttwo.precoExterior!.ticker,
        ttwo.precoExterior!.bolsa,
        ttwo.precoExterior!.texto,
        ttwo.precoExterior!.data,
      ),
      ('TTWO', 'Nasdaq', 'US\$ 216,54', '2026-11-18'),
    );
    expect(
      (ttwo.preco!.texto, ttwo.preco!.valor, ttwo.preco!.data),
      ('Não confirmado', null, null),
    );
    final taee = r.ativos.firstWhere((a) => a.ticker == 'TAEE11');
    final e = taee.especialistas.itens.single;
    expect(
      (e.casa, e.recomendacao, e.precoAlvo, e.data),
      ('BTG Pactual', 'venda', 'R\$ 40,00', '2026-11-11'),
    );
    expect(e.url, startsWith('https://'));
    expect(r.ativos.where((a) => a.explicacao != null).map((a) => a.ticker), [
      'T1TW34',
      'GOGL34',
      'RURA11',
    ]);
    expect(r.educacaoRisco!.titulo, 'Como limitar o risco a 1% do capital');
    expect(r.aviso, startsWith('Este relatório é educacional'));
    expect(r.fontesCenario, hasLength(4));
    expect(r.versaoNova, isFalse);
  });

  test('relatório mínimo não trava', () {
    final r = Relatorio.deJson({}, dataDoArquivo: '2026-11-26');
    expect(r.data, '2026-11-26');
    for (final l in [
      r.ativos,
      r.indicadores,
      r.avisosTopo,
      r.alertas,
      r.fontesCenario,
    ]) {
      expect(l, isEmpty);
    }
    expect(
      (r.titulo, r.resumo, r.educacaoRisco, r.aviso),
      (null, null, null, null),
    );
    expect(r.termometro.total, 0);
  });

  test('campos com tipo errado viram null', () {
    final r = Relatorio.deJson({
      'titulo': 3,
      'ativos': [
        {'ticker': 7, 'preco': 'x', 'especialistas': null, 'fontes': 'y'},
      ],
    });
    expect(r.titulo, isNull);
    final a = r.ativos.single;
    expect(a.ticker, '—');
    expect(a.preco, isNull);
    expect(a.especialistas.itens, isEmpty);
    expect(a.fontes, isEmpty);
  });

  test('enum desconhecido vira neutra', () {
    expect(leituraDe('otima'), Leitura.neutra);
    expect(leituraDe(null), Leitura.neutra);
    expect(direcaoDe('subindo'), Direcao.neutra);
    expect(direcaoDe(null), Direcao.neutra);
    final r = Relatorio.deJson({
      'indicadores': [
        {'nome': 'X', 'valor': '1', 'direcao': 'subindo'},
      ],
      'ativos': [
        {'ticker': 'A', 'leitura': 'otima'},
      ],
    });
    expect(r.indicadores.single.direcao, Direcao.neutra);
    expect(r.ativos.single.leitura, Leitura.neutra);
  });

  test('fontes: nome ausente usa a url; sem url é descartada', () {
    final r = Relatorio.deJson({
      'fontesCenario': [
        {'url': 'https://a'},
        {'nome': 'só nome'},
        {'nome': 'B', 'url': 'https://b'},
        'lixo',
      ],
    });
    expect(r.fontesCenario.map((f) => (f.nome, f.url)), [
      ('https://a', 'https://a'),
      ('B', 'https://b'),
    ]);
  });

  test('campos extras são ignorados', () {
    final base = Relatorio.deJson(fixtureRelatorio());
    final f = fixtureRelatorio();
    f['novo'] = {'a': 1};
    ((f['ativos'] as List).first as Map)['novo'] = {'a': 1};
    final r = Relatorio.deJson(f);
    expect(r.ativos.map((a) => a.ticker), base.ativos.map((a) => a.ticker));
    expect(r.termometro.total, base.termometro.total);
    expect(r.ativos.first.preco!.texto, base.ativos.first.preco!.texto);
  });

  test('schemaVersion 4 renderiza com aviso', () {
    final f = fixtureRelatorio()..['schemaVersion'] = 4;
    final r = Relatorio.deJson(f);
    expect(r.versaoNova, isTrue);
    expect(r.ativos.length, 22);
  });

  test('ativos em ordem de posição', () {
    final r = Relatorio.deJson({
      'ativos': [
        {'ticker': 'C', 'posicao': 2},
        {'ticker': 'A', 'posicao': 0},
        {'ticker': 'N', 'posicao': null},
        {'ticker': 'B', 'posicao': 1},
        {'ticker': 'M'},
      ],
    });
    expect(r.ativos.map((a) => a.ticker), ['A', 'B', 'C', 'N', 'M']);
  });

  test('0, 1 e 60 ativos', () {
    for (final n in [0, 1, 60]) {
      final r = Relatorio.deJson(fixtureComAtivos(n));
      expect(r.ativos.length, n);
      expect(r.termometro.total, n);
    }
  });

  test('termômetro divergente: vale o do JSON', () {
    final f = fixtureRelatorio()
      ..['termometro'] = {
        'positiva': 1,
        'mista': 0,
        'neutra': 0,
        'negativa': 0,
      };
    final r = Relatorio.deJson(f);
    expect(r.termometro.total, 1);
    expect(r.contagemAtivos.total, 22);
    expect(r.termometroDoJson, isTrue);
    expect(r.termometroDiverge, isTrue);
  });

  test('termômetro ausente: contado pelos ativos', () {
    final f = fixtureRelatorio()..remove('termometro');
    final r = Relatorio.deJson(f);
    expect(
      (
        r.termometro.positiva,
        r.termometro.mista,
        r.termometro.neutra,
        r.termometro.negativa,
      ),
      (7, 7, 3, 5),
    );
    expect(r.termometroDoJson, isFalse);
    expect(r.termometroDiverge, isFalse);
  });

  test('data do JSON inválida usa a do arquivo', () {
    expect(
      Relatorio.deJson({
        'data': '26/11/2026',
      }, dataDoArquivo: '2026-11-26').data,
      '2026-11-26',
    );
    expect(
      Relatorio.deJson({
        'data': '2026-02-30',
      }, dataDoArquivo: '2026-11-26').data,
      '2026-11-26',
    );
    expect(
      Relatorio.deJson({
        'data': '2026-11-25',
      }, dataDoArquivo: '2026-11-26').data,
      '2026-11-25',
    );
  });

  test('JSON que não é objeto lança FormatException', () {
    expect(() => Relatorio.deJson([1, 2]), throwsFormatException);
    expect(() => Relatorio.deJson(null), throwsFormatException);
  });

  test('número infinito não trava', () {
    final r = Relatorio.deJson({
      'schemaVersion': double.infinity,
      'ativos': [
        {
          'posicao': double.infinity,
          'ticker': 'A',
          'preco': {'valor': double.infinity},
        },
      ],
      'origemAtivos': {'quantidade': double.infinity},
    });
    expect(r.schemaVersion, 1);
    expect(r.ativos.single.posicao, isNull);
    expect(r.origemAtivos!.quantidade, isNull);
    expect(r.ativos.single.preco!.valor, isNull);
    expect(Relatorio.deJson({'schemaVersion': double.nan}).schemaVersion, 1);
  });

  test('enum ignora maiúsculas e espaços', () {
    expect(leituraDe(' Positiva '), Leitura.positiva);
    expect(direcaoDe('QUEDA'), Direcao.queda);
  });

  test(
    'termômetro: negativos viram 0; sem chaves numéricas conta pelos ativos',
    () {
      final neg = Relatorio.deJson({
        'termometro': {'positiva': -3, 'mista': 2},
      });
      expect((neg.termometro.positiva, neg.termometro.mista), (0, 2));
      for (final t in [
        <String, Object?>{},
        {'positiva': 'x', 'outra': 1},
      ]) {
        final r = Relatorio.deJson({
          'termometro': t,
          'ativos': [
            {'ticker': 'A', 'leitura': 'mista'},
          ],
        });
        expect(r.termometroDoJson, isFalse);
        expect(r.termometro.mista, 1);
        expect(r.termometroDiverge, isFalse);
      }
    },
  );

  test('tipo errado dentro dos sub-objetos', () {
    final r = Relatorio.deJson({
      'termometro': 'x',
      'indicadores': [null, 3],
      'ativos': [
        {
          'ticker': 'A',
          'preco': {'valor': '3,45', 'texto': 'R\$ 3,45'},
        },
      ],
    });
    expect(r.indicadores, isEmpty);
    expect(r.termometroDoJson, isFalse);
    expect(r.ativos.single.preco!.valor, isNull);
    expect(r.ativos.single.preco!.texto, 'R\$ 3,45');
  });

  group('consenso, placar, classificação e potencial', () {
    AtivoRelatorio ativo(Relatorio r, String t) =>
        r.ativos.firstWhere((a) => a.ticker == t);

    test('fixture de 27/11', () {
      final r = Relatorio.deJson(fixtureRelatorio27());
      final e = ativo(r, 'BPAC11').especialistas;
      expect(e.consenso, 'compra');
      expect(e.placar, const Placar(compra: 2, neutra: 1, venda: 0));
      expect(e.placar!.total, 3);
      expect(e.itens[0].classificacao, 'compra');
      expect(
        ativo(r, 'LREN3').especialistas.itens[0].potencial,
        '+39,7% até o alvo, com o preço de 26/11',
      );
    });

    test('placar inválido vira null', () {
      for (final p in [
        {'compra': 1.5, 'neutra': 0, 'venda': 0},
        {'compra': -1, 'neutra': 0, 'venda': 0},
        {'compra': 1},
      ]) {
        expect(Especialistas.deJson({'placar': p}).placar, isNull);
      }
    });

    test('consenso é normalizado; fixture de 26/11 não tem os campos', () {
      expect(
        Especialistas.deJson({'consenso': '  Compra '}).consenso,
        'compra',
      );
      final r = Relatorio.deJson(fixtureRelatorio());
      final e = ativo(r, 'BPAC11').especialistas;
      expect((e.consenso, e.placar), (null, null));
    });
  });

  group('guia dos especialistas', () {
    AtivoRelatorio ativo(Relatorio r, String t) =>
        r.ativos.firstWhere((a) => a.ticker == t);

    test('fixture guia: campos de especialistas e itens', () {
      final r = Relatorio.deJson(fixtureRelatorioGuia());
      final e = ativo(r, 'BPAC11').especialistas;
      expect(e.precoReferencia, 'R\$ 56,90 em 26/11');
      expect(e.alvoMedio, 'R\$ 67,67');
      expect(e.alvoMin, 'R\$ 60,00');
      expect(e.alvoMax, 'R\$ 72,00');
      expect(e.potencialMedio, '+18,9%');
      expect(e.guiaLeigo, startsWith('2 de 3 casas indicam COMPRAR'));
      expect(e.itens[0].motivo, startsWith('Mantém a visão positiva'));
      expect(e.itens[0].fraseGuia, startsWith('O Safra indica COMPRAR'));
      final t = ativo(r, 'TAEE11').especialistas.itens[1];
      expect(t.precoAlvoValor, 43.5);
      expect(t.moedaAlvo, 'BRL');
      expect(t.prazoAlvo, 'fim de 2027');
    });

    test('precoAlvoValor em texto vira null', () {
      expect(
        ItemEspecialista.deJson({'precoAlvoValor': '43,5'})!.precoAlvoValor,
        isNull,
      );
    });

    test('fixture de 26/11 não tem os campos; temGuia', () {
      final r = Relatorio.deJson(fixtureRelatorio());
      final e = ativo(r, 'BPAC11').especialistas;
      expect([
        e.precoReferencia,
        e.alvoMedio,
        e.alvoMin,
        e.alvoMax,
        e.potencialMedio,
        e.guiaLeigo,
        e.itens[0].precoAlvoValor,
        e.itens[0].moedaAlvo,
        e.itens[0].prazoAlvo,
        e.itens[0].motivo,
        e.itens[0].fraseGuia,
      ], everyElement(isNull));
      expect(temGuia(r), isFalse);
      expect(temGuia(Relatorio.deJson(fixtureRelatorio27())), isFalse);
      expect(temGuia(Relatorio.deJson(fixtureRelatorioGuia())), isTrue);
    });

    test('temGuia por cada campo', () {
      Relatorio com(Map<String, Object?> esp) => Relatorio.deJson({
        'schemaVersion': 1,
        'ativos': [
          {'ticker': 'X', 'especialistas': esp},
        ],
      });
      expect(temGuia(com({'guiaLeigo': 'a'})), isTrue);
      expect(temGuia(com({'alvoMedio': 'R\$ 1'})), isTrue);
      expect(
        temGuia(
          com({
            'itens': [
              {'fraseGuia': 'f'},
            ],
          }),
        ),
        isTrue,
      );
      expect(
        temGuia(
          com({
            'itens': [
              {'motivo': 'm'},
            ],
          }),
        ),
        isTrue,
      );
      expect(temGuia(com({'resumo': 'r'})), isFalse);
    });

    test('precoAlvoValor: NaN e infinito viram null; inteiro vira double', () {
      double? v(Object? x) =>
          ItemEspecialista.deJson({'precoAlvoValor': x})!.precoAlvoValor;
      expect(v(double.nan), isNull);
      expect(v(double.infinity), isNull);
      expect(v(43), 43.0);
      expect(v(43), isA<double>());
    });

    test('fraseSemMotivo', () {
      expect(fraseSemMotivo('Motivo: acha caro.', 'Acha caro.'), '');
      expect(
        fraseSemMotivo('O X indica MANTER. Motivo: acha caro.', 'Acha caro.'),
        'O X indica MANTER.',
      );
      expect(
        fraseSemMotivo('O X indica MANTER. Motivo: acha caro.', ' ACHA CARO '),
        'O X indica MANTER.',
      );
      expect(
        fraseSemMotivo('O X indica MANTER. Motivo: acha caro.', 'Outro.'),
        'O X indica MANTER. Motivo: acha caro.',
      );
      expect(fraseSemMotivo('O X indica MANTER.', null), 'O X indica MANTER.');
    });
  });

  group('schema 2', () {
    AtivoRelatorio ativo(Relatorio r, String t) =>
        r.ativos.firstWhere((a) => a.ticker == t);
    Relatorio abertura() => Relatorio.deJson(fixtureAberturaV2());
    Relatorio fechamento() => Relatorio.deJson(fixtureFechamentoV2());

    test('abertura v2', () {
      final r = abertura();
      expect(
        (r.schemaVersion, r.tipo, r.data, r.versaoNova),
        (2, TipoRelatorio.abertura, '2026-12-01', false),
      );
      expect(r.destaques, isNull);
      expect(r.agenda, hasLength(2));
      expect(r.agenda[1].ativos, ['ITUB4']);
      expect(
        (r.agenda[1].horario, r.agenda[1].evento),
        ('18:30', 'Decisão do Copom'),
      );
      expect(r.glossario, hasLength(2));
      expect(r.glossario.first.termo, 'Preço-alvo');
      expect(r.glossario.first.explicacao, isNotNull);
      expect(r.painelEspecialistas!.semDados, ['WEGE3', 'MGLU3']);
      expect(r.painelEspecialistas!.compra, ['PETR4']);
      expect(r.painelEspecialistas!.neutra, isEmpty);
      expect(r.painelEspecialistas!.vazio, isFalse);
      expect(r.painelPrevisoes!.estavel, isEmpty);
      expect(r.painelPrevisoes!.dividido, ['ITUB4']);
      expect(r.ativos.map((a) => a.ticker), [
        'PETR4',
        'VALE3',
        'ITUB4',
        'WEGE3',
        'MGLU3',
      ]);
      expect(r.termometroDiverge, isFalse);
    });

    test('PETR4 da abertura', () {
      final a = ativo(abertura(), 'PETR4');
      expect(a.preco!.variacaoMes, '−3,40%');
      expect(a.preco!.variacaoSemana, '+2,10%');
      expect(a.preco!.moeda, 'BRL');
      expect(a.preco!.variacao, '+1,20%');
      final e = a.especialistas;
      expect(e.previsaoConsenso, PrevisaoConsenso.subida);
      expect(e.consensoTexto, '2 de 3 casas recomendam compra.');
      expect(e.fontePlacar, isNotNull);
      expect(e.previsaoTexto, isNotNull);
      final p = e.placarPrevisoes!;
      expect((p.subida, p.queda, p.estavel, p.total), (2, 0, 1, 3));
      expect(e.alvoMedio, 'R\$ 45,00');
      expect(e.alvoMedioValor, 45.0);
      expect(e.alvoMinValor, 40.0);
      expect(e.alvoMaxValor, 50.0);
      expect(e.precoReferenciaValor, 38.5);
      expect(e.mudancasRecentes, hasLength(1));
      expect(e.temDados, isTrue);
      expect(e.itens, hasLength(3));
      expect(e.itens[0].analista, 'Ana Souza');
      expect(e.itens[0].direcaoEsperada, DirecaoPrevista.subida);
      expect(e.itens[1].analista, isNull);
      expect(e.itens[1].direcaoEsperada, isNull);
      expect(e.previsoes, hasLength(2));
      final p0 = e.previsoes[0];
      expect(
        (p0.fonte, p0.tipo, p0.direcao, p0.horizonte, p0.niveis, p0.url),
        (
          'BTG Pactual',
          TipoPrevisao.precoAlvo,
          DirecaoPrevista.subida,
          '12 meses',
          'R\$ 48,00',
          'https://exemplo.com/btg',
        ),
      );
      expect(p0.data, '2026-11-27');
      expect(e.previsoes[1].tipo, TipoPrevisao.analiseTecnica);
      expect(e.previsoes[1].direcao, DirecaoPrevista.estavel);
      expect(e.previsoes[1].niveis, '37,00 · 40,00');
      // O modelo não filtra o link; quem filtra é a tela (linkSeguro).
      expect(e.previsoes[1].url, 'javascript:alert(1)');
      expect(a.proximosEventos, hasLength(1));
      expect((a.pregao, a.comparacaoManha), (null, null));
    });

    test('VALE3 alvo numérico', () {
      final a = ativo(abertura(), 'VALE3');
      expect(a.especialistas.alvoMedio, '52,30');
      expect(a.especialistas.alvoMedioValor, 52.3);
      expect(a.especialistas.alvoMinValor, isNull);
      expect(a.especialistas.previsaoConsenso, PrevisaoConsenso.queda);
      expect(a.especialistas.previsoes, isEmpty);
      expect(a.precoExterior!.moeda, 'USD');
    });

    test('ITUB4 dividido', () {
      final e = ativo(abertura(), 'ITUB4').especialistas;
      expect(
        (e.consenso, e.previsaoConsenso),
        ('dividido', PrevisaoConsenso.dividido),
      );
      expect(e.temDados, isTrue);
    });

    test('ativo sem especialistas', () {
      final r = abertura();
      final w = ativo(r, 'WEGE3').especialistas;
      expect(w.temDados, isFalse);
      expect(w.itens, isEmpty);
      expect(w.previsoes, isEmpty);
      expect(w.mudancasRecentes, isEmpty);
      expect(w.previsaoConsenso, isNull);
      final m = ativo(r, 'MGLU3');
      expect(m.preco, isNull);
      expect(m.especialistas.consenso, 'sem_dados');
      expect(m.especialistas.previsaoConsenso, PrevisaoConsenso.semDados);
      expect(m.especialistas.temDados, isTrue);
    });

    test('fechamento v2', () {
      final r = fechamento();
      expect(r.tipo, TipoRelatorio.fechamento);
      expect(r.versaoNova, isFalse);
      expect(r.painelPrevisoes, isNull);
      expect(r.glossario, isEmpty);
      expect(r.agenda.single.evento, 'IPCA-15');
      expect(r.agenda.single.ativos, isEmpty);
      final d = r.destaques!;
      expect(d.vazio, isFalse);
      expect(d.placarRadar.map((v) => v.ticker), [
        'PETR4',
        'ITUB4',
        'WEGE3',
        'MGLU3',
        'VALE3',
      ]);
      expect(d.placarRadar.last.percentual, -2.4);
      expect(d.placarRadar.last.direcao, Direcao.queda);
      expect(d.placarRadar.last.variacao, '−2,40%');
      expect(d.placarRadar[2].direcao, Direcao.neutra);
      final bbas = d.maioresAltasIbovespa[2];
      expect(
        (bbas.ticker, bbas.variacao, bbas.percentual, bbas.direcao),
        ('BBAS3', '+2,10%', 2.1, Direcao.alta),
      );
      expect(d.maioresBaixasIbovespa.map((v) => v.direcao), [
        Direcao.queda,
        Direcao.queda,
      ]);
      expect(d.aposFechamento, hasLength(1));
    });

    test('pregão e comparação', () {
      final r = fechamento();
      final petr = ativo(r, 'PETR4');
      expect(petr.pregao!.volume, '45.678.900');
      expect(petr.pregao!.direcao, Direcao.alta);
      expect(
        (petr.pregao!.fechamento, petr.pregao!.minima, petr.pregao!.maxima),
        ('R\$ 39,69', 'R\$ 38,40', 'R\$ 39,90'),
      );
      expect(petr.pregao!.volumeVsMedia, '1,8× a média');
      expect(petr.pregao!.motivo, isNotNull);
      final c = petr.comparacaoManha!;
      expect(c.coerente, Coerencia.sim);
      expect(c.leituraManha, Leitura.positiva);
      expect((c.consensoManha, c.variacaoDia), ('compra', '+3,10%'));
      expect(c.explicacao, isNotNull);
      expect(petr.proximosEventos, [
        '2026-12-02 · 19:00 · Produção de novembro',
      ]);
      expect(ativo(r, 'VALE3').pregao!.volume, '22.100.000');
      expect(ativo(r, 'VALE3').comparacaoManha!.coerente, Coerencia.nao);
      final itub = ativo(r, 'ITUB4').comparacaoManha!;
      expect(itub.coerente, Coerencia.inconclusivo);
      expect(itub.leituraManha, isNull);
      expect(ativo(r, 'WEGE3').comparacaoManha, isNull);
      final mglu = ativo(r, 'MGLU3');
      expect(mglu.pregao!.fechamento, isNull);
      expect(mglu.pregao!.vazio, isFalse);
      expect(mglu.comparacaoManha!.coerente, Coerencia.inconclusivo);
    });

    test('v1 continua', () {
      final r = Relatorio.deJson(fixtureRelatorio());
      expect((r.schemaVersion, r.tipo), (1, TipoRelatorio.abertura));
      expect(r.versaoNova, isFalse);
      expect(r.agenda, isEmpty);
      expect(r.glossario, isEmpty);
      expect(r.destaques, isNull);
      expect(r.painelEspecialistas, isNull);
      expect(r.painelPrevisoes, isNull);
      for (final a in r.ativos) {
        expect(a.pregao, isNull, reason: a.ticker);
        expect(a.comparacaoManha, isNull, reason: a.ticker);
        expect(a.proximosEventos, isEmpty, reason: a.ticker);
        expect(a.especialistas.previsoes, isEmpty, reason: a.ticker);
      }
    });

    test('v1 sem tipo', () {
      final f = fixtureRelatorio()..remove('tipo');
      expect(Relatorio.deJson(f).tipo, TipoRelatorio.abertura);
      expect(
        Relatorio.deJson(f, tipoDoArquivo: TipoRelatorio.fechamento).tipo,
        TipoRelatorio.fechamento,
      );
      // O JSON vale no modelo; a divergência com o nome é tratada na leitura.
      expect(
        Relatorio.deJson(
          fixtureRelatorio(),
          tipoDoArquivo: TipoRelatorio.fechamento,
        ).tipo,
        TipoRelatorio.abertura,
      );
      expect(
        Relatorio.deJson({
          'tipo': 'outro',
        }, tipoDoArquivo: TipoRelatorio.fechamento).tipo,
        TipoRelatorio.fechamento,
      );
    });

    test('schema 4', () {
      final f = fixtureFechamentoV2()
        ..['schemaVersion'] = 4
        ..['novidade'] = <String, Object?>{};
      final r = Relatorio.deJson(f);
      expect(r.versaoNova, isTrue);
      expect(r.destaques!.placarRadar, hasLength(5));
      expect(
        Relatorio.deJson(fixtureFechamentoV2()..['schemaVersion'] = 2)
            .versaoNova,
        isFalse,
      );
      expect(versaoSchemaConhecida, 3);
    });

    test('tipos errados', () {
      final f = fixtureFechamentoV2()
        ..['destaques'] = <Object?>[]
        ..['painelEspecialistas'] = {'compra': 'PETR4'}
        ..['agenda'] = [
          1,
          {'evento': null},
        ]
        ..['glossario'] = [
          {'explicacao': 'sem termo'},
        ];
      final a0 = (f['ativos'] as List).first as Map;
      a0['pregao'] = 'x';
      a0['comparacaoManha'] = 5;
      (a0['especialistas'] as Map)['previsoes'] = <String, Object?>{};
      final r = Relatorio.deJson(f);
      expect(r.destaques, isNull);
      expect(r.ativos.first.pregao, isNull);
      expect(r.ativos.first.comparacaoManha, isNull);
      expect(r.ativos.first.especialistas.previsoes, isEmpty);
      expect(r.painelEspecialistas!.compra, isEmpty);
      expect(r.painelEspecialistas!.vazio, isTrue);
      expect(r.agenda, isEmpty);
      expect(r.glossario, isEmpty);
      expect(r.ativos, hasLength(5));
    });

    test('tipos errados dentro dos blocos novos', () {
      final r = Relatorio.deJson({
        'destaques': {
          'placarRadar': [
            {'ticker': 'X', 'variacao': 'n/d'},
            {'variacao': '+1%'},
            'lixo',
          ],
          'maioresAltasIbovespa': 'x',
          'aposFechamento': [1, 'ok'],
        },
        'ativos': [
          {
            'ticker': 'A',
            'especialistas': {
              'placarPrevisoes': {'subida': 1.5, 'queda': 0, 'estavel': 0},
              'mudancasRecentes': 'y',
              'previsoes': [
                3,
                {'tipo': 'xyz', 'direcao': 'lado', 'niveis': 'R\$ 10'},
              ],
              'alvoMin': '—',
            },
            'pregao': <String, Object?>{},
            'comparacaoManha': {'leituraManha': 'otima'},
            'proximosEventos': [
              7,
              {'evento': 'Só o evento'},
              <String, Object?>{},
              'Texto',
            ],
          },
        ],
      });
      final v = r.destaques!.placarRadar.single;
      expect(
        (v.ticker, v.variacao, v.percentual, v.direcao),
        ('X', 'n/d', null, Direcao.neutra),
      );
      expect(r.destaques!.maioresAltasIbovespa, isEmpty);
      expect(r.destaques!.aposFechamento, ['ok']);
      final a = r.ativos.single;
      final e = a.especialistas;
      expect(e.placarPrevisoes, isNull);
      expect(e.mudancasRecentes, isEmpty);
      final p = e.previsoes.single;
      expect(
        (p.tipo, p.direcao, p.niveis),
        (TipoPrevisao.comentario, null, 'R\$ 10'),
      );
      expect((e.alvoMin, e.alvoMinValor), ('—', null));
      expect(a.pregao!.vazio, isTrue);
      expect(a.comparacaoManha!.leituraManha, isNull);
      expect(a.comparacaoManha!.coerente, Coerencia.inconclusivo);
      expect(a.proximosEventos, ['Só o evento', 'Texto']);
    });

    test('variação por número e pelo sinal', () {
      VariacaoTicker? v(Map<String, Object?> m) => VariacaoTicker.deJson(m);
      expect(v({'ticker': 'A', 'variacao': -1.5})!.direcao, Direcao.queda);
      expect(v({'ticker': 'A', 'variacao': -1.5})!.variacao, '-1,50%');
      expect(v({'ticker': 'A', 'variacao': '0,00%'})!.direcao, Direcao.neutra);
      expect(
        v({'ticker': 'A', 'variacao': '+1%', 'direcao': 'queda'})!.direcao,
        Direcao.queda,
      );
      expect(
        v({'ticker': 'A', 'variacao': '+1%', 'direcao': 'subindo'})!.direcao,
        Direcao.alta,
      );
      expect(v({'variacao': '+1%'}), isNull);
    });

    test('indicador e preço com variação numérica', () {
      final r = Relatorio.deJson({
        'indicadores': [
          {'nome': 'X', 'valor': '1', 'variacao': 0.5},
        ],
        'ativos': [
          {
            'ticker': 'A',
            'preco': {'variacao': -2, 'variacaoSemana': 1.25},
          },
        ],
      });
      expect(r.indicadores.single.variacao, '+0,50%');
      expect(r.ativos.single.preco!.variacao, '-2,00%');
      expect(r.ativos.single.preco!.variacaoSemana, '+1,25%');
    });

    test('número nos campos de variação vira percentual com sinal', () {
      final r = Relatorio.deJson({
        'indicadores': [
          {'nome': 'X', 'valor': 128450.5, 'variacao': 0},
          {'nome': 'Y', 'valor': 3, 'variacao': -0.001},
        ],
        'ativos': [
          {
            'ticker': 'A',
            'preco': {'variacaoMes': -3.4},
            'precoExterior': {'variacao': 1.1},
            'pregao': {
              'fechamento': 39.69,
              'minima': 38.4,
              'maxima': 39.9,
              'variacao': 3.1,
              'volumeVsMedia': 80,
            },
            'comparacaoManha': {'variacaoDia': -2.4},
            'especialistas': {
              'precoReferencia': 38.5,
              'alvoMedio': 45,
              'potencialMedio': 16.9,
              'itens': [
                {'potencial': 24.7},
              ],
            },
          },
        ],
      });
      expect(r.indicadores[0].valor, '128450,50');
      expect(r.indicadores[0].variacao, '0,00%');
      expect(r.indicadores[1].valor, '3,00');
      expect(r.indicadores[1].variacao, '0,00%');
      final a = r.ativos.single;
      expect(a.preco!.variacaoMes, '-3,40%');
      expect(a.precoExterior!.variacao, '+1,10%');
      expect(
        (a.pregao!.fechamento, a.pregao!.minima, a.pregao!.maxima),
        ('39,69', '38,40', '39,90'),
      );
      expect(a.pregao!.variacao, '+3,10%');
      expect(a.pregao!.volumeVsMedia, '+80,00%');
      String? vm(Object? v) =>
          Pregao.deJson({'volumeVsMedia': v})!.volumeVsMedia;
      expect(vm(1.8), '1,8× a média');
      expect(vm(2), '2× a média');
      expect(vm(0.5), '0,5× a média');
      expect(vm(19.9), '19,9× a média');
      expect(vm(20), '+20,00%');
      expect(vm(-15), '-15,00%');
      expect(vm(0), '0,00%');
      expect(vm('1,8× a média'), '1,8× a média');
      expect(a.comparacaoManha!.variacaoDia, '-2,40%');
      final e = a.especialistas;
      expect((e.precoReferencia, e.alvoMedio), ('38,50', '45,00'));
      expect(e.potencialMedio, '+16,90%');
      expect(e.itens.single.potencial, '+24,70%');
      // Texto continua como veio.
      expect(
        Relatorio.deJson({
          'ativos': [
            {
              'ticker': 'B',
              'precoExterior': {'variacao': '-1,10%'},
            },
          ],
        }).ativos.single.precoExterior!.variacao,
        '-1,10%',
      );
    });

    test('enums novos', () {
      expect(tipoRelatorioDe(' Fechamento '), TipoRelatorio.fechamento);
      expect(tipoRelatorioDe('abertura'), TipoRelatorio.abertura);
      expect(tipoRelatorioDe('outro'), isNull);
      expect(tipoRelatorioDe(null), isNull);
      expect(previsaoConsensoDe('sem_dados'), PrevisaoConsenso.semDados);
      expect(previsaoConsensoDe('Estavel'), PrevisaoConsenso.estavel);
      expect(previsaoConsensoDe('talvez'), isNull);
      expect(direcaoPrevistaDe('queda'), DirecaoPrevista.queda);
      expect(direcaoPrevistaDe(null), isNull);
      expect(coerenciaDe('sim'), Coerencia.sim);
      expect(coerenciaDe('nao'), Coerencia.nao);
      expect(coerenciaDe('Não'), Coerencia.nao);
      expect(coerenciaDe('talvez'), Coerencia.inconclusivo);
      expect(coerenciaDe(null), Coerencia.inconclusivo);
      expect(tipoPrevisaoDe('preco_alvo'), TipoPrevisao.precoAlvo);
      expect(tipoPrevisaoDe('analise_tecnica'), TipoPrevisao.analiseTecnica);
      expect(
        tipoPrevisaoDe('projecao_resultado'),
        TipoPrevisao.projecaoResultado,
      );
      expect(tipoPrevisaoDe('comentario'), TipoPrevisao.comentario);
      expect(tipoPrevisaoDe('outro'), TipoPrevisao.comentario);
    });

    test('valorDe', () {
      expect(valorDe('R\$ 1.234,56'), 1234.56);
      expect(valorDe('+18,9%'), 18.9);
      expect(valorDe('−2,3%'), -2.3);
      expect(valorDe(7), 7.0);
      expect(valorDe(7), isA<double>());
      expect(valorDe('—'), isNull);
      expect(valorDe(double.nan), isNull);
      expect(valorDe(double.infinity), isNull);
      expect(valorDe(null), isNull);
      expect(valorDe('45.678.900'), 45678900);
      // Só o primeiro número do texto: a data do fim não entra no valor.
      expect(valorDe('R\$ 56,90 em 26/11'), 56.9);
      expect(valorDe('56,90 em 26/11'), 56.9);
    });

    test('valorDe: ponto decimal e milhar', () {
      expect(valorDe('0.5'), 0.5);
      expect(valorDe('-3.2%'), -3.2);
      expect(valorDe('R\$ 56.90'), 56.9);
      expect(valorDe('1.5%'), 1.5);
      expect(valorDe('1.234'), 1234);
      expect(valorDe('1.234.567,8'), 1234567.8);
      expect(valorDe('Subiu 3.'), 3);
    });

    test('valorDe: sinal antes do símbolo', () {
      expect(valorDe('-R\$ 10'), -10);
      expect(valorDe('−R\$ 1.234,56'), -1234.56);
      expect(valorDe('+R\$ 10'), 10);
      expect(valorDe('- R\$ 2,5'), -2.5);
    });
  });

  group('schema 3', () {
    AtivoRelatorio ativo(Relatorio r, String ticker) =>
        r.ativos.firstWhere((a) => a.ticker == ticker);

    Relatorio comAtivo(String ticker, void Function(Map<String, Object?>) f) {
      final j = fixtureAberturaV3();
      // Os alertas do Radar entram no trading do ativo; aqui isolam-se.
      (j['radarTrading'] as Map)['alertas'] = <Object?>[];
      final m = (j['ativos'] as List)
          .cast<Map<String, Object?>>()
          .firstWhere((a) => a['ticker'] == ticker);
      f(m);
      return Relatorio.deJson(j);
    }

    test('Medida', () {
      expect(Medida.preco(38.5)!.texto, '38,50');
      expect(Medida.preco('R\$ 38,50')!.valor, 38.5);
      expect(Medida.percentual(2.4)!.texto, '+2,40%');
      expect(Medida.percentual('−2,40%')!.valor, -2.4);
      expect(Medida.amplitude(4.2)!.texto, '4,20%');
      expect(Medida.volume(12345678)!.texto, '12.345.678');
      expect(Medida.razao(2.1)!.texto, '2,1× a média');
      expect(Medida.razao(2.1)!.valor, 2.1);
      expect(Medida.razao('0,8× a média')!.valor, 0.8);
      expect(Medida.razao('+80%')!.valor, isNull);
      expect(Medida.preco(null), isNull);
      expect(Medida.preco(<String, Object?>{}), isNull);
      expect(Medida.preco(double.nan), isNull);
    });

    test('abertura v3', () {
      final r = Relatorio.deJson(fixtureAberturaV3());
      expect(
        (r.schemaVersion, r.tipo, r.data, r.foco, r.versaoNova, r.temTrading),
        (
          3,
          TipoRelatorio.abertura,
          '2026-12-03',
          'day_trade_swing_trade',
          false,
          true,
        ),
      );
      final radar = r.radarTrading!;
      expect(radar.maioresAltas.map((p) => p.ticker), [
        'T1TW34',
        'PETR4',
        'ITUB4',
      ]);
      expect(radar.ifrSobrecomprados.single.numero, 74.1);
      expect(radar.pertoMinima52s, isEmpty);
      expect(radar.alertas, hasLength(6));
      expect(radar.alertas.map((a) => a.codigo), [1, 2, 1, 3, 3, 1]);
      expect(radar.observacao, 'Rankings calculados sobre os 7 ativos do Radar.');
    });

    test('PETR4', () {
      final t = ativo(Relatorio.deJson(fixtureAberturaV3()), 'PETR4').trading!;
      final up = t.ultimoPregao!;
      expect(up.fechamento!.texto, '38,50');
      expect(up.fechamento!.valor, 38.5);
      expect(up.variacao!.texto, '+1,20%');
      expect(up.amplitude!.texto, '2,60%');
      expect(up.gapAbertura!.texto, '+0,30%');
      expect(t.volume!.dia!.texto, '45.678.900');
      expect(t.volume!.relacao!.valor, 2.1);
      final i = t.indicadores!;
      expect(i.ifr14, 27.8);
      expect(i.tendenciaMedias, TendenciaMedias.alta);
      expect(i.mm21!.valor, 38.9);
      expect(i.distanciaMax52s!.texto, '−8,3%');
      expect(i.distanciaMin52s!.texto, '+37,50%');
      expect(t.pivos!.s2!.valor, 36.0);
      expect(t.pivos!.r2!.valor, 40.0);
      expect(t.niveisAnalistas, hasLength(3));
      expect(t.niveisAnalistas[0].tipo, TipoNivel.suporte);
      expect(t.niveisAnalistas[1].valor!.valor, 41.0);
      expect(t.niveisAnalistas[2].valor, isNull);
      expect(t.niveisAnalistas[2].tipo, TipoNivel.alvoTecnico);
      expect(t.niveisAnalistas[2].url, 'javascript:alert(1)');
      expect(t.alertas.map((a) => a.codigo), [1, 2]);
      expect(t.catalisadoresCurtoPrazo, hasLength(2));
      expect(t.resumoTecnicoTerceiros, hasLength(2));
      expect(t.liquidez, isNotNull);
      expect(t.resumoTrader, isNotNull);
    });

    test('VALE3, ITUB4, WEGE3, RURA11, T1TW34 e MGLU3', () {
      final r = Relatorio.deJson(fixtureAberturaV3());
      final vale = ativo(r, 'VALE3').trading!;
      expect(vale.pivos, isNull);
      expect(vale.niveisAnalistas, hasLength(2));
      expect(vale.indicadores!.tendenciaMedias, TendenciaMedias.baixa);
      expect(vale.indicadores!.ifr14, 74.1);
      expect(vale.variacoes!.dia!.valor, -2.4);

      final itub = ativo(r, 'ITUB4').trading!;
      expect(itub.indicadores!.ifr14, 55.2);
      expect(itub.indicadores!.mm9, isNull);
      expect(itub.indicadores!.mm200, isNull);
      expect(itub.indicadores!.tendenciaMedias, TendenciaMedias.lateral);
      expect(itub.pivos!.pivo!.valor, 32.0);
      expect(itub.pivos!.s1, isNull);
      expect(itub.alertas, isEmpty);
      expect(itub.vazio, isFalse);

      expect(ativo(r, 'WEGE3').trading!.alertas, isEmpty);
      final rura = ativo(r, 'RURA11');
      expect(rura.tipoAtivo, 'fundo');
      expect(rura.trading!.liquidez!.startsWith('Baixa'), isTrue);
      expect(
        ativo(r, 'T1TW34').precoExterior!.preMercado,
        'US\$ 221,40 (+2,1%) no pré-mercado',
      );
      expect(ativo(r, 'MGLU3').trading, isNull);
    });

    test('fechamento v3', () {
      final r = Relatorio.deJson(fixtureFechamentoV3());
      expect(r.tipo, TipoRelatorio.fechamento);
      expect(
        ativo(r, 'PETR4').comparacaoManha!.pivosManha!.startsWith(
          'Pivô da manhã',
        ),
        isTrue,
      );
      final vale = ativo(r, 'VALE3').comparacaoManha!;
      expect(vale.pivosManha, isNull);
      expect(vale.coerente, Coerencia.nao);
      expect(
        ativo(r, 'T1TW34').precoExterior!.preMercado!.contains('after-hours'),
        isTrue,
      );
      expect(r.destaques!.placarRadar, hasLength(7));
    });

    test('tipos trocados', () {
      expect(
        comAtivo('PETR4', (a) => a['trading'] = 'x').ativos.first.trading,
        isNull,
      );
      expect(
        comAtivo(
          'PETR4',
          (a) => a['trading'] = <String, Object?>{},
        ).ativos.first.trading,
        isNull,
      );
      final j = fixtureAberturaV3()..['radarTrading'] = <Object?>[];
      expect(Relatorio.deJson(j).radarTrading, isNull);
      final k = fixtureAberturaV3();
      (k['radarTrading'] as Map)['alertas'] = [
        {'ticker': 'A', 'codigo': '3', 'texto': 't'},
        {'ticker': null},
        5,
      ];
      final al = Relatorio.deJson(k).radarTrading!.alertas;
      expect((al.length, al.single.codigo), (1, 3));
      Trading petr(void Function(Map<String, Object?>) f) => comAtivo(
        'PETR4',
        (a) => f(a['trading'] as Map<String, Object?>),
      ).ativos.first.trading!;
      expect(petr((t) => t['niveisAnalistas'] = <String, Object?>{})
          .niveisAnalistas, isEmpty);
      expect(
        petr(
          (t) => (t['indicadores'] as Map)['tendenciaMedias'] = 'sideways',
        ).indicadores!.tendenciaMedias,
        isNull,
      );
      expect(
        petr(
          (t) => ((t['niveisAnalistas'] as List)[0] as Map)['tipo'] = 'banana',
        ).niveisAnalistas[0].tipo,
        TipoNivel.outro,
      );
      expect(petr((t) => t['pivos'] = <Object?>[]).pivos, isNull);
      expect(petr((t) => t['pivos'] = {'base': 'x'}).pivos, isNull);
      expect(petr((t) => t['ultimoPregao'] = 5).ultimoPregao, isNull);
      expect(
        petr((t) => (t['indicadores'] as Map)['ifr14'] = 'abc')
            .indicadores!
            .ifr14,
        isNull,
      );
      expect(
        petr((t) => t['alertas'] = [
          {'codigo': 'x', 'texto': 'sem código'},
          {'codigo': 3.0},
          {'codigo': 5},
        ]).alertas.map((a) => (a.codigo, a.texto)),
        [(0, 'sem código'), (3, ''), (5, '')],
      );
    });

    test('schemaVersion 4 avisa e 3 não', () {
      final quatro = Relatorio.deJson(fixtureAberturaV3()..['schemaVersion'] = 4);
      expect(quatro.versaoNova, isTrue);
      expect(quatro.radarTrading, isNotNull);
      expect(Relatorio.deJson(fixtureAberturaV3()).versaoNova, isFalse);
    });

    test('reais v2 abrem no layout v2 (sem trading)', () {
      final a = Relatorio.deJson(fixtureRealAberturaV2());
      expect(
        (a.schemaVersion, a.tipo, a.data),
        (2, TipoRelatorio.abertura, '2026-12-02'),
      );
      expect(a.ativos, hasLength(23));
      expect(a.radarTrading, isNull);
      expect(a.temTrading, isFalse);
      expect(a.ativos.every((x) => x.trading == null), isTrue);
      expect(a.foco, isNull);

      final f = Relatorio.deJson(fixtureRealFechamentoV2());
      expect((f.tipo, f.data), (TipoRelatorio.fechamento, '2026-12-01'));
      expect(f.ativos.first.ticker, 'CSNA3');
      expect(f.ativos.first.pregao!.variacao, '-4,99%');
      expect(f.destaques!.maioresAltasIbovespa.first.ticker, 'BBAS3');
      expect(f.temTrading, isFalse);
    });
  });
}
