import 'package:calculadoradarf/app/componentes/cartao.dart';
import 'package:calculadoradarf/app/telas/relatorios/secao_recolhivel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apoio/montar_componente.dart';

Widget _secao({
  bool aberta = false,
  String? resumo,
  void Function()? aoConstruir,
  bool embutida = false,
}) => SecaoRecolhivel(
  id: 'x',
  titulo: 'Título',
  resumo: resumo,
  aberta: aberta,
  embutida: embutida,
  construtor: (_) {
    aoConstruir?.call();
    return const Text('conteúdo');
  },
);

final _conteudo = find.byKey(const Key('recolhivel-x-conteudo'));
final _cabecalho = find.byKey(const Key('recolhivel-x-cabecalho'));

bool? _expandida(WidgetTester t) =>
    t.getSemantics(_cabecalho).flagsCollection.isExpanded.toBoolOrNull();

void main() {
  testWidgets('nasce fechada e não constrói o conteúdo', (t) async {
    var construcoes = 0;
    await montarComponente(t, _secao(aoConstruir: () => construcoes++));
    expect(find.byKey(const Key('recolhivel-x')), findsOneWidget);
    expect(_conteudo, findsNothing);
    expect(find.text('conteúdo'), findsNothing);
    expect(construcoes, 0);
    expect(find.text('Título'), findsOneWidget);
  });

  testWidgets('tocar no cabeçalho abre e fecha', (t) async {
    await montarComponente(t, _secao());
    await t.tap(_cabecalho);
    await t.pump();
    expect(_conteudo, findsOneWidget);
    expect(find.text('conteúdo'), findsOneWidget);
    expect(find.byIcon(Icons.expand_less), findsOneWidget);
    await t.tap(_cabecalho);
    await t.pump();
    expect(_conteudo, findsNothing);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
  });

  testWidgets('aberta: true nasce aberta', (t) async {
    await montarComponente(t, _secao(aberta: true));
    expect(_conteudo, findsOneWidget);
  });

  testWidgets('o resumo aparece fechada e aberta', (t) async {
    await montarComponente(t, _secao(resumo: '2 positivas'));
    expect(find.text('2 positivas'), findsOneWidget);
    await t.tap(_cabecalho);
    await t.pump();
    expect(find.text('2 positivas'), findsOneWidget);
  });

  testWidgets('Semantics.expanded acompanha o estado', (t) async {
    final h = t.ensureSemantics();
    await montarComponente(t, _secao());
    expect(_expandida(t), isFalse);
    expect(t.getSemantics(_cabecalho).label, contains('Título'));
    await t.tap(_cabecalho);
    await t.pump();
    expect(_expandida(t), isTrue);
    h.dispose();
  });

  testWidgets('o estado sobrevive à reconstrução do pai', (t) async {
    late StateSetter reconstruir;
    var n = 0;
    await montarComponente(
      t,
      StatefulBuilder(
        builder: (_, set) {
          reconstruir = set;
          return Column(children: [Text('pai $n'), _secao()]);
        },
      ),
    );
    await t.tap(_cabecalho);
    await t.pump();
    reconstruir(() => n++);
    await t.pump();
    expect(find.text('pai 1'), findsOneWidget);
    expect(_conteudo, findsOneWidget);
  });

  testWidgets('embutida não cria Cartao e continua abrindo e fechando', (
    t,
  ) async {
    await montarComponente(t, _secao(embutida: true));
    expect(find.byKey(const Key('recolhivel-x')), findsOneWidget);
    expect(find.byType(Cartao), findsNothing);
    expect(_conteudo, findsNothing);
    await t.tap(_cabecalho);
    await t.pump();
    expect(find.text('conteúdo'), findsOneWidget);
    expect(find.byType(Cartao), findsNothing);
  });

  testWidgets('padrão (não embutida) continua sendo um Cartao', (t) async {
    await montarComponente(t, _secao());
    expect(find.byType(Cartao), findsOneWidget);
  });
}
