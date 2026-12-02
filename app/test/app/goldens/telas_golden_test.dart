// Goldens das seis abas nos quatro temas, no PC (1366×768) e no celular
// (360×800). Serviços falsos com os dados de `dados_exemplo.dart`, relógio
// fixo e logos/imagens de notícia gerados aqui como PNGs pequenos.
@Tags(['golden'])
library;

import 'dart:typed_data';

import 'package:calculadoradarf/app/app.dart';
import 'package:calculadoradarf/app/estado/estado_app.dart';
import 'package:calculadoradarf/app/servicos/api.dart';
import 'package:calculadoradarf/app/telas/casca.dart';
import 'package:calculadoradarf/app/tema/tema_visual.dart';
import 'package:calculadoradarf/integracoes/integracoes.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';

import '../../nucleo/apoio/fixture_relatorio.dart';
import '../apoio/dados_exemplo.dart';
import '../apoio/fontes.dart';
import '../apoio/montar.dart';
import '../apoio/plataforma_falsa.dart';
import '../apoio/servicos_falsos.dart';

const _agora = 1761000000.123;

const _tamanhos = {'pc': Size(1366, 768), 'celular': Size(360, 800)};

const _temas = {
  'carteira': TemaVisual.carteira,
  'terminal': TemaVisual.terminal,
  'claro': TemaVisual.claro,
  'moderno': TemaVisual.moderno,
};

/// PNG quadrado de uma cor só, com um círculo claro no meio (logo falsa).
Uint8List _pngLogo(int r, int g, int b) {
  final im = img.Image(width: 32, height: 32);
  img.fill(im, color: img.ColorRgb8(r, g, b));
  img.fillCircle(
    im,
    x: 16,
    y: 16,
    radius: 9,
    color: img.ColorRgb8(255, 255, 255),
  );
  return img.encodePng(im);
}

/// PNG 16:9 em degradê (foto falsa de notícia).
Uint8List _pngFoto(int r, int g, int b) {
  final im = img.Image(width: 64, height: 36);
  for (var x = 0; x < 64; x++) {
    for (var y = 0; y < 36; y++) {
      final f = (x + y) / 100;
      im.setPixelRgb(
        x,
        y,
        (r * (1 - f)).round(),
        (g * (1 - f)).round(),
        (b * (1 - f)).round(),
      );
    }
  }
  return img.encodePng(im);
}

final _logos = {
  'PETR4': _pngLogo(0, 120, 60),
  'VALE3': _pngLogo(0, 100, 140),
  'WEGE3': _pngLogo(0, 70, 160),
};

DadosAtivo _dados(String ticker, String nome, double preco, double varPct) {
  final variacao = preco * varPct / (100 + varPct);
  const media = 30.0;
  return DadosAtivo(
    ticker: ticker,
    nome: nome,
    preco: preco,
    media6m: media,
    atr: 0.9,
    atrPct: 2.5,
    risco: classificarRisco(2.5),
    variacao: variacao,
    variacaoPct: varPct,
    vsMediaPct: (preco / media - 1) * 100,
  );
}

Grafico _grafico(String ticker, List<double> valores, double referencia) =>
    Grafico(
      ticker: ticker,
      periodo: '1D',
      pontos: [
        for (var i = 0; i < valores.length; i++)
          (1761000000 + i * 600, valores[i]),
      ],
      referencia: referencia,
      desvio: -10800,
      intradiario: true,
    );

Noticia _noticia(
  String id,
  String titulo,
  double idade, {
  List<String> tickers = const [],
  List<String> temas = const [],
  String fonte = 'Fonte A',
}) => Noticia(
  id: id,
  titulo: titulo,
  link: 'https://exemplo.com/$id',
  fonte: fonte,
  fonteUrl: 'https://fonte.example.com',
  data: _agora - idade,
  tickers: tickers,
  temas: temas,
);

