import 'package:calculadoradarf/app/componentes/controles.dart';
import 'package:calculadoradarf/app/estado/estado_app.dart';
import 'package:calculadoradarf/app/servicos/api.dart';
import 'package:calculadoradarf/app/servicos/eventos.dart';
import 'package:calculadoradarf/app/telas/amigos/tela_amigos.dart';
import 'package:calculadoradarf/app/telas/casca.dart';
import 'package:calculadoradarf/app/telas/conta/tela_conta.dart';
import 'package:calculadoradarf/app/tema/cores_app.dart';
import 'package:calculadoradarf/app/tema/temas.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/integracoes/integracoes.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../apoio/montar.dart';
import '../../apoio/plataforma_falsa.dart';
import '../../apoio/servicos_falsos.dart';

// Altas, para os botões do fim da lista ficarem na tela.
const _pc = Size(1366, 2000);
const _celular = Size(400, 2400);

const _link = 'https://docs.google.com/spreadsheets/d/abc';

const _conectada = EstadoConta(
  email: 'eu@gmail.com',
  temCredencial: true,
  status: StatusSync.ok,
  linkPlanilha: _link,
);

EstadoApp _estado(WidgetTester t) =>
    Provider.of<EstadoApp>(t.element(find.byType(Casca)), listen: false);

Future<void> _abrirConta(
  WidgetTester t,
  ServicosFalsos s, {
  Size tamanho = _pc,
  PlataformaFalsa? plataforma,
}) async {
  await montarApp(t, servicos: s, plataforma: plataforma, tamanho: tamanho);
  _estado(t).irPara(Aba.conta);
  await t.pumpAndSettle();
}

ServicosFalsos _servicos([EstadoConta conta = const EstadoConta()]) =>
    ServicosFalsos()..estadoConta = conta;

Finder _botao(String texto) => find.ancestor(
  of: find.descendant(of: find.byType(TelaConta), matching: find.text(texto)),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

bool _habilitado(WidgetTester t, String texto) =>
    t.widget<ButtonStyleButton>(_botao(texto)).onPressed != null;

Future<void> _escolherTema(WidgetTester t, String chave) async {
  await t.tap(find.byType(SeletorCaixa<TemaVisual>));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(chave)));
}

Color _fundo(WidgetTester t) =>
    Theme.of(t.element(find.byType(Scaffold).first)).scaffoldBackgroundColor;

