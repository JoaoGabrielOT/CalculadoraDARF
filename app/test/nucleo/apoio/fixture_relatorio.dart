import 'dart:convert';
import 'dart:io';

import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';

const caminhoFixtureRelatorio =
    '../tests/fixtures/relatorio-abertura-2026-11-26.json';

/// Fixture real, lida e decodificada a cada chamada (cópia nova).
Map<String, Object?> fixtureRelatorio() =>
    (jsonDecode(File(caminhoFixtureRelatorio).readAsStringSync()) as Map)
        .cast<String, Object?>();

/// A fixture com [n] cópias do primeiro ativo (posições `0..n-1`, tickers
/// `ATV0`, `ATV1`…) e o termômetro recontado pelas cópias.
Map<String, Object?> fixtureComAtivos(int n) {
  final f = fixtureRelatorio();
  final primeiro = (f['ativos'] as List).first as Map;
  f['ativos'] = [
    for (var i = 0; i < n; i++)
      {...primeiro.cast<String, Object?>(), 'posicao': i, 'ticker': 'ATV$i'},
  ];
  final cont = {for (final l in Leitura.values) l.name: 0};
  cont[leituraDe(primeiro['leitura']).name] = n;
  f['termometro'] = cont;
  return f;
}

const caminhoFixtureRelatorio27 =
    '../tests/fixtures/relatorio-abertura-2026-11-27.json';

/// A fixture de 27/11 (com consenso, placar, classificação e potencial).
Map<String, Object?> fixtureRelatorio27() =>
    (jsonDecode(File(caminhoFixtureRelatorio27).readAsStringSync()) as Map)
        .cast<String, Object?>();

const caminhoFixtureRelatorioGuia =
    '../tests/fixtures/relatorio-abertura-2026-11-27-guia.json';

/// A fixture de 27/11 com os campos do guia (preço × alvo, motivo, frase).
Map<String, Object?> fixtureRelatorioGuia() =>
    (jsonDecode(File(caminhoFixtureRelatorioGuia).readAsStringSync()) as Map)
        .cast<String, Object?>();

const caminhoFixtureAberturaV2 =
    '../tests/fixtures/relatorio-abertura-2026-12-01.json';

/// Abertura sintética do schema 2 (01/12), cópia nova a cada chamada.
Map<String, Object?> fixtureAberturaV2() =>
    (jsonDecode(File(caminhoFixtureAberturaV2).readAsStringSync()) as Map)
        .cast<String, Object?>();

const caminhoFixtureFechamentoV2 =
    '../tests/fixtures/relatorio-fechamento-2026-12-01.json';

/// Fechamento sintético do schema 2 (01/12), cópia nova a cada chamada.
Map<String, Object?> fixtureFechamentoV2() =>
    (jsonDecode(File(caminhoFixtureFechamentoV2).readAsStringSync()) as Map)
        .cast<String, Object?>();

Map<String, Object?> _lerFixture(String caminho) =>
    (jsonDecode(File(caminho).readAsStringSync()) as Map)
        .cast<String, Object?>();

const caminhoFixtureRealAberturaV2 =
    '../tests/fixtures/real-v2-abertura-2026-12-02.json';

/// Abertura real do schema 2 (02/12, 23 ativos), cópia nova a cada chamada.
Map<String, Object?> fixtureRealAberturaV2() =>
    _lerFixture(caminhoFixtureRealAberturaV2);

const caminhoFixtureRealFechamentoV2 =
    '../tests/fixtures/real-v2-fechamento-2026-12-01.json';

/// Fechamento real do schema 2 (01/12, 23 ativos), cópia nova a cada chamada.
Map<String, Object?> fixtureRealFechamentoV2() =>
    _lerFixture(caminhoFixtureRealFechamentoV2);

const caminhoFixtureAberturaV3 =
    '../tests/fixtures/relatorio-abertura-2026-12-03.json';

/// Abertura sintética do schema 3 (03/12, 7 ativos com trading), cópia nova.
Map<String, Object?> fixtureAberturaV3() =>
    _lerFixture(caminhoFixtureAberturaV3);

const caminhoFixtureFechamentoV3 =
    '../tests/fixtures/relatorio-fechamento-2026-12-03.json';

/// Fechamento sintético do schema 3 (03/12, 7 ativos com trading), cópia nova.
Map<String, Object?> fixtureFechamentoV3() =>
    _lerFixture(caminhoFixtureFechamentoV3);