DetalheNoticia _detalhe(String id, {bool foto = true, String resumo = ''}) =>
    DetalheNoticia(
      url: 'https://materia.example.com/$id',
      img: foto ? 'https://img.example.com/$id.png' : '',
      resumo: resumo,
      hora: _agora,
    );

/// Outubro de `dados_exemplo` mais operações dos últimos dias, para a Caixa
/// ter liquidações pendentes (hoje é 2026-10-28).
Mes _outubro() {
  final m = mesAbertoExemplo();
  return Mes(
    mes: m.mes,
    lotes: [
      ...m.lotes,
      Lote(
        id: 'L4',
        ticker: 'WEGE3',
        tipo: 'Ação',
        dataCompra: '2026-10-26',
        qtd: 100,
        preco: 40.5,
        vendas: [Venda(id: 'V2', data: '2026-10-28', qtd: 30, preco: 41.2)],
      ),
      Lote(
        id: 'L5',
        ticker: 'ITUB4',
        tipo: 'Ação',
        dataCompra: '2026-10-27',
        qtd: 50,
        preco: 33,
      ),
    ],
  );
}

VisaoCaixa _caixa() {
  final cfg = Config(caixa: Caixa(saldo: 5000, data: '2026-10-01'));
  final meses = {'2026-09': mesFechadoExemplo(), '2026-10': _outubro()};
  final resumo = resumoCaixa(cfg, meses, hoje: hojeExemplo);
  return VisaoCaixa(
    resumo: resumo,
    projecao: projecaoCaixa(resumo, hoje: hojeExemplo),
    agenda: agendaCaixa(resumo, hoje: hojeExemplo),
    hoje: hojeExemplo,
  );
}

ServicosFalsos _servicos({
  bool guia = false,
  bool v2 = false,
  bool v3 = false,
  bool fechamento = false,
}) {
  final s = _ServicosGolden()
    ..visoes['2026-10'] = visaoExemplo(_outubro())
    ..visaoCaixa = _caixa()
    ..precos = {
      'PETR4': 36.2,
      'VALE3': 58.4,
      'AAPL34': 57.1,
      'WEGE3': 41.07,
      'ITUB4': 33.4,
    }
    ..cotacoesAtuaisResp = {
      for (final e in {
        'PETR4': 36.2,
        'VALE3': 58.4,
        'AAPL34': 57.1,
        'WEGE3': 41.07,
        'ITUB4': 33.4,
      }.entries)
        e.key: CotacaoAtual(
          preco: e.value,
          hora: DataHora.parse('2026-10-28T14:05:00-03:00'),
          fonte: 'Yahoo',
        ),
    }
    ..metasAtivasFalsas = 2
    ..visaoRelatorios = _visaoRelatorios(
      guia: guia,
      v2: v2,
      v3: v3,
      fechamento: fechamento,
    )
    ..estadoConta = const EstadoConta(
      email: 'investidor@gmail.com',
      temCredencial: true,
      temToken: true,
      status: StatusSync.ok,
      ultimaSync: _agora - 120,
      linkPlanilha: 'https://docs.google.com/spreadsheets/d/abc',
    )
    ..prejuizo = const PrejuizoInicial(
      mesCorte: '2026-10',
      comum: 1250,
      dayTrade: 80,
      editavel: true,
    )
    ..listaAmigos = [Amigo(email: 'amigo@gmail.com', desde: '2026-09-01')]
    ..cotacoesFalsas = {
      'PETR4': CotacaoOk(_dados('PETR4', 'Petrobras PN', 36.2, 1.85)),
      'WEGE3': CotacaoOk(_dados('WEGE3', 'WEG ON', 41.07, -0.92)),
      'MXRF11': CotacaoOk(_dados('MXRF11', 'Maxi Renda', 9.68, 0.31)),
    }
    ..graficosFalsos = {
      'PETR4': _grafico('PETR4', [35.5, 35.7, 35.6, 35.9, 36.0, 36.2], 35.54),
      'WEGE3': _grafico('WEGE3', [41.4, 41.3, 41.35, 41.1, 41.0, 41.07], 41.45),
      'MXRF11': _grafico('MXRF11', [9.65, 9.66, 9.64, 9.67, 9.66, 9.68], 9.65),
    }
    ..visaoNoticias = VisaoNoticias(
      itens: [
        _noticia(
          'n1',
          'Petrobras anuncia dividendos acima do esperado',
          1800,
          tickers: ['PETR4'],
          temas: ['Dividendos'],
        ),
        _noticia(
          'n2',
          'WEG amplia fábrica e reforça projeção de receita para 2027',
          5400,
          tickers: ['WEGE3'],
          fonte: 'Fonte B',
        ),
        _noticia('n3', 'Copom mantém a Selic', 9000, temas: ['Macro']),
        _noticia(
          'n4',
          'Maxi Renda divulga rendimento mensal',
          14400,
          tickers: ['MXRF11'],
          temas: ['Proventos'],
        ),
        _noticia(
          'n5',
          'Petrobras conclui venda de refinaria no Nordeste',
          30000,
          tickers: ['PETR4'],
          fonte: 'Fonte B',
        ),
      ],
      detalhes: {
        'n1': _detalhe('n1', resumo: 'Conselho aprovou pagamento extra.'),
        'n2': _detalhe('n2', resumo: 'Investimento de R\$ 1 bilhão.'),
        'n3': _detalhe('n3', foto: false),
        'n4': _detalhe('n4', resumo: 'Rendimento de R\$ 0,10 por cota.'),
        'n5': _detalhe('n5', foto: false),
      },
      naoLidas: 2,
      hora: _agora - 300,
      lidasAte: 0,
      erros: const {},
      rodando: false,
      radar: const [
        ('PETR4', 'Petrobras PN'),
        ('WEGE3', 'WEG ON'),
        ('MXRF11', 'Maxi Renda'),
      ],
      novas: const {'n1', 'n2'},
    );
  s.imagemNoticiaFn = (url) async =>
      url.contains('n1') ? _pngFoto(40, 90, 160) : _pngFoto(170, 90, 40);
  s.faviconFn = (_) async => _pngLogo(200, 60, 60);
  // extremos da Apuração: faixa de ±10% em torno da cotação do ticker
  s.barrasFn = (ticker, desde) => Future.value(
    barrasAoRedor(
      s.precos[ticker] ?? 30,
      desde: desde ?? '2026-09-01',
      ate: hojeExemplo,
    ),
  );
  return s;
}

