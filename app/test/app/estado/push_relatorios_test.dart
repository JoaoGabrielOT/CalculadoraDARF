// Push dos relatórios no EstadoApp: inscrição no tópico conforme a listagem
// da pasta, push com o app aberto e toque na notificação.

import 'dart:async';

import 'package:calculadoradarf/app/estado/estado_app.dart';
import 'package:calculadoradarf/app/servicos/api.dart';
import 'package:calculadoradarf/app/servicos/eventos.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio/plataforma_falsa.dart';
import '../apoio/servicos_falsos.dart';

Future<void> _soltar() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const _nome = 'relatorio-abertura-2026-11-28.json';
const _item = ResumoRelatorio(nome: _nome, data: '2026-11-28');

VisaoRelatorios _visao({
  List<ResumoRelatorio> itens = const [_item],
  SituacaoRelatorios situacao = SituacaoRelatorios.ok,
}) => VisaoRelatorios(itens: itens, hoje: '2026-11-28', situacao: situacao);

/// Android com "Notificar notícias" desligado: o único pedido de permissão
/// possível é o do push.
Future<(EstadoApp, ServicosFalsos, PlataformaFalsa)> _criar({
  VisaoRelatorios? visao,
  PlataformaFalsa? plataforma,
  String? email = 'a@b.com',
  bool temToken = false,
}) async {
  final s = ServicosFalsos()
    ..estadoConta = EstadoConta(email: email, temToken: temToken)
    ..visaoRelatorios = visao ?? _visao()
    ..estadoInicial = const EstadoInicial(
      mesInicial: '2026-11',
      mesesComDados: ['2026-11'],
      preferencias: Preferencias(notificarNoticias: false),
    );
  final p = plataforma ?? PlataformaFalsa(windows: false);
  final e = EstadoApp(s, p);
  addTearDown(e.dispose);
  await e.iniciar();
  await _soltar();
  return (e, s, p);
}

