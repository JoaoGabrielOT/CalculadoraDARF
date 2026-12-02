import 'package:calculadoradarf/app/telas/relatorios/ordem_ativos.dart';
import 'package:calculadoradarf/nucleo/relatorios/trading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apoio/montar_componente.dart';

Future<List<(OrdemAtivos, bool)>> _montar(
  WidgetTester t, {
  OrdemAtivos ordem = OrdemAtivos.radar,
  bool invertido = false,
  Size tamanho = const Size(800, 600),
}) async {
  final chamadas = <(OrdemAtivos, bool)>[];
  await montarComponente(
    t,
    SeletorOrdemAtivos(
      ordem: ordem,
      invertido: invertido,
      aoMudar: (o, i) => chamadas.add((o, i)),
    ),
    tamanho: tamanho,
  );
  return chamadas;
}

void main() {
  testWidgets('mostra o título e os 4 rótulos exatos', (t) async {
    await _montar(t);
    expect(find.byKey(const Key('ordem-ativos')), findsOneWidget);
    expect(find.text('Ordenar por'), findsOneWidget);
    for (final s in [
      'Posição no Radar',
      'Variação',
      'Volume relativo',
      'IFR',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
  });

  testWidgets('tocar em outro chip chama aoMudar(nova, false)', (t) async {
    final chamadas = await _montar(
      t,
      ordem: OrdemAtivos.variacao,
      invertido: true,
    );
    await t.tap(find.byKey(const Key('ordem-ifr')));
    await t.tap(find.byKey(const Key('ordem-volume')));
    await t.tap(find.byKey(const Key('ordem-radar')));
    expect(chamadas, [
      (OrdemAtivos.ifr, false),
      (OrdemAtivos.volumeRelativo, false),
      (OrdemAtivos.radar, false),
    ]);
  });

  testWidgets('inverter chama aoMudar(atual, !invertido)', (t) async {
    final chamadas = await _montar(t, ordem: OrdemAtivos.ifr);
    await t.tap(find.byKey(const Key('ordem-inverter')));
    expect(chamadas, [(OrdemAtivos.ifr, true)]);

    final c2 = await _montar(t, ordem: OrdemAtivos.ifr, invertido: true);
    await t.tap(find.byKey(const Key('ordem-inverter')));
    expect(c2, [(OrdemAtivos.ifr, false)]);
  });

  testWidgets('o chip selecionado muda de estado e a dica do inverter existe', (
    t,
  ) async {
    final h = t.ensureSemantics();
    await _montar(t, ordem: OrdemAtivos.volumeRelativo);
    expect(
      t.getSemantics(find.byKey(const Key('ordem-volume'))),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      t.getSemantics(find.byKey(const Key('ordem-ifr'))),
      isSemantics(isSelected: false, isButton: true),
    );
    expect(find.byTooltip('Inverter a ordem'), findsOneWidget);
    h.dispose();
  });

  testWidgets('360 px: sem overflow', (t) async {
    await _montar(t, tamanho: const Size(360, 800));
    expect(t.takeException(), isNull);
  });
}