/// A fixture como o relatório de hoje e três itens na lista (24 a 26/11).
/// Com [v2], as fixtures do schema 2: hoje 01/12 com a abertura e o
/// fechamento (o aberto é o fechamento, ou a abertura sem [fechamento]),
/// 30/11 só com a abertura e 27/11 com os dois. Com [v3], as fixtures do
/// schema 3 (trading): hoje 03/12, o fechamento ou a abertura sem
/// [fechamento], e o histórico como o da v2.
VisaoRelatorios _visaoRelatorios({
  bool guia = false,
  bool v2 = false,
  bool v3 = false,
  bool fechamento = false,
}) {
  if (v3) {
    final atual = Relatorio.deJson(
      fechamento ? fixtureFechamentoV3() : fixtureAberturaV3(),
    );
    const outro = Termometro(positiva: 9, mista: 6, neutra: 4, negativa: 3);
    return VisaoRelatorios(
      itens: [
        for (final (d, tipo) in [
          ('2026-12-03', TipoRelatorio.fechamento),
          ('2026-12-03', TipoRelatorio.abertura),
          ('2026-12-02', TipoRelatorio.abertura),
          ('2026-12-01', TipoRelatorio.fechamento),
          ('2026-12-01', TipoRelatorio.abertura),
        ])
          ResumoRelatorio(
            nome: nomeRelatorio(d, tipo),
            data: d,
            termometro: d == atual.data && tipo == atual.tipo
                ? atual.termometro
                : outro,
          ),
      ],
      hoje: '2026-12-03',
      atual: atual,
      nomeAtual: nomeRelatorio(atual.data, atual.tipo),
      ehHoje: true,
    );
  }
  if (v2) {
    final atual = Relatorio.deJson(
      fechamento ? fixtureFechamentoV2() : fixtureAberturaV2(),
    );
    const outro = Termometro(positiva: 9, mista: 6, neutra: 4, negativa: 3);
    return VisaoRelatorios(
      itens: [
        for (final (d, tipo) in [
          ('2026-12-01', TipoRelatorio.fechamento),
          ('2026-12-01', TipoRelatorio.abertura),
          ('2026-11-30', TipoRelatorio.abertura),
          ('2026-11-27', TipoRelatorio.fechamento),
          ('2026-11-27', TipoRelatorio.abertura),
        ])
          ResumoRelatorio(
            nome: nomeRelatorio(d, tipo),
            data: d,
            termometro: d == atual.data && tipo == atual.tipo
                ? atual.termometro
                : outro,
          ),
      ],
      hoje: '2026-12-01',
      atual: atual,
      nomeAtual: nomeRelatorio(atual.data, atual.tipo),
      ehHoje: true,
    );
  }
  final atual = Relatorio.deJson(
    guia ? fixtureRelatorioGuia() : fixtureRelatorio(),
  );
  return VisaoRelatorios(
    itens: [
      for (final (d, t) in [
        ('2026-11-26', atual.termometro),
        (
          '2026-11-25',
          const Termometro(positiva: 9, mista: 6, neutra: 4, negativa: 3),
        ),
        (
          '2026-11-24',
          const Termometro(positiva: 5, mista: 8, neutra: 2, negativa: 7),
        ),
      ])
        ResumoRelatorio(
          nome: 'relatorio-abertura-$d.json',
          data: d,
          termometro: t,
        ),
    ],
    hoje: '2026-11-26',
    atual: atual,
    ehHoje: true,
  );
}