void main() {
  group('inscrição no tópico', () {
    test('ok com itens inscreve uma vez e pede a permissão', () async {
      final (e, _, p) = await _criar();
      expect(p.inscricoes, [true]);
      expect(p.pedidosPermissao, 1);
      // outra listagem com o mesmo resultado não chama o canal de novo
      e.aplicarVisaoRelatorios(_visao());
      await _soltar();
      expect(p.inscricoes, [true]);
      expect(p.pedidosPermissao, 1);
    });

    test('ok vazio sai do tópico', () async {
      final (_, _, p) = await _criar(visao: _visao(itens: const []));
      expect(p.inscricoes, [false]);
      expect(p.pedidosPermissao, 0);
    });

    for (final situacao in [
      SituacaoRelatorios.semConta,
      SituacaoRelatorios.novoLogin,
    ]) {
      test('${situacao.name} sai do tópico', () async {
        final (_, _, p) = await _criar(visao: _visao(situacao: situacao));
        expect(p.inscricoes, [false]);
      });
    }

    test('semConexao não muda nada', () async {
      final (e, _, p) = await _criar(
        visao: _visao(situacao: SituacaoRelatorios.semConexao),
      );
      expect(p.inscricoes, isEmpty);
      e.aplicarVisaoRelatorios(_visao());
      await _soltar();
      e.aplicarVisaoRelatorios(
        _visao(situacao: SituacaoRelatorios.semConexao),
      );
      await _soltar();
      expect(p.inscricoes, [true]);
    });

    test('inscrever de novo na sessão não pede a permissão outra vez', () async {
      final (e, _, p) = await _criar();
      e.aplicarVisaoRelatorios(_visao(itens: const []));
      await _soltar();
      e.aplicarVisaoRelatorios(_visao());
      await _soltar();
      expect(p.inscricoes, [true, false, true]);
      expect(p.pedidosPermissao, 1);
    });

    test('troca de e-mail sai do tópico antes da nova listagem', () async {
      final (_, s, p) = await _criar();
      s.eventosFalsos.add(
        const EventoConta(EstadoConta(email: 'outra@gmail.com')),
      );
      await _soltar();
      expect(p.inscricoes, [true, false, true]);
    });

    test('o e-mail que chega na partida não sai do tópico', () async {
      // a sessão guarda o e-mail só em memória: na partida há token sem e-mail
      final (_, s, p) = await _criar(email: null, temToken: true);
      s.eventosFalsos.add(const EventoConta(EstadoConta(email: 'a@b.com')));
      await _soltar();
      expect(p.inscricoes, [true]);
    });

    test('sair da conta sai do tópico', () async {
      final (_, s, p) = await _criar();
      // sem conta, a listagem que a troca de e-mail dispara dá semConta
      s.visaoRelatorios = _visao(situacao: SituacaoRelatorios.semConta);
      s.eventosFalsos.add(const EventoConta(EstadoConta()));
      await _soltar();
      expect(p.inscricoes, [true, false]);
    });

    test('erro do canal não vira aviso e a próxima listagem tenta de novo', () async {
      final p = PlataformaFalsa(windows: false)..falhaPush = Exception('fcm');
      final (e, _, _) = await _criar(plataforma: p);
      expect(p.inscricoes, [true]);
      expect(e.avisos, isEmpty);
      p.falhaPush = null;
      e.aplicarVisaoRelatorios(_visao());
      await _soltar();
      expect(p.inscricoes, [true, true]);
      expect(e.avisos, isEmpty);
    });

    test('no Windows não pede a permissão', () async {
      final (_, _, p) = await _criar(plataforma: PlataformaFalsa());
      expect(p.pedidosPermissao, 0);
    });

    test('pedido do push com o da partida em curso: um só, sem aviso', () async {
      final porta = Completer<void>();
      final p = PlataformaFalsa(windows: false)
        ..esperaPermissao = (() => porta.future);
      final s = ServicosFalsos()
        ..estadoConta = const EstadoConta(email: 'a@b.com')
        ..visaoRelatorios = _visao()
        ..estadoInicial = const EstadoInicial(
          mesInicial: '2026-11',
          mesesComDados: ['2026-11'],
          preferencias: Preferencias(notificarNoticias: true),
        );
      final e = EstadoApp(s, p, conferirRelatoriosAoIniciar: false);
      addTearDown(e.dispose);
      // a partida pede a permissão e fica no diálogo do sistema
      final iniciando = e.iniciar();
      await _soltar();
      // a listagem da aba Relatórios inscreve no push enquanto isso
      e.aplicarVisaoRelatorios(_visao());
      await _soltar();
      porta.complete();
      await iniciando;
      await _soltar();
      expect(p.pedidosPermissao, 1);
      expect(p.inscricoes, [true]);
      expect(e.avisos, isEmpty);
    });

    test('a visão aplicada também atualiza os novos', () async {
      final (e, _, _) = await _criar(visao: _visao(itens: const []));
      e.aplicarVisaoRelatorios(
        const VisaoRelatorios(
          itens: [_item],
          hoje: '2026-11-28',
          novos: [_item],
        ),
      );
      expect(e.relatoriosNovos.map((r) => r.nome), [_nome]);
    });
  });

  group('push e toque', () {
    test('relatorioNovo com o app aberto lista a pasta, sem notificação', () async {
      final (e, s, p) = await _criar(visao: _visao(itens: const []));
      s.chamadas.clear();
      s.visaoRelatorios = const VisaoRelatorios(
        itens: [_item],
        hoje: '2026-11-28',
        novos: [_item],
      );
      p.pushRelatorioNovo(_nome);
      await _soltar();
      expect(s.chamadas, contains('atualizarRelatorios()'));
      expect(e.relatoriosNovos.map((r) => r.nome), [_nome]);
      expect(p.notificacoes, isEmpty);
    });

    test('tocar na notificação abre a aba Relatórios com o pedido', () async {
      final (e, _, p) = await _criar();
      p.tocarRelatorio(_nome);
      expect(e.aba, Aba.relatorios);
      expect(e.relatorioPedido, _nome);
      expect(e.tomarRelatorioPedido(), _nome);
      expect(e.relatorioPedido, isNull);
      expect(e.tomarRelatorioPedido(), isNull);
    });

    test('toque de fechamento abre a aba com o nome', () async {
      const fechamento = 'relatorio-fechamento-2026-12-01.json';
      final (e, _, p) = await _criar();
      p.tocarRelatorio(fechamento);
      expect(e.aba, Aba.relatorios);
      expect(e.relatorioPedido, fechamento);
    });

    test('relatorioDaPartida abre a aba Relatórios com o pedido', () async {
      final p = PlataformaFalsa(windows: false)..relatorioPartida = _nome;
      final (e, _, _) = await _criar(plataforma: p);
      expect(e.aba, Aba.relatorios);
      expect(e.relatorioPedido, _nome);
    });

    test('partida normal não muda a aba', () async {
      final (e, _, _) = await _criar();
      expect(e.aba, Aba.apuracao);
      expect(e.relatorioPedido, isNull);
    });

    test('falha ao ler a partida não vira aviso', () async {
      final p = PlataformaFalsa(windows: false)..falhaPush = Exception('x');
      final (e, _, _) = await _criar(plataforma: p, email: null);
      expect(e.avisos, isEmpty);
      expect(e.aba, Aba.apuracao);
    });
  });
}
