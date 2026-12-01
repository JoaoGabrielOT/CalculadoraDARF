// ControleRelatorios com um relatório pedido pela notificação de push.

import 'dart:async';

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

  test('abrir a abertura da notificação deixa a faixa do fechamento', () async {
    const abertura = ResumoRelatorio(
      nome: 'relatorio-abertura-2026-11-27.json',
      data: '2026-11-27',
    );
    const fechamento = ResumoRelatorio(
      nome: 'relatorio-fechamento-2026-11-27.json',
      data: '2026-11-27',
    );
    final s = _servicos()
      ..relatoriosAbertos = {
        abertura.nome: _rel('2026-11-27'),
        fechamento.nome: _rel('2026-11-27'),
      };
    s.atualizarRelatoriosFn = () async => VisaoRelatorios(
      itens: const [_hoje, fechamento, abertura],
      hoje: '2026-11-28',
      atual: _rel('2026-11-28'),
      nomeAtual: _hoje.nome,
      ehHoje: true,
      novos: const [fechamento, abertura],
    );
    final (e, p) = await _estado(s);
    p.tocarRelatorio(abertura.nome);
    final c = ControleRelatorios(s, e);
    addTearDown(c.dispose);
    await _soltar();
    expect(c.nomeAberto, abertura.nome);
    expect(s.chamadas, isNot(contains('marcarRelatoriosAvisados()')));
    expect(e.relatoriosNovos.map((r) => r.nome), contains(fechamento.nome));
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

  group('abertura e fechamento do dia', () {
    const a01 = ResumoRelatorio(
      nome: 'relatorio-abertura-2026-12-01.json',
      data: '2026-12-01',
    );
    const f01 = ResumoRelatorio(
      nome: 'relatorio-fechamento-2026-12-01.json',
      data: '2026-12-01',
    );
    const f30 = ResumoRelatorio(
      nome: 'relatorio-fechamento-2026-11-30.json',
      data: '2026-11-30',
    );

    /// Hoje 01/12 com [itens]; o aberto é A01.
    Future<ControleRelatorios> controle(
      ServicosFalsos s,
      List<ResumoRelatorio> itens,
    ) async {
      s
        ..estadoConta = const EstadoConta(email: 'a@b.com')
        ..visaoRelatorios = VisaoRelatorios(
          itens: itens,
          hoje: '2026-12-01',
          atual: Relatorio.deJson(fixtureAberturaV2()),
          nomeAtual: a01.nome,
          ehHoje: true,
        )
        ..relatoriosAbertos = {
          a01.nome: Relatorio.deJson(fixtureAberturaV2()),
          f01.nome: Relatorio.deJson(fixtureFechamentoV2()),
        };
      final (e, _) = await _estado(s);
      final c = ControleRelatorios(s, e);
      addTearDown(c.dispose);
      await _soltar();
      return c;
    }

    test('diaAberto traz os dois tipos do dia do aberto', () async {
      final c = await controle(ServicosFalsos(), const [f01, a01, f30]);
      expect(c.nomeAberto, a01.nome);
      expect(c.diaAberto?.data, '2026-12-01');
      expect(c.diaAberto?.abertura?.nome, a01.nome);
      expect(c.diaAberto?.fechamento?.nome, f01.nome);
    });

    test('abrirTipo(fechamento) abre o fechamento do mesmo dia', () async {
      final c = await controle(ServicosFalsos(), const [f01, a01, f30]);
      await c.abrirTipo(TipoRelatorio.fechamento);
      expect(c.nomeAberto, f01.nome);
      expect(c.aberto?.tipo, TipoRelatorio.fechamento);
    });

    test('abrirTipo de ida e volta com o download pendente vence o último',
        () async {
      final s = ServicosFalsos();
      final c = await controle(s, const [f01, a01, f30]);
      final pendentes = <String, Completer<Relatorio>>{};
      s.abrirRelatorioFn = (nome) =>
          (pendentes[nome] = Completer<Relatorio>()).future;
      final ida = c.abrirTipo(TipoRelatorio.fechamento);
      await _soltar();
      final volta = c.abrirTipo(TipoRelatorio.abertura);
      await _soltar();
      expect(pendentes.keys, containsAll([f01.nome, a01.nome]));
      pendentes[a01.nome]!.complete(Relatorio.deJson(fixtureAberturaV2()));
      pendentes[f01.nome]!.complete(Relatorio.deJson(fixtureFechamentoV2()));
      await Future.wait([ida, volta]);
      expect(c.nomeAberto, a01.nome);
    });

    test('definirTipoLista notifica só quando muda', () async {
      final c = await controle(ServicosFalsos(), const [f01, a01, f30]);
      var avisos = 0;
      c.addListener(() => avisos++);
      expect(c.tipoLista, isNull);
      c.definirTipoLista(TipoRelatorio.abertura);
      expect(c.tipoLista, TipoRelatorio.abertura);
      expect(avisos, 1);
      c.definirTipoLista(TipoRelatorio.abertura);
      expect(avisos, 1);
      c.definirTipoLista(null);
      expect(c.tipoLista, isNull);
      expect(avisos, 2);
    });

    test('abrirTipo de um tipo ausente no dia não faz nada', () async {
      final s = ServicosFalsos();
      final c = await controle(s, const [a01, f30]);
      final antes = s.chamadas.where((x) => x.startsWith('abrirRelatorio'));
      final n = antes.length;
      await c.abrirTipo(TipoRelatorio.fechamento);
      expect(c.nomeAberto, a01.nome);
      expect(antes.length, n);
    });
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
