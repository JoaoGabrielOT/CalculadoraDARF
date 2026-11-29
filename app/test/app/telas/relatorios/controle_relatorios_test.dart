// ControleRelatorios com um relatório pedido pela notificação de push.

import 'package:calculadoradarf/app/estado/estado_app.dart';
import 'package:calculadoradarf/app/servicos/api.dart';
import 'package:calculadoradarf/app/servicos/eventos.dart';
import 'package:calculadoradarf/app/telas/relatorios/controle_relatorios.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../nucleo/apoio/fixture_relatorio.dart';
import '../../apoio/plataforma_falsa.dart';
import '../../apoio/servicos_falsos.dart';

Future<void> _soltar() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

String _nome(String data) => 'relatorio-abertura-$data.json';

Relatorio _rel(String data) {
  final j = fixtureRelatorio();
  j['data'] = data;
  return Relatorio.deJson(j);
}

const _hoje = ResumoRelatorio(
  nome: 'relatorio-abertura-2026-11-28.json',
  data: '2026-11-28',
);
const _ontem = ResumoRelatorio(
  nome: 'relatorio-abertura-2026-11-27.json',
  data: '2026-11-27',
);

/// O cache ainda não conhece o de ontem; a pasta o traz (e, se [novo], como
/// relatório novo).
ServicosFalsos _servicos({bool novo = false}) {
  final s = ServicosFalsos()
    ..estadoConta = const EstadoConta(email: 'a@b.com')
    ..visaoRelatorios = VisaoRelatorios(
      itens: const [_hoje],
      hoje: '2026-11-28',
      atual: _rel('2026-11-28'),
      nomeAtual: _hoje.nome,
      ehHoje: true,
    )
    ..relatoriosAbertos = {_nome('2026-11-27'): _rel('2026-11-27')};
  s.atualizarRelatoriosFn = () async => VisaoRelatorios(
    itens: const [_hoje, _ontem],
    hoje: '2026-11-28',
    atual: _rel('2026-11-28'),
    nomeAtual: _hoje.nome,
    ehHoje: true,
    novos: novo ? const [_ontem] : const [],
  );
  return s;
}

Future<(EstadoApp, PlataformaFalsa)> _estado(ServicosFalsos s) async {
  final p = PlataformaFalsa(windows: false);
  final e = EstadoApp(s, p, conferirRelatoriosAoIniciar: false);
  addTearDown(e.dispose);
  await e.iniciar();
  return (e, p);
}

void main() {
  test('com relatório pedido, abre aquele depois da listagem', () async {
    final s = _servicos();
    final (e, p) = await _estado(s);
    p.tocarRelatorio(_ontem.nome);
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.nomeAberto, _ontem.nome);
    expect(c.aberto?.data, '2026-11-27');
    expect(e.relatorioPedido, isNull);
    expect(s.chamadas, isNot(contains('marcarRelatoriosAvisados()')));
  });

  test('o pedido que estava na faixa dispensa o aviso', () async {
    final s = _servicos(novo: true);
    final (e, p) = await _estado(s);
    p.tocarRelatorio(_ontem.nome);
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.nomeAberto, _ontem.nome);
    expect(s.chamadas, contains('marcarRelatoriosAvisados()'));
    expect(e.relatoriosNovos, isEmpty);
  });

  test('pedido com a aba já aberta também abre o relatório', () async {
    final s = _servicos();
    final (e, p) = await _estado(s);
    e.irPara(Aba.relatorios);
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.nomeAberto, _hoje.nome);
    p.tocarRelatorio(_ontem.nome);
    await _soltar();
    expect(c.nomeAberto, _ontem.nome);
    expect(e.relatorioPedido, isNull);
  });

  test('fora da aba o pedido fica para quando ela abrir', () async {
    final s = _servicos();
    final (e, _) = await _estado(s);
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.nomeAberto, _hoje.nome);
    e.abrirRelatorioDaNotificacao(_ontem.nome);
    await _soltar();
    expect(e.aba, Aba.relatorios);
    expect(c.nomeAberto, _ontem.nome);
  });

  test('partida a frio pelo toque antes da sessão abre o pedido depois', () async {
    final s = _servicos()
      ..estadoConta = const EstadoConta(temToken: true)
      ..relatoriosAbertos = {};
    // antes do e-mail a pasta não lista e o cache não tem o de ontem
    s.atualizarRelatoriosFn = () async => VisaoRelatorios(
      itens: const [_hoje],
      hoje: '2026-11-28',
      atual: _rel('2026-11-28'),
      nomeAtual: _hoje.nome,
      ehHoje: true,
      situacao: SituacaoRelatorios.semConexao,
    );
    final p = PlataformaFalsa(windows: false)..relatorioPartida = _ontem.nome;
    final e = EstadoApp(s, p, conferirRelatoriosAoIniciar: false);
    addTearDown(e.dispose);
    await e.iniciar();
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.erro, isNull);
    expect(e.relatorioPedido, _ontem.nome);
    // outras notificações do estado não listam a pasta de novo
    final listagens = s.chamadas.where((c) => c == 'atualizarRelatorios()');
    final antes = listagens.length;
    e.avisar('x', 'y');
    await _soltar();
    expect(listagens.length, antes);
    // o e-mail chega e a pasta já lista o de ontem
    s
      ..relatoriosAbertos = {_nome('2026-11-27'): _rel('2026-11-27')}
      ..atualizarRelatoriosFn = () async => VisaoRelatorios(
        itens: const [_hoje, _ontem],
        hoje: '2026-11-28',
        atual: _rel('2026-11-28'),
        nomeAtual: _hoje.nome,
        ehHoje: true,
      );
    s.eventosFalsos.add(const EventoConta(EstadoConta(email: 'a@b.com')));
    await _soltar();
    expect(c.nomeAberto, _ontem.nome);
    expect(c.erro, isNull);
    expect(e.relatorioPedido, isNull);
  });

  test('pedido que não está na pasta fica no padrão, sem erro', () async {
    final s = _servicos();
    final (e, p) = await _estado(s);
    p.tocarRelatorio(_nome('2026-11-20'));
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.nomeAberto, _hoje.nome);
    expect(c.erro, isNull);
    expect(e.relatorioPedido, isNull);
  });

  test('só a listagem da pasta decide a inscrição no push, não o cache', () async {
    final s = _servicos();
    final (e, p) = await _estado(s);
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(p.inscricoes, isEmpty);
    e.irPara(Aba.relatorios);
    await _soltar();
    expect(p.inscricoes, [true]);
  });
}