/// Os falsos comuns mais as logos.
class _ServicosGolden extends ServicosFalsos {
  @override
  Future<ImagemBytes?> logo(String ticker) async {
    final b = _logos[ticker];
    return b == null ? null : ImagemBytes(bytes: b, svg: false);
  }
}

/// Decodifica as imagens à vista (a decodificação é assíncrona de verdade e
/// não anda no relógio falso do teste).
Future<void> _decodificarImagens(WidgetTester t) async {
  for (var i = 0; i < 2; i++) {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pumpAndSettle();
  }
}

/// Setembro fechado com PETR4 ainda em carteira no último dia do mês.
ServicosFalsos _servicosComPosicao() {
  final s = _servicos();
  s.visoes['2026-09'] = visaoExemplo(
    Mes(
      mes: '2026-09',
      fechado: true,
      lotes: [
        ...mesFechadoExemplo().lotes,
        Lote(
          id: 'F2',
          ticker: 'PETR4',
          tipo: 'Ação',
          dataCompra: '2026-09-10',
          qtd: 100,
          preco: 31.5,
        ),
        Lote(
          id: 'F3',
          ticker: 'VALE3',
          tipo: 'Ação',
          dataCompra: '2026-09-15',
          qtd: 50,
          preco: 59.8,
        ),
      ],
    ),
  );
  return s;
}

/// 30 pregões até 2026-10-27 fechando em 10; [topo] é a resistência.
List<BarraDiaria> _barrasSug(double topo) => [
  for (var i = 0; i < 30; i++)
    BarraDiaria(
      data: somarDias('2026-10-27', -(29 - i)),
      abre: 10,
      alta: i == 12 ? topo : 10.2,
      baixa: 9.8,
      fech: 10,
      volume: 2e6,
    ),
];

