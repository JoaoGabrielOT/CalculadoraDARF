import 'package:calculadoradarf/app/servicos/eventos.dart';
import 'package:calculadoradarf/app/servicos/locais/noticias_local.dart';
import 'package:calculadoradarf/app/servicos/locais/noticias_segundo_plano.dart';
import 'package:calculadoradarf/integracoes/integracoes.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integracoes/apoio/cliente_falso.dart';

const _agora = 1761000000.123;

late ArmazenamentoMemoria disco;
late Repositorio repo;
late ClienteFalso falso;

/// Pedidos do Google Notícias (a busca por ticker).
Iterable<PedidoGravado> get buscas =>
    falso.pedidos.where((p) => p.url.host == 'news.google.com');

String rss(String titulo) =>
    '<rss><channel><item><title>$titulo</title>'
    '<link>https://exemplo.com/PETR4</link>'
    '<pubDate>Mon, 20 Oct 2025 22:00:00 GMT</pubDate>'
    '<source url="https://exemplo.com">Exemplo</source>'
    '</item></channel></rss>';

RespostaFalsa _responder(PedidoGravado p) {
  if (p.url.host == 'news.google.com' && p.url.path == '/rss/search') {
    return RespostaFalsa(200, texto: rss('Petrobras divulga fato relevante'));
  }
  return RespostaFalsa(404, texto: 'nada', motivo: 'Not Found');
}

void config({List<String> radar = const ['PETR4'], bool? notificar}) {
  final cfg = repo.lerConfig();
  for (final t in radar) {
    adicionarRadar(cfg, t);
  }
  if (notificar != null) cfg.extras['noticias_notificar'] = notificar;
  repo.gravarConfig(cfg, carimbar: false);
}

/// PETR4 já buscado há [minutos] (não é mais a estreia do ativo).
void conhecido({int minutos = 11}) => gravarEstado(
  disco,
  EstadoNoticias(conhecidos: ['PETR4'], hora: ambiente.agora() - minutos * 60),
);

Future<List<(String, String, String)>> verificar() =>
    verificarNoticiasEmSegundoPlano(
      disco: disco,
      cliente: falso,
      executar: executarDireto,
    );

/// O lado do app aberto: o mesmo disco, com o `NoticiasLocal` do isolate.
NoticiasLocal app(List<EventoServico> eventos) {
  final cache = CacheBinarioMemoria();
  return NoticiasLocal(
    repo: repo,
    servico: ServicoNoticias(
      cliente: falso,
      armazenamento: disco,
      executar: executarDireto,
    ),
    logos: Logos(http: ClienteHttp(falso), cache: cache),
    cache: cache,
    navegador: ClienteHttp(falso),
    emitir: eventos.add,
  );
}

void main() {
  setUp(() {
    ambiente = Ambiente.fixo(agora: _agora);
    disco = ArmazenamentoMemoria();
    repo = Repositorio(disco);
    falso = ClienteFalso(_responder);
  });

  tearDown(() => ambiente = Ambiente.sistema());

  test('devolve os textos de textosNotificacao das novas relevantes', () async {
    config();
    conhecido();
    final textos = await verificar();
    final d = lerEstado(disco);
    expect(d.itens, hasLength(1));
    expect(textos, textosNotificacao(d.itens));
    expect(textos.single.$1, contains('PETR4'));
    expect(d.vistos.keys, [d.itens.single.id], reason: 'marca como visto');
  });

  test('opção "Notificar notícias relevantes" desligada: nem busca', () async {
    config(notificar: false);
    conhecido();
    expect(await verificar(), isEmpty);
    expect(falso.pedidos, isEmpty);
  });

  test('opção ausente vale como ligada (padrão)', () async {
    config();
    conhecido();
    expect(await verificar(), hasLength(1));
  });

  test('radar vazio: nem busca', () async {
    config(radar: const []);
    expect(await verificar(), isEmpty);
    expect(falso.pedidos, isEmpty);
  });

  test('config ilegível: termina sem notificar, sem lançar e sem gravar '
      'a config', () async {
    disco.gravar('config.json', '{');
    conhecido();
    expect(await verificar(), isEmpty);
    expect(falso.pedidos, isEmpty);
    expect(disco.ler('config.json'), '{');
  });

  test('busca há menos de 10 min (do app ou da tarefa): não busca', () async {
    config();
    conhecido(minutos: 9);
    expect(await verificar(), isEmpty);
    expect(falso.pedidos, isEmpty);
  });

  test('não grava noticias_detalhes.json nem baixa as prévias', () async {
    config();
    conhecido();
    await verificar();
    expect(disco.existe(arquivoDetalhes), isFalse);
    expect(falso.pedidos.where((p) => p.url.host == 'exemplo.com'), isEmpty);
    expect(buscas, hasLength(1));
  });

  test('erro de rede não lança: a próxima rodada tenta de novo', () async {
    config();
    conhecido();
    falso = ClienteFalso((_) => RespostaFalsa(500, texto: 'x', motivo: 'Erro'));
    expect(await verificar(), isEmpty);
  });

  group('tarefa e app aberto não avisam a mesma notícia', () {
    test('a tarefa avisa; depois o app não emite as mesmas novas', () async {
      config();
      conhecido();
      expect(await verificar(), hasLength(1));
      final eventos = <EventoServico>[];
      await app(eventos).atualizarNoticias(forcar: true);
      expect(eventos.whereType<EventoNoticias>().single.notificar, isEmpty);
    });

    test('o app avisa; depois a tarefa não devolve as mesmas', () async {
      config();
      conhecido();
      final eventos = <EventoServico>[];
      await app(eventos).atualizarNoticias(forcar: true);
      expect(
        eventos.whereType<EventoNoticias>().single.notificar,
        hasLength(1),
      );
      // passou a porta de 10 min: a tarefa busca de novo, sem novidade
      ambiente = Ambiente.fixo(agora: _agora + 11 * 60);
      expect(await verificar(), isEmpty);
      expect(buscas, hasLength(2));
    });
  });
}