void main() {
  group('Google sem conta', () {
    testWidgets('mostra o status e Conectar Google', (t) async {
      final s = _servicos(const EstadoConta(temCredencial: true));
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.text('○ Google não conectado'), findsWidgets);
      expect(_habilitado(t, 'Conectar Google'), isTrue);
      expect(find.text('Cancelar login'), findsNothing);
      await t.tap(_botao('Conectar Google'));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('conectar()'));
    });

    testWidgets('Conectar desabilitado com ocupado; Cancelar login durante '
        'o status login', (t) async {
      final s = _servicos(
        const EstadoConta(
          temCredencial: true,
          status: StatusSync.login,
          ocupado: true,
        ),
      );
      await _abrirConta(t, s, tamanho: _celular);
      expect(_habilitado(t, 'Conectar Google'), isFalse);
      expect(find.text('◌ Aguardando login no navegador…'), findsWidgets);
      await t.tap(_botao('Cancelar login'));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('cancelarLogin()'));
      expect(s.chamadas, isNot(contains('conectar()')));
      // o login acabou: o botão volta e o cancelamento some
      s.eventosFalsos.add(const EventoConta(EstadoConta(temCredencial: true)));
      await t.pumpAndSettle();
      expect(_habilitado(t, 'Conectar Google'), isTrue);
      expect(find.text('Cancelar login'), findsNothing);
    });

    testWidgets('conectar sem credencial mostra o aviso do Python', (t) async {
      final s = _servicos();
      await _abrirConta(t, s);
      await t.tap(_botao('Conectar Google'));
      await t.pumpAndSettle();
      expect(find.text('Credencial não encontrada'), findsOneWidget);
      expect(
        find.text(
          'Coloque o arquivo credentials.json na mesma pasta do programa '
          'ou gere o .exe com ele na pasta.',
        ),
        findsOneWidget,
      );
      expect(s.chamadas, isNot(contains('conectar()')));
    });

    testWidgets('erro ao conectar vira aviso sem "Exception:"', (t) async {
      final s = _servicos(const EstadoConta(temCredencial: true))
        ..erros['conectar'] = Exception('Exception: caiu');
      await _abrirConta(t, s);
      await t.tap(_botao('Conectar Google'));
      await t.pumpAndSettle();
      expect(find.text('Login não concluído'), findsOneWidget);
      expect(find.textContaining('Exception:'), findsNothing);
    });
  });

  group('Google conectado', () {
    testWidgets('mostra e-mail, status e o último erro', (t) async {
      final s = _servicos(
        const EstadoConta(
          email: 'eu@gmail.com',
          temCredencial: true,
          status: StatusSync.erro,
          ultimoErro: 'Sem permissão.',
          linkPlanilha: _link,
        ),
      );
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.text('eu@gmail.com'), findsOneWidget);
      expect(find.text('● Erro ao sincronizar'), findsWidgets);
      expect(find.text('Último erro: Sem permissão.'), findsOneWidget);
      expect(find.text('Conectar Google'), findsNothing);
    });

    testWidgets('Sincronizar agora chama o serviço', (t) async {
      final s = _servicos(_conectada);
      await _abrirConta(t, s, tamanho: _celular);
      await t.tap(_botao('Sincronizar agora'));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('sincronizarAgora()'));
    });

    testWidgets('erro ao sincronizar vira aviso', (t) async {
      final s = _servicos(_conectada)..erros['sincronizarAgora'] = Offline();
      await _abrirConta(t, s);
      await t.tap(_botao('Sincronizar agora'));
      await t.pumpAndSettle();
      expect(find.text('Sem conexão com a internet.'), findsOneWidget);
    });

    testWidgets('Abrir planilha abre o link', (t) async {
      final p = PlataformaFalsa();
      final s = _servicos(_conectada);
      await _abrirConta(t, s, tamanho: _celular, plataforma: p);
      await t.tap(_botao('Abrir planilha'));
      await t.pumpAndSettle();
      expect(p.urlsAbertas, [Uri.parse(_link)]);
    });

    testWidgets('Abrir planilha desabilitado sem planilha', (t) async {
      final s = _servicos(
        const EstadoConta(email: 'eu@gmail.com', temCredencial: true),
      );
      await _abrirConta(t, s, tamanho: _celular);
      expect(_habilitado(t, 'Abrir planilha'), isFalse);
    });

    testWidgets("Sair confirma e volta a 'Conectar Google'", (t) async {
      final s = _servicos(_conectada);
      await _abrirConta(t, s, tamanho: _celular);
      await t.tap(_botao('Sair'));
      await t.pumpAndSettle();
      expect(find.text('Sair da conta'), findsOneWidget);
      expect(
        find.text('Os dados continuam salvos neste computador e na planilha.'),
        findsOneWidget,
      );
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(s.chamadas, isNot(contains('sair()')));
      await t.tap(_botao('Sair'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Sair'));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('sair()'));
      s.eventosFalsos.add(const EventoConta(EstadoConta(temCredencial: true)));
      await t.pumpAndSettle();
      expect(_botao('Conectar Google'), findsOneWidget);
      expect(find.text('eu@gmail.com'), findsNothing);
    });

    testWidgets('no Android a confirmação diz "neste aparelho"', (t) async {
      final s = _servicos(_conectada);
      await _abrirConta(
        t,
        s,
        tamanho: _celular,
        plataforma: PlataformaFalsa(windows: false),
      );
      await t.tap(_botao('Sair'));
      await t.pumpAndSettle();
      expect(
        find.text('Os dados continuam salvos neste aparelho e na planilha.'),
        findsOneWidget,
      );
    });
  });

  group('Amigos', () {
    testWidgets('no celular o bloco fica dentro da Conta', (t) async {
      final s = _servicos(_conectada);
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.byType(TelaAmigos), findsOneWidget);
      expect(find.byKey(const Key('amigos-email')), findsOneWidget);
      expect(find.byType(AppBar), findsOneWidget); // só o da casca
    });

    testWidgets('"Ver" no bloco troca a visão e vai para a Apuração', (
      t,
    ) async {
      final s = _servicos(_conectada)
        ..listaAmigos = [Amigo(email: 'bia@gmail.com', desde: '2026-10-01')];
      await _abrirConta(t, s, tamanho: _celular);
      await t.tap(find.byKey(const Key('amigo-ver-bia@gmail.com')));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('carregarAmigo(bia@gmail.com)'));
      expect(_estado(t).amigo, 'bia@gmail.com');
      expect(_estado(t).aba, Aba.apuracao);
    });

    testWidgets('lista: Ver é secundário compacto e Remover é ícone vermelho', (
      t,
    ) async {
      final s = _servicos(_conectada)
        ..listaAmigos = [Amigo(email: 'bia@gmail.com', desde: '2026-10-01')];
      await _abrirConta(t, s, tamanho: const Size(360, 2400));
      final ver = find.byKey(const Key('amigo-ver-bia@gmail.com'));
      final remover = find.byKey(const Key('amigo-remover-bia@gmail.com'));
      expect(t.widget<BotaoSecundario>(ver).compacto, isTrue);
      expect(t.widget<BotaoSecundario>(ver).rotulo, 'Ver');
      final icone = t.widget<BotaoIcone>(remover);
      expect(icone.destrutivo, isTrue);
      expect(icone.tooltip, 'Remover');
      expect(t.getSize(ver).height, 48);
      expect(t.getSize(remover).height, 48);
      expect(t.takeException(), isNull);
      await t.tap(remover);
      await t.pumpAndSettle();
      expect(find.text('Remover amigo'), findsOneWidget);
      expect(
        find.text('bia@gmail.com deixará de ter acesso à sua planilha.'),
        findsOneWidget,
      );
    });

    testWidgets('PC: Abrir amigos é botão secundário', (t) async {
      await _abrirConta(t, _servicos(_conectada));
      final abrir = find.byKey(const Key('conta-abrir-amigos'));
      expect(t.widget(abrir), isA<BotaoSecundario>());
      expect(t.getSize(abrir).height, 40);
    });

    testWidgets('no PC a seção abre o diálogo e o bloco não aparece', (
      t,
    ) async {
      final s = _servicos(_conectada);
      await _abrirConta(t, s);
      expect(find.byType(TelaAmigos), findsNothing);
      await t.tap(find.byKey(const Key('conta-abrir-amigos')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('amigos-dialogo')), findsOneWidget);
    });

    testWidgets('sem conta a seção não aparece', (t) async {
      final s = _servicos(const EstadoConta(temCredencial: true));
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.byType(TelaAmigos), findsNothing);
    });
  });

  group('Configurações', () {
    testWidgets('celular: escolher Terminal no seletor aplica o tema na hora', (
      t,
    ) async {
      final s = _servicos();
      await _abrirConta(t, s, tamanho: _celular);
      final antes = _fundo(t);
      await _escolherTema(t, 'tema-terminal');
      await t.pump();
      final terminal = temaDe(
        resolverTema(TemaVisual.terminal, Brightness.light),
      ).scaffoldBackgroundColor;
      expect(antes, isNot(terminal));
      expect(_fundo(t), terminal);
      await t.pumpAndSettle();
      expect(s.preferenciasSalvas!.tema, TemaVisual.terminal);
    });

    testWidgets('PC: Tema é um Segmentado com os cinco temas, Carteira '
        'primeiro, e o escolhido marcado', (t) async {
      final s = _servicos();
      await _abrirConta(t, s);
      expect(find.byType(SeletorCaixa<TemaVisual>), findsNothing);
      final seg = find.byType(Segmentado<TemaVisual>);
      expect(seg, findsOneWidget);
      expect(t.getSize(seg).height, 40);
      for (final r in [
        'Carteira',
        'Automático',
        'Terminal',
        'Claro',
        'Moderno',
      ]) {
        expect(
          find.descendant(of: seg, matching: find.text(r)),
          findsOneWidget,
        );
      }
      expect(t.widget<Segmentado<TemaVisual>>(seg).opcoes.first, (
        TemaVisual.carteira,
        'Carteira',
      ));
      expect(
        t.getTopLeft(find.byKey(const Key('tema-carteira'))).dx,
        lessThan(t.getTopLeft(find.byKey(const Key('tema-automatico'))).dx),
      );
      expect(t.widget<Segmentado<TemaVisual>>(seg).valor, TemaVisual.claro);
      await t.tap(find.byKey(const Key('tema-moderno')));
      await t.pumpAndSettle();
      expect(t.widget<Segmentado<TemaVisual>>(seg).valor, TemaVisual.moderno);
      expect(s.preferenciasSalvas!.tema, TemaVisual.moderno);
    });

    testWidgets('celular: Tema é um SeletorCaixa com os cinco temas no menu', (
      t,
    ) async {
      final s = _servicos();
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.byType(Segmentado<TemaVisual>), findsNothing);
      final caixa = find.byType(SeletorCaixa<TemaVisual>);
      expect(caixa, findsOneWidget);
      expect(t.getSize(caixa).height, 48);
      expect(
        find.descendant(of: caixa, matching: find.text('Tema')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: caixa, matching: find.text('Claro')),
        findsOneWidget,
      );
      await t.tap(caixa);
      await t.pumpAndSettle();
      for (final k in [
        'carteira',
        'automatico',
        'terminal',
        'claro',
        'moderno',
      ]) {
        expect(find.byKey(Key('tema-$k')), findsOneWidget);
      }
      expect(
        t.widget<SeletorCaixa<TemaVisual>>(caixa).itens.first.$1,
        TemaVisual.carteira,
      );
      await t.tap(find.byKey(const Key('tema-moderno')));
      await t.pumpAndSettle();
      expect(
        t.widget<SeletorCaixa<TemaVisual>>(caixa).valor,
        TemaVisual.moderno,
      );
    });

    testWidgets('a chave de notícias começa ligada e grava ao desligar', (
      t,
    ) async {
      final s = _servicos();
      await _abrirConta(t, s, tamanho: _celular);
      final chave = find.byKey(const Key('conta-notificar'));
      expect(find.text('Notificar notícias relevantes'), findsOneWidget);
      expect(t.widget<Switch>(chave).value, isTrue);
      await t.tap(chave);
      await t.pumpAndSettle();
      expect(t.widget<Switch>(chave).value, isFalse);
      expect(s.preferenciasSalvas!.notificarNoticias, isFalse);
    });

    const bateria =
        'Também com o app fechado; pode atrasar em economia de bateria';

    testWidgets('Android: texto da bateria abaixo da chave, fonte 11 e '
        'textoSuave', (t) async {
      await _abrirConta(
        t,
        _servicos(),
        tamanho: _celular,
        plataforma: PlataformaFalsa(windows: false),
      );
      final texto = find.text(bateria);
      expect(texto, findsOneWidget);
      final estilo = t.widget<Text>(texto).style!;
      expect(estilo.fontSize, 11);
      expect(estilo.color, CoresApp.de(t.element(texto)).textoSuave);
      expect(
        t.getTopLeft(texto).dy,
        greaterThan(
          t.getTopLeft(find.text('Notificar notícias relevantes')).dy,
        ),
      );
    });

    testWidgets('Windows: sem o texto da bateria', (t) async {
      await _abrirConta(t, _servicos(), tamanho: _celular);
      expect(find.text(bateria), findsNothing);
    });

    testWidgets('Web: sem o texto da bateria', (t) async {
      // com sessão: sem ela a Web mostra a tela de login
      final s = _servicos(
        const EstadoConta(
          temCredencial: true,
          temToken: true,
          email: 'eu@gmail.com',
          status: StatusSync.ok,
        ),
      );
      await montarApp(
        t,
        servicos: s,
        plataforma: PlataformaFalsa(windows: false, web: true),
        tamanho: _celular,
      );
      await t.pumpAndSettle();
      _estado(t).irPara(Aba.conta);
      await t.pumpAndSettle();
      expect(find.text('Notificar notícias relevantes'), findsOneWidget);
      expect(find.text(bateria), findsNothing);
    });
  });

  group('Prejuízo acumulado inicial', () {
    const titulo =
        'Prejuízo acumulado antes de 10/2026 (para compensar no imposto)';

    testWidgets('sem corte (antes da migração) o campo não aparece', (t) async {
      await _abrirConta(t, _servicos(), tamanho: _celular);
      expect(find.textContaining('Prejuízo acumulado antes'), findsNothing);
      expect(find.byKey(const Key('prejuizo-comum')), findsNothing);
    });

    testWidgets('edita enquanto o mês de corte está aberto', (t) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(
          mesCorte: '2026-10',
          comum: 1500,
          dayTrade: 0,
          editavel: true,
        );
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.text(titulo), findsOneWidget);
      expect(find.text('Operações comuns'), findsOneWidget);
      expect(find.text('Day trade'), findsOneWidget);
      final comum = find.byKey(const Key('prejuizo-comum'));
      final dt = find.byKey(const Key('prejuizo-dt'));
      expect(t.widget<TextField>(comum).controller!.text, '1500,00');
      expect(t.widget<TextField>(dt).controller!.text, '0,00');
      await t.enterText(comum, '2.000,50');
      await t.enterText(dt, '30');
      await t.tap(find.byKey(const Key('prejuizo-salvar')));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('definirPrejuizoInicial(2000.5, 30.0)'));
      expect(s.prejuizo.comum, 2000.5);
      expect(find.text('Prejuízo inicial salvo.'), findsOneWidget);
    });

    testWidgets('PC: Salvar prejuízo é o principal, na linha dos campos de '
        '40 px', (t) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(
          mesCorte: '2026-10',
          comum: 1500,
          editavel: true,
        );
      await _abrirConta(t, s);
      final salvar = find.byKey(const Key('prejuizo-salvar'));
      expect(t.widget(salvar), isA<BotaoPrincipal>());
      expect(t.getSize(salvar).height, 40);
      final comum = find.byKey(const Key('prejuizo-comum'));
      final dt = find.byKey(const Key('prejuizo-dt'));
      expect(t.getSize(comum).height, 40);
      expect(t.getSize(dt).height, 40);
      expect(t.getCenter(salvar).dy, t.getCenter(comum).dy);
      expect(t.getCenter(salvar).dy, t.getCenter(dt).dy);
      expect(t.getTopLeft(salvar).dx, greaterThan(t.getTopRight(dt).dx));
      // um só principal na área de Configurações
      expect(
        find.widgetWithText(BotaoPrincipal, 'Salvar prejuízo'),
        findsOneWidget,
      );
      await t.enterText(comum, '10');
      await t.tap(salvar);
      await t.pumpAndSettle();
      expect(s.chamadas, contains('definirPrejuizoInicial(10.0, 0.0)'));
    });

    testWidgets('celular: Salvar prejuízo de 48 px à direita, sob os campos', (
      t,
    ) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(mesCorte: '2026-10', editavel: true);
      await _abrirConta(t, s, tamanho: const Size(360, 2400));
      final salvar = find.byKey(const Key('prejuizo-salvar'));
      expect(t.widget(salvar), isA<BotaoPrincipal>());
      expect(t.getSize(salvar).height, 48);
      final dt = find.byKey(const Key('prejuizo-dt'));
      expect(t.getSize(dt).height, 48);
      expect(t.getTopLeft(salvar).dy, greaterThan(t.getBottomLeft(dt).dy));
      expect(t.getTopRight(salvar).dx, t.getTopRight(dt).dx);
      expect(t.takeException(), isNull);
    });

    testWidgets('"-0" vira zero e o salvo aparece normalizado', (t) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(mesCorte: '2026-10', editavel: true);
      await _abrirConta(t, s, tamanho: _celular);
      final comum = find.byKey(const Key('prejuizo-comum'));
      await t.enterText(comum, '-0');
      await t.enterText(find.byKey(const Key('prejuizo-dt')), '1500');
      await t.tap(find.byKey(const Key('prejuizo-salvar')));
      await t.pumpAndSettle();
      expect(s.prejuizo.comum.isNegative, isFalse);
      expect(s.chamadas, contains('definirPrejuizoInicial(0.0, 1500.0)'));
      expect(t.widget<TextField>(comum).controller!.text, '0,00');
      expect(
        t
            .widget<TextField>(find.byKey(const Key('prejuizo-dt')))
            .controller!
            .text,
        '1500,00',
      );
    });

    testWidgets('recarga por sincronização não sobrescreve o que se edita', (
      t,
    ) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(
          mesCorte: '2026-10',
          comum: 100,
          editavel: true,
        );
      await _abrirConta(t, s, tamanho: _celular);
      final comum = find.byKey(const Key('prejuizo-comum'));
      final dt = find.byKey(const Key('prejuizo-dt'));
      await t.enterText(comum, '777');
      s.prejuizo = const PrejuizoInicial(
        mesCorte: '2026-10',
        comum: 100,
        dayTrade: 50,
        editavel: true,
      );
      s.eventosFalsos.add(const EventoDadosMudaram());
      await t.pumpAndSettle();
      expect(t.widget<TextField>(comum).controller!.text, '777');
      expect(t.widget<TextField>(dt).controller!.text, '50,00');
    });

    testWidgets('erro do serviço aparece sob o botão', (t) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(mesCorte: '2026-10', editavel: true)
        ..erros['definirPrejuizoInicial'] = ErroValidacao(
          'O prejuízo inicial não pode ser negativo.',
        );
      await _abrirConta(t, s, tamanho: _celular);
      await t.enterText(find.byKey(const Key('prejuizo-comum')), '-5');
      await t.tap(find.byKey(const Key('prejuizo-salvar')));
      await t.pumpAndSettle();
      expect(
        find.text('O prejuízo inicial não pode ser negativo.'),
        findsOneWidget,
      );
    });

    testWidgets('texto inválido não chama o serviço', (t) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(mesCorte: '2026-10', editavel: true);
      await _abrirConta(t, s, tamanho: _celular);
      await t.enterText(find.byKey(const Key('prejuizo-comum')), 'abc');
      await t.tap(find.byKey(const Key('prejuizo-salvar')));
      await t.pumpAndSettle();
      expect(find.text('Valor inválido.'), findsOneWidget);
      expect(
        s.chamadas.where((c) => c.startsWith('definirPrejuizoInicial')),
        isEmpty,
      );
    });

    testWidgets('fica só leitura depois do fechamento', (t) async {
      final s = _servicos()
        ..prejuizo = const PrejuizoInicial(
          mesCorte: '2026-10',
          comum: 1500,
          dayTrade: 20,
        );
      await _abrirConta(t, s, tamanho: _celular);
      expect(find.text(titulo), findsOneWidget);
      expect(
        t.widget<TextField>(find.byKey(const Key('prejuizo-comum'))).enabled,
        isFalse,
      );
      expect(
        t.widget<TextField>(find.byKey(const Key('prejuizo-dt'))).enabled,
        isFalse,
      );
      expect(find.byKey(const Key('prejuizo-salvar')), findsNothing);
      expect(
        find.text(
          'O mês de corte já foi fechado; o prejuízo inicial não pode mais '
          'ser alterado.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Sobre', () {
    testWidgets('mostra o nome e a versão', (t) async {
      await _abrirConta(t, _servicos(), tamanho: _celular);
      expect(find.text('Versão 2.17.0'), findsOneWidget);
    });

    testWidgets('sem nova versão avisa que já está na mais recente', (t) async {
      final s = _servicos();
      await _abrirConta(t, s, tamanho: _celular);
      await t.tap(_botao('Verificar atualização'));
      await t.pumpAndSettle();
      expect(
        find.text('Você já está na versão mais recente (2.17.0).'),
        findsOneWidget,
      );
    });

    testWidgets('erro avisa que não foi possível verificar', (t) async {
      final s = _servicos()..erros['verificarAtualizacao'] = Offline();
      await _abrirConta(t, s, tamanho: _celular);
      await t.tap(_botao('Verificar atualização'));
      await t.pumpAndSettle();
      expect(
        find.text('Não foi possível verificar atualizações.'),
        findsOneWidget,
      );
    });

    testWidgets('com nova versão oferece a atualização', (t) async {
      final s = _servicos()
        ..infoAtualizacao = const InfoAtualizacao(
          versao: '9.9.9',
          notas: 'Novo.',
          url: 'https://exemplo.com/a.exe',
          tamanho: 10,
          sha256: '',
        );
      await _abrirConta(t, s, tamanho: _celular);
      await t.tap(_botao('Verificar atualização'));
      await t.pumpAndSettle();
      expect(find.text('Nova versão disponível'), findsOneWidget);
      expect(
        find.text('Você já está na versão mais recente (2.17.0).'),
        findsNothing,
      );
    });
  });

  group('botão da conta no cabeçalho (PC)', () {
    final conectar = find.widgetWithText(BotaoSecundario, 'Conectar Google');
    // o avatar com a inicial leva o e-mail no tooltip
    Finder avatar(String email) => find.byTooltip(email);

    testWidgets('sem credencial avisa', (t) async {
      final s = _servicos();
      await montarApp(t, servicos: s);
      await t.tap(conectar);
      await t.pumpAndSettle();
      expect(find.text('Credencial não encontrada'), findsOneWidget);
    });

    testWidgets('sem conta conecta', (t) async {
      final s = _servicos(const EstadoConta(temCredencial: true));
      await montarApp(t, servicos: s);
      await t.tap(conectar);
      await t.pumpAndSettle();
      expect(s.chamadas, contains('conectar()'));
    });

    testWidgets('desabilitado durante o login', (t) async {
      final s = _servicos(
        const EstadoConta(
          temCredencial: true,
          status: StatusSync.login,
          ocupado: true,
        ),
      );
      await montarApp(t, servicos: s);
      expect(t.widget<BotaoSecundario>(conectar).onPressed, isNull);
    });

    testWidgets('conectada abre o menu do Windows', (t) async {
      final p = PlataformaFalsa();
      final s = _servicos(
        const EstadoConta(
          email: 'eu@gmail.com',
          temCredencial: true,
          status: StatusSync.erro,
          ultimoErro: 'Sem permissão.',
          linkPlanilha: _link,
        ),
      );
      await montarApp(t, servicos: s, plataforma: p);
      await t.tap(avatar('eu@gmail.com'));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Planilha "Calculadora DARF" no seu Google Drive.'
          '\n\nÚltimo erro: Sem permissão.',
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Abrir planilha'));
      await t.pumpAndSettle();
      expect(p.urlsAbertas, [Uri.parse(_link)]);
      expect(find.text('Sem permissão.'), findsNothing);
    });

    testWidgets('o menu sincroniza e sai com confirmação', (t) async {
      final s = _servicos(_conectada);
      await montarApp(t, servicos: s);
      await t.tap(avatar('eu@gmail.com'));
      await t.pumpAndSettle();
      expect(
        find.text('Planilha "Calculadora DARF" no seu Google Drive.'),
        findsOneWidget,
      );
      await t.tap(find.text('Sincronizar agora'));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('sincronizarAgora()'));
      await t.tap(avatar('eu@gmail.com'));
      await t.pumpAndSettle();
      await t.tap(find.text('Sair da conta'));
      await t.pumpAndSettle();
      expect(
        find.text('Os dados continuam salvos neste computador e na planilha.'),
        findsOneWidget,
      );
      await t.tap(find.widgetWithText(FilledButton, 'Sair'));
      await t.pumpAndSettle();
      expect(s.chamadas, contains('sair()'));
    });
  });
}