/// Sugestões por ativo: PETR4 com oportunidade, VALE3 sem e WEGE3 com a
/// falha da fonte.
ServicosFalsos _servicosSugestoes() {
  final s = _servicos();
  CompraNaPosicao compra(String id, String data, int qtd, double preco) =>
      CompraNaPosicao(
        loteId: id,
        mes: '2026-10',
        dataCompra: data,
        qtdOriginal: qtd,
        restante: qtd,
        preco: preco,
      );
  PosicaoAtivo posicao(String t, List<CompraNaPosicao> c) => PosicaoAtivo(
    ticker: t,
    tipo: 'Ação',
    qtd: c.fold(0, (a, x) => a + x.restante),
    custoGerencial: c.fold(0.0, (a, x) => a + x.restante * x.preco),
    compras: c,
  );
  final cotacao = CotacaoInfo(
    preco: 10,
    hora: DataHora.parse('2026-10-28T11:55:00-03:00'),
    fonte: 'Yahoo',
    atual: true,
  );
  final petr = Lote(
    id: 'L1',
    ticker: 'PETR4',
    tipo: 'Ação',
    dataCompra: '2026-10-05',
    qtd: 100,
    preco: 9,
  );
  s.visaoMetas = VisaoMetas(
    metas: const [],
    descricoes: const {},
    lotes: [(mes: '2026-10', lote: petr, livre: 100)],
    ativas: 0,
  );
  s.visaoSugestoes = VisaoSugestoes(
    ativos: [
      SugestaoAtivo(
        ticker: 'PETR4',
        estado: EstadoDados.ok,
        cotacao: cotacao,
        barras: _barrasSug(12.5),
        posicao: posicao('PETR4', [compra('L1', '2026-10-05', 100, 9)]),
      ),
      SugestaoAtivo(
        ticker: 'VALE3',
        estado: EstadoDados.ok,
        cotacao: cotacao,
        barras: _barrasSug(10.2),
        posicao: posicao('VALE3', [compra('L2', '2026-10-06', 50, 9.5)]),
      ),
      SugestaoAtivo(
        ticker: 'WEGE3',
        estado: EstadoDados.falha,
        mensagem: 'Sem conexão com a internet.',
        posicao: posicao('WEGE3', [compra('L3', '2026-10-07', 30, 40)]),
      ),
    ],
    rodape: const [('Patrimônio considerado', 'R\$ 10.000,00', null)],
  );
  return s;
}

void main() {
  setUp(() => ambiente = Ambiente.fixo(hoje: hojeExemplo, agora: _agora));
  tearDown(() => ambiente = Ambiente.sistema());

  // Sem a fonte dos símbolos o grupo é pulado com o motivo (Linux, CI).
  group('telas', skip: motivoParaPularGoldens() ?? false, () {
    // Apuração de um mês fechado: a posição no último dia (padrão) e a
    // carteira atual (lotes do mês aberto) escolhida no seletor.
    // e a posição com os indicadores do PETR4 abertos.
    for (final modo in ['posicao_historica', 'carteira_atual', 'indicadores']) {
      final carteira = modo == 'carteira_atual';
      for (final tema in _temas.entries) {
        for (final tamanho in _tamanhos.entries) {
          final nome = 'apuracao_${modo}_${tema.key}_${tamanho.key}';
          testWidgets(nome, (t) async {
            debugDisableShadows = false;
            try {
              await montarApp(
                t,
                servicos: _servicosComPosicao(),
                tema: tema.value,
                tamanho: tamanho.value,
              );
              await t.pumpAndSettle();
              final estado = Provider.of<EstadoApp>(
                t.element(find.byType(Casca)),
                listen: false,
              );
              estado.irPara(Aba.apuracao);
              await t.pumpAndSettle();
              estado.trocarMes('2026-09');
              await t.pumpAndSettle();
              final seletor = find.byKey(const Key('seletor-posicao'));
              for (var i = 0; i < 30 && seletor.evaluate().isEmpty; i++) {
                await t.drag(
                  find.byType(CustomScrollView).first,
                  const Offset(0, -300),
                );
                await t.pumpAndSettle();
              }
              await t.pumpAndSettle();
              // o seletor e a primeira linha à vista, seja qual for o
              // tamanho do que vem antes da lista
              await Scrollable.ensureVisible(
                t.element(seletor),
                alignment: 0.2,
              );
              await t.pumpAndSettle();
              if (carteira) {
                await t.tap(find.text('Carteira atual'));
                await t.pumpAndSettle();
              }
              if (modo == 'indicadores') {
                await t.tap(find.byKey(const Key('ativo-PETR4')));
                await t.pumpAndSettle();
              }
              // no celular a lista fica abaixo dos indicadores
              await Scrollable.ensureVisible(
                t.element(seletor),
                alignment: 0.2,
              );
              await _decodificarImagens(t);
              await expectLater(
                find.byKey(chaveCaptura),
                matchesGoldenFile('arquivos/$nome.png'),
              );
            } finally {
              debugDisableShadows = true;
            }
          });
        }
      }
    }

    // Aba Sugestões (janela de metas): os três estados fechados e, no tema
    // claro, o ativo com oportunidade aberto (topo e fim).
    for (final variante in ['', 'expandido', 'saida']) {
      for (final tema in _temas.entries) {
        if (variante != '' && tema.key != 'claro') continue;
        for (final tamanho in _tamanhos.entries) {
          final nome =
              'metas_sugestoes${variante.isEmpty ? '' : '_$variante'}'
              '_${tema.key}_${tamanho.key}';
          testWidgets(nome, (t) async {
            debugDisableShadows = false;
            try {
              await montarApp(
                t,
                servicos: _servicosSugestoes(),
                tema: tema.value,
                tamanho: tamanho.value,
              );
              await t.pumpAndSettle();
              await t.tap(find.textContaining('Meta de lucro').first);
              await t.pumpAndSettle();
              if (variante.isNotEmpty) {
                await t.tap(find.byKey(const ValueKey('abrir-PETR4')));
                await t.pumpAndSettle();
                if (variante == 'saida') {
                  for (final k in ['simular-PETR4', 'como-PETR4']) {
                    await Scrollable.ensureVisible(
                      t.element(find.byKey(ValueKey(k))),
                    );
                    await t.pumpAndSettle();
                    await t.tap(find.byKey(ValueKey(k)));
                    await t.pumpAndSettle();
                  }
                }
                // 'expandido': o topo do cartão (resumo e aba Mercado);
                // 'saida': a simulação de saída, "Como calculei" e as compras
                await Scrollable.ensureVisible(
                  t.element(
                    variante == 'saida'
                        ? find.text('Compras (gerencial)')
                        : find.byKey(const ValueKey('abrir-PETR4')),
                  ),
                  alignment: variante == 'saida' ? 0.7 : 0.0,
                );
                await t.pumpAndSettle();
              }
              await _decodificarImagens(t);
              await expectLater(
                find.byKey(chaveCaptura),
                matchesGoldenFile('arquivos/$nome.png'),
              );
            } finally {
              debugDisableShadows = true;
            }
          });
        }
      }
    }

    // Aba Relatórios rolada até os destaques (com a tabela) e até a grade dos
    // ativos; `cartao` e `guia` abrem pela grade o relatório de um ativo em
    // destaque. Schema 2: `fechamento` rola até o placar do Radar,
    // `cartao_fechamento` e `cartao_v2` abrem o PETR4 do fechamento e da
    // abertura de 01/12. Schema 3 (código das variantes; as chaves
    // `secao-radar-trading` e `regua-PETR4` vêm com as telas de trading, e os
    // PNG são gerados depois delas): `trading` e `trading_fechamento` rolam
    // até o Radar de trading, `trading_lista` até os ativos, `cartao_trading`
    // abre o PETR4 e `cartao_trading_regua` rola esse cartão até a régua.
    for (final (variante, chave) in [
      ('destaques', 'secao-destaques'),
      ('grade', 'secao-h'),
      ('cartao', 'grade-RENT3'),
      ('guia', 'grade-BPAC11'),
      ('fechamento', 'secao-placar-radar'),
      ('cartao_fechamento', 'grade-PETR4'),
      ('cartao_v2', 'grade-PETR4'),
      ('trading', 'secao-radar-trading'),
      ('trading_lista', 'secao-h'),
      ('trading_fechamento', 'secao-radar-trading'),
      ('cartao_trading', 'grade-PETR4'),
      ('cartao_trading_regua', 'grade-PETR4'),
    ]) {
      for (final tema in _temas.entries) {
        if (tema.key == 'moderno' &&
            variante != 'grade' &&
            variante != 'trading_lista') {
          continue;
        }
        for (final tamanho in _tamanhos.entries) {
          final nome = 'relatorios_${variante}_${tema.key}_${tamanho.key}';
          testWidgets(nome, (t) async {
            debugDisableShadows = false;
            try {
              await montarApp(
                t,
                servicos: _servicos(
                  guia: variante == 'guia',
                  v2: const {
                    'fechamento',
                    'cartao_fechamento',
                    'cartao_v2',
                  }.contains(variante),
                  v3: variante.contains('trading'),
                  fechamento: variante.contains('trading')
                      ? variante == 'trading_fechamento'
                      : variante != 'cartao_v2',
                ),
                tema: tema.value,
                tamanho: tamanho.value,
              );
              await t.pumpAndSettle();
              Provider.of<EstadoApp>(
                t.element(find.byType(Casca)),
                listen: false,
              ).irPara(Aba.relatorios);
              await t.pumpAndSettle();
              final alvo = find.byKey(Key(chave));
              for (var i = 0; i < 60 && alvo.evaluate().isEmpty; i++) {
                await t.drag(
                  find.byType(CustomScrollView).first,
                  const Offset(0, -300),
                );
                await t.pumpAndSettle();
              }
              await Scrollable.ensureVisible(t.element(alvo), alignment: 0.05);
              await t.pumpAndSettle();
              if (chave.startsWith('grade-')) {
                await t.tap(alvo);
                await t.pumpAndSettle();
              }
              if (variante == 'cartao_trading_regua') {
                await Scrollable.ensureVisible(
                  t.element(find.byKey(const Key('regua-PETR4'))),
                  alignment: 0.3,
                );
                await t.pumpAndSettle();
              }
              await _decodificarImagens(t);
              await expectLater(
                find.byKey(chaveCaptura),
                matchesGoldenFile('arquivos/$nome.png'),
              );
            } finally {
              debugDisableShadows = true;
            }
          });
        }
      }
    }

    for (final aba in Aba.values) {
      for (final tema in _temas.entries) {
        for (final tamanho in _tamanhos.entries) {
          final nome = '${aba.name}_${tema.key}_${tamanho.key}';
          testWidgets(nome, (t) async {
            // Sombras de verdade (o padrão do teste troca por um contorno
            // preto); volta antes do fim do corpo, que confere a variável.
            debugDisableShadows = false;
            try {
              await montarApp(
                t,
                servicos: _servicos(),
                // celular é Android: Conta e Notícias mostram o texto da
                // tarefa com o app fechado
                plataforma:
                    tamanho.key == 'celular' &&
                        (aba == Aba.conta || aba == Aba.noticias)
                    ? PlataformaFalsa(windows: false)
                    : null,
                tema: tema.value,
                tamanho: tamanho.value,
              );
              await t.pumpAndSettle();
              Provider.of<EstadoApp>(
                t.element(find.byType(Casca)),
                listen: false,
              ).irPara(aba);
              await t.pumpAndSettle();
              if (aba == Aba.conta) {
                // mostra inteiro o bloco do prejuízo inicial (Configurações)
                await Scrollable.ensureVisible(
                  t.element(find.byKey(const Key('prejuizo-salvar'))),
                  alignment: 0.8,
                );
                await t.pumpAndSettle();
              }
              await _decodificarImagens(t);
              await expectLater(
                find.byKey(chaveCaptura),
                matchesGoldenFile('arquivos/$nome.png'),
              );
            } finally {
              debugDisableShadows = true;
            }
          });
        }
      }
    }
  });
}
