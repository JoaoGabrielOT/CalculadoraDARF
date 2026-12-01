// Modelo tolerante dos relatórios (abertura e fechamento, schema 1 e 2; JSON
// gerado por uma automação externa). Campo ausente ou de tipo errado vira
// null ou lista vazia; enum desconhecido vira o valor neutro (ou null, quando
// o campo é opcional); campos extras são ignorados.

import '../compat/numeros.dart';
import '../compat/ordenacao.dart';
import '../formatacao.dart';

/// Maior `schemaVersion` que o app conhece; acima disso, aviso discreto.
const int versaoSchemaConhecida = 2;

/// Leitura do ativo, na ordem do termômetro.
enum Leitura { positiva, mista, neutra, negativa }

enum Direcao { alta, queda, neutra }

/// Na ordem do dia: a abertura (0) vem antes do fechamento (1).
enum TipoRelatorio { abertura, fechamento }

/// Previsão das casas para o ativo (`previsaoConsenso`).
enum PrevisaoConsenso { subida, queda, estavel, dividido, semDados }

enum DirecaoPrevista { subida, queda, estavel }

/// Se o pregão confirmou a leitura da manhã (`comparacaoManha.coerente`).
enum Coerencia { sim, nao, inconclusivo }

enum TipoPrevisao { precoAlvo, analiseTecnica, projecaoResultado, comentario }

String? _chave(Object? v) => v is String ? v.trim().toLowerCase() : null;

/// O valor de [valores] cujo nome bate com [v] (sem caixa e sem `_`, então
/// `sem_dados` acha `semDados`); senão null.
T? _enumDe<T extends Enum>(List<T> valores, Object? v) {
  final c = _chave(v)?.replaceAll('_', '');
  for (final e in valores) {
    if (e.name.toLowerCase() == c) return e;
  }
  return null;
}

TipoRelatorio? tipoRelatorioDe(Object? v) => _enumDe(TipoRelatorio.values, v);

PrevisaoConsenso? previsaoConsensoDe(Object? v) =>
    _enumDe(PrevisaoConsenso.values, v);

DirecaoPrevista? direcaoPrevistaDe(Object? v) =>
    _enumDe(DirecaoPrevista.values, v);

Coerencia coerenciaDe(Object? v) => _chave(v) == 'não'
    ? Coerencia.nao
    : _enumDe(Coerencia.values, v) ?? Coerencia.inconclusivo;

TipoPrevisao tipoPrevisaoDe(Object? v) =>
    _enumDe(TipoPrevisao.values, v) ?? TipoPrevisao.comentario;

Leitura leituraDe(Object? v) => Leitura.values.firstWhere(
  (l) => l.name == _chave(v),
  orElse: () => Leitura.neutra,
);

Direcao direcaoDe(Object? v) => Direcao.values.firstWhere(
  (d) => d.name == _chave(v),
  orElse: () => Direcao.neutra,
);

String? _texto(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

int? _inteiro(Object? v) => v is int
    ? v
    : (v is num && v.isFinite && v == v.truncate() ? v.toInt() : null);

double? _numero(Object? v) => v is num && v.isFinite ? v.toDouble() : null;

/// Primeiro número de um texto: sinal opcional (também antes de `R$`),
/// dígitos com pontos e vírgula decimal opcional.
final _numeroTexto = RegExp(r'([+\-−])?\s*(?:R\$\s*)?(\d+(?:\.\d+)*(?:,\d+)?)');

/// Milhar pt-BR: `1.234`, `1.234.567,8`.
final _milharPtBr = RegExp(r'^\d{1,3}(\.\d{3})+(,\d+)?$');

/// Número JSON finito; ou o primeiro número de um texto (`'R$ 1.234,56'` ->
/// 1234.56, `'-2,3%'` com o sinal U+2212 -> -2.3, `'-R$ 10'` -> -10). Ponto
/// é milhar no padrão `1.234` ou com vírgula decimal; sem vírgula, fora dele,
/// é decimal (`'0.5'` -> 0.5). Ilegível: null.
double? valorDe(Object? v) {
  if (v is num) return _numero(v);
  final m = v is String ? _numeroTexto.firstMatch(v) : null;
  if (m == null) return null;
  final t = m[2]!;
  final x = double.tryParse(
    _milharPtBr.hasMatch(t) || t.contains(',')
        ? t.replaceAll('.', '').replaceAll(',', '.')
        : t,
  );
  return x == null || m[1] == null || m[1] == '+' ? x : -x;
}

/// Texto como veio; número com vírgula decimal e 2 casas (`38.5` -> `38,50`).
String? _textoOuNumero(Object? v) {
  final n = _numero(v);
  return n == null ? _texto(v) : precoTexto(n);
}

/// Campo de variação: texto como veio; número vira percentual com sinal
/// (`2.4` -> `+2,40%`, `-1.5` -> `-1,50%`, `0` -> `0,00%`).
String? _variacao(Object? v) {
  final n = _numero(v);
  if (n == null) return _texto(v);
  final t = precoTexto(n.abs());
  return t == '0,00' ? '0,00%' : '${n > 0 ? '+' : '-'}$t%';
}

/// Volume contra a média: texto como veio; número entre 0 e 20 (exclusivo) é
/// razão (`1.8` -> `1,8× a média`, `2` -> `2× a média`); fora disso,
/// percentual com sinal, como [_variacao].
String? _volumeVsMedia(Object? v) {
  final n = _numero(v);
  if (n == null || n <= 0 || n >= 20) return _variacao(v);
  final t = fixoPython(n, 1).replaceAll('.', ',');
  return '${t.endsWith(',0') ? t.substring(0, t.length - 2) : t}× a média';
}

/// Como [_textoOuNumero], mas inteiro ganha ponto de milhar (`12.345.678`).
String? _volume(Object? v) {
  final n = _inteiro(v);
  return n == null
      ? _textoOuNumero(v)
      : fixoPython(n.toDouble(), 0, milhar: true).replaceAll(',', '.');
}

/// Junta as partes presentes com " · "; nenhuma: null.
String? _juntar(Iterable<String?> partes) {
  final t = [
    for (final p in partes)
      if (p != null && p.trim().isNotEmpty) p,
  ].join(' · ');
  return t.isEmpty ? null : t;
}

/// Contagem do termômetro: negativo ou inválido vale 0.
int _naoNegativo(Object? v) {
  final n = _inteiro(v) ?? 0;
  return n < 0 ? 0 : n;
}

List<Object?> _lista(Object? v) => v is List ? v : const [];

Map<String, Object?>? _mapa(Object? v) =>
    v is Map ? v.cast<String, Object?>() : null;

List<String> _textos(Object? v) => [for (final e in _lista(v)) ?_texto(e)];

/// `AAAA-MM-DD` de um dia que existe no calendário; senão null.
String? _dataIso(Object? v) {
  final s = _texto(v);
  if (s == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return null;
  final d = DateTime.tryParse(s);
  return d != null && d.toIso8601String().startsWith(s) ? s : null;
}

class Fonte {
  const Fonte({required this.nome, required this.url});

  final String nome;
  final String url;

  static Fonte? deJson(Object? json) {
    final m = _mapa(json);
    final url = _texto(m?['url']);
    if (m == null || url == null) return null;
    return Fonte(nome: _texto(m['nome']) ?? url, url: url);
  }
}

List<Fonte> _fontes(Object? v) => [for (final e in _lista(v)) ?Fonte.deJson(e)];

class Indicador {
  const Indicador({
    required this.nome,
    required this.valor,
    this.variacao,
    this.direcao = Direcao.neutra,
    this.contexto,
  });

  final String nome;
  final String valor;
  final String? variacao;
  final Direcao direcao;
  final String? contexto;

  static Indicador? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return Indicador(
      nome: _texto(m['nome']) ?? '—',
      valor: _textoOuNumero(m['valor']) ?? '—',
      variacao: _variacao(m['variacao']),
      direcao: direcaoDe(m['direcao']),
      contexto: _texto(m['contexto']),
    );
  }
}

class Termometro {
  const Termometro({
    this.positiva = 0,
    this.mista = 0,
    this.neutra = 0,
    this.negativa = 0,
  });

  final int positiva;
  final int mista;
  final int neutra;
  final int negativa;

  int get total => positiva + mista + neutra + negativa;

  int de(Leitura l) => switch (l) {
    Leitura.positiva => positiva,
    Leitura.mista => mista,
    Leitura.neutra => neutra,
    Leitura.negativa => negativa,
  };

  static Termometro deJson(Map<String, Object?> m) => Termometro(
    positiva: _naoNegativo(m['positiva']),
    mista: _naoNegativo(m['mista']),
    neutra: _naoNegativo(m['neutra']),
    negativa: _naoNegativo(m['negativa']),
  );

  static Termometro contar(Iterable<Leitura> leituras) {
    final c = {for (final l in Leitura.values) l: 0};
    for (final l in leituras) {
      c[l] = c[l]! + 1;
    }
    return Termometro(
      positiva: c[Leitura.positiva]!,
      mista: c[Leitura.mista]!,
      neutra: c[Leitura.neutra]!,
      negativa: c[Leitura.negativa]!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Termometro &&
      other.positiva == positiva &&
      other.mista == mista &&
      other.neutra == neutra &&
      other.negativa == negativa;

  @override
  int get hashCode => Object.hash(positiva, mista, neutra, negativa);
}

class Preco {
  const Preco({
    this.texto,
    this.valor,
    this.moeda,
    this.data,
    this.variacao,
    this.direcao = Direcao.neutra,
    this.variacaoSemana,
    this.variacaoMes,
    this.observacao,
  });

  final String? texto;
  final double? valor;
  final String? moeda;
  final String? data;
  final String? variacao;
  final Direcao direcao;
  final String? variacaoSemana;
  final String? variacaoMes;
  final String? observacao;

  static Preco? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return Preco(
      texto: _texto(m['texto']),
      valor: _numero(m['valor']),
      moeda: _texto(m['moeda']),
      data: _texto(m['data']),
      variacao: _variacao(m['variacao']),
      direcao: direcaoDe(m['direcao']),
      variacaoSemana: _variacao(m['variacaoSemana']),
      variacaoMes: _variacao(m['variacaoMes']),
      observacao: _texto(m['observacao']),
    );
  }
}

class PrecoExterior {
  const PrecoExterior({
    this.ticker,
    this.bolsa,
    this.texto,
    this.valor,
    this.moeda,
    this.data,
    this.variacao,
    this.direcao = Direcao.neutra,
  });

  final String? ticker;
  final String? bolsa;
  final String? texto;
  final double? valor;
  final String? moeda;
  final String? data;
  final String? variacao;
  final Direcao direcao;

  static PrecoExterior? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return PrecoExterior(
      ticker: _texto(m['ticker']),
      bolsa: _texto(m['bolsa']),
      texto: _texto(m['texto']),
      valor: _numero(m['valor']),
      moeda: _texto(m['moeda']),
      data: _texto(m['data']),
      variacao: _variacao(m['variacao']),
      direcao: direcaoDe(m['direcao']),
    );
  }
}

/// Texto normalizado (minúsculas, sem espaços nas pontas); vazio vira null.
String? _normalizado(Object? v) {
  final t = _chave(v);
  return t == null || t.isEmpty ? null : t;
}

/// Acima disso o número é lixo, não um placar.
const _maxPlacar = 1000000;

/// Contagem de placar: inteiro de 0 a [_maxPlacar]; senão null.
int? _contagem(Object? v) {
  final n = _inteiro(v);
  return n == null || n < 0 || n > _maxPlacar ? null : n;
}

/// Votos das casas: compra, neutra e venda.
class Placar {
  const Placar({
    required this.compra,
    required this.neutra,
    required this.venda,
  });

  final int compra;
  final int neutra;
  final int venda;

  int get total => compra + neutra + venda;

  /// Só aceita mapa com as três chaves inteiras >= 0; senão null.
  static Placar? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final c = _contagem(m['compra']);
    final n = _contagem(m['neutra']);
    final v = _contagem(m['venda']);
    if (c == null || n == null || v == null) return null;
    return Placar(compra: c, neutra: n, venda: v);
  }

  @override
  bool operator ==(Object other) =>
      other is Placar &&
      other.compra == compra &&
      other.neutra == neutra &&
      other.venda == venda;

  @override
  int get hashCode => Object.hash(compra, neutra, venda);
}

/// Previsões das casas: subida, queda e estável.
class PlacarPrevisoes {
  const PlacarPrevisoes({
    required this.subida,
    required this.queda,
    required this.estavel,
  });

  final int subida;
  final int queda;
  final int estavel;

  int get total => subida + queda + estavel;

  /// Mesma regra do [Placar]: as três chaves inteiras, de 0 a 1.000.000.
  static PlacarPrevisoes? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final s = _contagem(m['subida']);
    final q = _contagem(m['queda']);
    final e = _contagem(m['estavel']);
    if (s == null || q == null || e == null) return null;
    return PlacarPrevisoes(subida: s, queda: q, estavel: e);
  }
}

/// Uma previsão de terceiros (preço-alvo, análise técnica…).
class PrevisaoAnalista {
  const PrevisaoAnalista({
    this.fonte,
    this.tipo = TipoPrevisao.comentario,
    this.direcao,
    this.horizonte,
    this.niveis,
    this.texto,
    this.data,
    this.url,
  });

  final String? fonte;
  final TipoPrevisao tipo;
  final DirecaoPrevista? direcao;
  final String? horizonte;

  /// Níveis de preço; lista no JSON vira os itens unidos por " · ".
  final String? niveis;
  final String? texto;
  final String? data;

  /// Como veio; quem filtra `http`/`https` é a tela.
  final String? url;

  static PrevisaoAnalista? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final n = m['niveis'];
    return PrevisaoAnalista(
      fonte: _texto(m['fonte']),
      tipo: tipoPrevisaoDe(m['tipo']),
      direcao: direcaoPrevistaDe(m['direcao']),
      horizonte: _texto(m['horizonte']),
      niveis: n is List
          ? _juntar([for (final e in n) _textoOuNumero(e)])
          : _textoOuNumero(n),
      texto: _texto(m['texto']),
      data: _texto(m['data']),
      url: _texto(m['url']),
    );
  }
}

class ItemEspecialista {
  const ItemEspecialista({
    this.casa,
    this.analista,
    this.recomendacao,
    this.classificacao,
    this.precoAlvo,
    this.potencial,
    this.data,
    this.url,
    this.precoAlvoValor,
    this.moedaAlvo,
    this.prazoAlvo,
    this.motivo,
    this.fraseGuia,
    this.direcaoEsperada,
  });

  final String? casa;
  final String? analista;
  final String? recomendacao;

  /// Texto cru normalizado: `compra`, `neutra`, `venda`, `sem_classificacao`…
  final String? classificacao;
  final String? precoAlvo;
  final String? potencial;
  final String? data;
  final String? url;

  /// Alvo como número (só número JSON; texto vira null).
  final double? precoAlvoValor;
  final String? moedaAlvo;
  final String? prazoAlvo;
  final String? motivo;
  final String? fraseGuia;
  final DirecaoPrevista? direcaoEsperada;

  static ItemEspecialista? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return ItemEspecialista(
      casa: _texto(m['casa']),
      analista: _texto(m['analista']),
      recomendacao: _texto(m['recomendacao']),
      classificacao: _normalizado(m['classificacao']),
      precoAlvo: _texto(m['precoAlvo']),
      potencial: _variacao(m['potencial']),
      data: _texto(m['data']),
      url: _texto(m['url']),
      precoAlvoValor: _numero(m['precoAlvoValor']),
      moedaAlvo: _texto(m['moedaAlvo']),
      prazoAlvo: _texto(m['prazoAlvo']),
      motivo: _texto(m['motivo']),
      fraseGuia: _texto(m['fraseGuia']),
      direcaoEsperada: direcaoPrevistaDe(m['direcaoEsperada']),
    );
  }
}

class Especialistas {
  const Especialistas({
    this.resumo,
    this.consenso,
    this.consensoTexto,
    this.placar,
    this.fontePlacar,
    this.itens = const [],
    this.precoReferencia,
    this.alvoMedio,
    this.alvoMin,
    this.alvoMax,
    this.potencialMedio,
    this.precoReferenciaValor,
    this.alvoMedioValor,
    this.alvoMinValor,
    this.alvoMaxValor,
    this.previsaoConsenso,
    this.previsaoTexto,
    this.placarPrevisoes,
    this.guiaLeigo,
    this.mudancasRecentes = const [],
    this.previsoes = const [],
  });

  final String? resumo;

  /// Texto cru normalizado; a conversão para o enum fica em `destaques.dart`.
  final String? consenso;
  final String? consensoTexto;
  final Placar? placar;
  final String? fontePlacar;
  final List<ItemEspecialista> itens;

  /// Textos prontos do JSON (ex.: "R$ 56,90 em 26/11", "+18,9%"); número
  /// vira texto com vírgula e 2 casas.
  final String? precoReferencia;
  final String? alvoMedio;
  final String? alvoMin;
  final String? alvoMax;
  final String? potencialMedio;

  /// Os mesmos campos como número ([valorDe] do valor cru).
  final double? precoReferenciaValor;
  final double? alvoMedioValor;
  final double? alvoMinValor;
  final double? alvoMaxValor;
  final PrevisaoConsenso? previsaoConsenso;
  final String? previsaoTexto;
  final PlacarPrevisoes? placarPrevisoes;
  final String? guiaLeigo;
  final List<String> mudancasRecentes;
  final List<PrevisaoAnalista> previsoes;

  /// Algum dado das casas (consenso, placar ou itens).
  bool get temDados => consenso != null || placar != null || itens.isNotEmpty;

  static Especialistas deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return const Especialistas();
    return Especialistas(
      resumo: _texto(m['resumo']),
      consenso: _normalizado(m['consenso']),
      consensoTexto: _texto(m['consensoTexto']),
      placar: Placar.deJson(m['placar']),
      fontePlacar: _texto(m['fontePlacar']),
      itens: [for (final e in _lista(m['itens'])) ?ItemEspecialista.deJson(e)],
      precoReferencia: _textoOuNumero(m['precoReferencia']),
      alvoMedio: _textoOuNumero(m['alvoMedio']),
      alvoMin: _textoOuNumero(m['alvoMin']),
      alvoMax: _textoOuNumero(m['alvoMax']),
      potencialMedio: _variacao(m['potencialMedio']),
      precoReferenciaValor: valorDe(m['precoReferencia']),
      alvoMedioValor: valorDe(m['alvoMedio']),
      alvoMinValor: valorDe(m['alvoMin']),
      alvoMaxValor: valorDe(m['alvoMax']),
      previsaoConsenso: previsaoConsensoDe(m['previsaoConsenso']),
      previsaoTexto: _texto(m['previsaoTexto']),
      placarPrevisoes: PlacarPrevisoes.deJson(m['placarPrevisoes']),
      guiaLeigo: _texto(m['guiaLeigo']),
      mudancasRecentes: _textos(m['mudancasRecentes']),
      previsoes: [
        for (final e in _lista(m['previsoes'])) ?PrevisaoAnalista.deJson(e),
      ],
    );
  }
}

/// Pregão do dia (só no fechamento).
class Pregao {
  const Pregao({
    this.fechamento,
    this.variacao,
    this.direcao = Direcao.neutra,
    this.minima,
    this.maxima,
    this.volume,
    this.volumeVsMedia,
    this.motivo,
  });

  final String? fechamento;
  final String? variacao;
  final Direcao direcao;
  final String? minima;
  final String? maxima;
  final String? volume;
  final String? volumeVsMedia;
  final String? motivo;

  /// Nenhum texto para mostrar (a direção sozinha não conta).
  bool get vazio => [
    fechamento,
    variacao,
    minima,
    maxima,
    volume,
    volumeVsMedia,
    motivo,
  ].every((t) => t == null);

  static Pregao? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return Pregao(
      fechamento: _textoOuNumero(m['fechamento']),
      variacao: _variacao(m['variacao']),
      direcao: direcaoDe(m['direcao']),
      minima: _textoOuNumero(m['minima']),
      maxima: _textoOuNumero(m['maxima']),
      volume: _volume(m['volume']),
      volumeVsMedia: _volumeVsMedia(m['volumeVsMedia']),
      motivo: _texto(m['motivo']),
    );
  }
}

/// A leitura da manhã contra o pregão (só no fechamento).
class ComparacaoManha {
  const ComparacaoManha({
    this.leituraManha,
    this.consensoManha,
    this.variacaoDia,
    this.coerente = Coerencia.inconclusivo,
    this.explicacao,
  });

  /// Null quando ausente ou desconhecida (não cai em neutra).
  final Leitura? leituraManha;

  /// Texto cru normalizado, como [Especialistas.consenso].
  final String? consensoManha;
  final String? variacaoDia;
  final Coerencia coerente;
  final String? explicacao;

  static ComparacaoManha? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return ComparacaoManha(
      leituraManha: _enumDe(Leitura.values, m['leituraManha']),
      consensoManha: _normalizado(m['consensoManha']),
      variacaoDia: _variacao(m['variacaoDia']),
      coerente: coerenciaDe(m['coerente']),
      explicacao: _texto(m['explicacao']),
    );
  }
}

/// Item texto como veio; item mapa vira "data · horário · evento".
List<String> _eventos(Object? v) => [
  for (final e in _lista(v))
    ?switch (e) {
      String() => _texto(e),
      Map() => _juntar([
        _texto(e['data']),
        _texto(e['horario']),
        _texto(e['evento']),
      ]),
      _ => null,
    },
];

class AtivoRelatorio {
  const AtivoRelatorio({
    this.posicao,
    required this.ticker,
    this.empresa,
    this.descricao,
    this.tipoAtivo,
    this.leitura = Leitura.neutra,
    this.explicacao,
    this.dono,
    this.preco,
    this.precoExterior,
    this.pregao,
    this.comparacaoManha,
    this.noticias,
    this.especialistas = const Especialistas(),
    this.riscos,
    this.proximosEventos = const [],
    this.fontes = const [],
  });

  final int? posicao;
  final String ticker;
  final String? empresa;
  final String? descricao;
  final String? tipoAtivo;
  final Leitura leitura;
  final String? explicacao;
  final String? dono;
  final Preco? preco;
  final PrecoExterior? precoExterior;
  final Pregao? pregao;
  final ComparacaoManha? comparacaoManha;
  final String? noticias;
  final Especialistas especialistas;
  final String? riscos;
  final List<String> proximosEventos;
  final List<Fonte> fontes;

  static AtivoRelatorio? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return AtivoRelatorio(
      posicao: _inteiro(m['posicao']),
      ticker: _texto(m['ticker']) ?? '—',
      empresa: _texto(m['empresa']),
      descricao: _texto(m['descricao']),
      tipoAtivo: _texto(m['tipoAtivo']),
      leitura: leituraDe(m['leitura']),
      explicacao: _texto(m['explicacao']),
      dono: _texto(m['dono']),
      preco: Preco.deJson(m['preco']),
      precoExterior: PrecoExterior.deJson(m['precoExterior']),
      pregao: Pregao.deJson(m['pregao']),
      comparacaoManha: ComparacaoManha.deJson(m['comparacaoManha']),
      noticias: _texto(m['noticias']),
      especialistas: Especialistas.deJson(m['especialistas']),
      riscos: _texto(m['riscos']),
      proximosEventos: _eventos(m['proximosEventos']),
      fontes: _fontes(m['fontes']),
    );
  }
}

class EducacaoRisco {
  const EducacaoRisco({this.titulo, this.formula, this.exemplo, this.alerta});

  final String? titulo;
  final String? formula;
  final String? exemplo;
  final String? alerta;

  static EducacaoRisco? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return EducacaoRisco(
      titulo: _texto(m['titulo']),
      formula: _texto(m['formula']),
      exemplo: _texto(m['exemplo']),
      alerta: _texto(m['alerta']),
    );
  }
}

class OrigemAtivos {
  const OrigemAtivos({this.planilha, this.aba, this.quantidade});

  final String? planilha;
  final String? aba;
  final int? quantidade;

  static OrigemAtivos? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return OrigemAtivos(
      planilha: _texto(m['planilha']),
      aba: _texto(m['aba']),
      quantidade: _inteiro(m['quantidade']),
    );
  }
}

/// Linha da agenda (de hoje na abertura; do próximo pregão no fechamento).
class EventoAgenda {
  const EventoAgenda({this.horario, this.evento, this.ativos = const []});

  final String? horario;
  final String? evento;
  final List<String> ativos;

  /// Sem horário e sem evento: null.
  static EventoAgenda? deJson(Object? json) {
    final m = _mapa(json);
    final horario = _texto(m?['horario']);
    final evento = _texto(m?['evento']);
    if (m == null || (horario == null && evento == null)) return null;
    return EventoAgenda(
      horario: horario,
      evento: evento,
      ativos: _textos(m['ativos']),
    );
  }
}

class TermoGlossario {
  const TermoGlossario({required this.termo, this.explicacao});

  final String termo;
  final String? explicacao;

  /// Sem termo: null.
  static TermoGlossario? deJson(Object? json) {
    final m = _mapa(json);
    final termo = _texto(m?['termo']);
    if (m == null || termo == null) return null;
    return TermoGlossario(termo: termo, explicacao: _texto(m['explicacao']));
  }
}

/// Tickers por consenso das casas (chave JSON `sem_dados`).
class PainelEspecialistas {
  const PainelEspecialistas({
    this.compra = const [],
    this.neutra = const [],
    this.venda = const [],
    this.dividido = const [],
    this.semDados = const [],
  });

  final List<String> compra;
  final List<String> neutra;
  final List<String> venda;
  final List<String> dividido;
  final List<String> semDados;

  bool get vazio =>
      [compra, neutra, venda, dividido, semDados].every((l) => l.isEmpty);

  static PainelEspecialistas? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return PainelEspecialistas(
      compra: _textos(m['compra']),
      neutra: _textos(m['neutra']),
      venda: _textos(m['venda']),
      dividido: _textos(m['dividido']),
      semDados: _textos(m['sem_dados']),
    );
  }
}

/// Tickers por previsão das casas (chave JSON `sem_dados`).
class PainelPrevisoes {
  const PainelPrevisoes({
    this.subida = const [],
    this.queda = const [],
    this.estavel = const [],
    this.dividido = const [],
    this.semDados = const [],
  });

  final List<String> subida;
  final List<String> queda;
  final List<String> estavel;
  final List<String> dividido;
  final List<String> semDados;

  bool get vazio =>
      [subida, queda, estavel, dividido, semDados].every((l) => l.isEmpty);

  static PainelPrevisoes? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return PainelPrevisoes(
      subida: _textos(m['subida']),
      queda: _textos(m['queda']),
      estavel: _textos(m['estavel']),
      dividido: _textos(m['dividido']),
      semDados: _textos(m['sem_dados']),
    );
  }
}

/// Ticker com a variação do dia (placar do Radar e Ibovespa).
class VariacaoTicker {
  const VariacaoTicker({
    required this.ticker,
    this.variacao,
    this.percentual,
    this.direcao = Direcao.neutra,
  });

  final String ticker;
  final String? variacao;

  /// A variação como número ([valorDe]).
  final double? percentual;
  final Direcao direcao;

  /// A direção do JSON quando reconhecida; senão pelo sinal de [percentual].
  /// Sem ticker: null.
  static VariacaoTicker? deJson(Object? json) {
    final m = _mapa(json);
    final ticker = _texto(m?['ticker']);
    if (m == null || ticker == null) return null;
    final p = valorDe(m['variacao']);
    return VariacaoTicker(
      ticker: ticker,
      variacao: _variacao(m['variacao']),
      percentual: p,
      direcao:
          _enumDe(Direcao.values, m['direcao']) ??
          (p == null || p == 0
              ? Direcao.neutra
              : (p > 0 ? Direcao.alta : Direcao.queda)),
    );
  }
}

List<VariacaoTicker> _variacoes(Object? v) => [
  for (final e in _lista(v)) ?VariacaoTicker.deJson(e),
];

/// Destaques do fechamento, na ordem do JSON.
class DestaquesFechamento {
  const DestaquesFechamento({
    this.maioresAltasIbovespa = const [],
    this.maioresBaixasIbovespa = const [],
    this.placarRadar = const [],
    this.aposFechamento = const [],
  });

  final List<VariacaoTicker> maioresAltasIbovespa;
  final List<VariacaoTicker> maioresBaixasIbovespa;

  /// Da maior alta à maior queda.
  final List<VariacaoTicker> placarRadar;
  final List<String> aposFechamento;

  bool get vazio =>
      maioresAltasIbovespa.isEmpty &&
      maioresBaixasIbovespa.isEmpty &&
      placarRadar.isEmpty &&
      aposFechamento.isEmpty;

  static DestaquesFechamento? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return DestaquesFechamento(
      maioresAltasIbovespa: _variacoes(m['maioresAltasIbovespa']),
      maioresBaixasIbovespa: _variacoes(m['maioresBaixasIbovespa']),
      placarRadar: _variacoes(m['placarRadar']),
      aposFechamento: _textos(m['aposFechamento']),
    );
  }
}

class Relatorio {
  const Relatorio({
    required this.schemaVersion,
    this.tipo = TipoRelatorio.abertura,
    required this.data,
    this.dataExtenso,
    this.geradoEm,
    this.titulo,
    this.origemAtivos,
    this.avisosTopo = const [],
    this.alertas = const [],
    this.indicadores = const [],
    this.resumo,
    required this.termometro,
    required this.termometroDoJson,
    this.painelEspecialistas,
    this.painelPrevisoes,
    this.destaques,
    this.agenda = const [],
    this.ativos = const [],
    this.glossario = const [],
    this.educacaoRisco,
    this.aviso,
    this.fontesCenario = const [],
  });

  final int schemaVersion;
  final TipoRelatorio tipo;
  final String data;
  final String? dataExtenso;
  final String? geradoEm;
  final String? titulo;
  final OrigemAtivos? origemAtivos;
  final List<String> avisosTopo;
  final List<String> alertas;
  final List<Indicador> indicadores;
  final String? resumo;

  /// O do JSON quando existe; senão, a contagem pelos ativos.
  final Termometro termometro;
  final bool termometroDoJson;
  final PainelEspecialistas? painelEspecialistas;
  final PainelPrevisoes? painelPrevisoes;

  /// Null na abertura.
  final DestaquesFechamento? destaques;
  final List<EventoAgenda> agenda;
  final List<AtivoRelatorio> ativos;
  final List<TermoGlossario> glossario;
  final EducacaoRisco? educacaoRisco;
  final String? aviso;
  final List<Fonte> fontesCenario;

  /// Schema mais novo que o conhecido: renderiza mesmo assim, com aviso.
  bool get versaoNova => schemaVersion > versaoSchemaConhecida;

  Termometro get contagemAtivos =>
      Termometro.contar(ativos.map((a) => a.leitura));

  bool get termometroDiverge =>
      termometroDoJson && termometro != contagemAtivos;

  /// [json] precisa ser um objeto; o resto é tolerante. [dataDoArquivo]
  /// (`AAAA-MM-DD`, do nome do arquivo) vale quando `data` falta ou é inválida;
  /// [tipoDoArquivo], quando `tipo` falta ou é desconhecido (sem os dois,
  /// abertura).
  static Relatorio deJson(
    Object? json, {
    String? dataDoArquivo,
    TipoRelatorio? tipoDoArquivo,
  }) {
    final m = _mapa(json);
    if (m == null) {
      throw const FormatException('Relatório: o JSON não é um objeto');
    }
    // Sem posição vai para o fim, na ordem original (ordenação estável).
    final ativos = ordenadoCom(
      [for (final e in _lista(m['ativos'])) ?AtivoRelatorio.deJson(e)],
      (a, b) {
        final pa = a.posicao, pb = b.posicao;
        if (pa == null || pb == null) {
          return pa == pb ? 0 : (pa == null ? 1 : -1);
        }
        return pa.compareTo(pb);
      },
    );
    var tj = _mapa(m['termometro']);
    // Sem nenhuma das quatro chaves numéricas, vale como ausente.
    if (tj != null &&
        !Leitura.values.any((l) => _inteiro(tj![l.name]) != null)) {
      tj = null;
    }
    return Relatorio(
      schemaVersion: _inteiro(m['schemaVersion']) ?? 1,
      tipo:
          tipoRelatorioDe(m['tipo']) ?? tipoDoArquivo ?? TipoRelatorio.abertura,
      data: _dataIso(m['data']) ?? dataDoArquivo ?? '',
      dataExtenso: _texto(m['dataExtenso']),
      geradoEm: _texto(m['geradoEm']),
      titulo: _texto(m['titulo']),
      origemAtivos: OrigemAtivos.deJson(m['origemAtivos']),
      avisosTopo: _textos(m['avisosTopo']),
      alertas: _textos(m['alertas']),
      indicadores: [
        for (final e in _lista(m['indicadores'])) ?Indicador.deJson(e),
      ],
      resumo: _texto(m['resumo']),
      termometro: tj != null
          ? Termometro.deJson(tj)
          : Termometro.contar(ativos.map((a) => a.leitura)),
      termometroDoJson: tj != null,
      painelEspecialistas: PainelEspecialistas.deJson(m['painelEspecialistas']),
      painelPrevisoes: PainelPrevisoes.deJson(m['painelPrevisoes']),
      destaques: DestaquesFechamento.deJson(m['destaques']),
      agenda: [for (final e in _lista(m['agenda'])) ?EventoAgenda.deJson(e)],
      ativos: ativos,
      glossario: [
        for (final e in _lista(m['glossario'])) ?TermoGlossario.deJson(e),
      ],
      educacaoRisco: EducacaoRisco.deJson(m['educacaoRisco']),
      aviso: _texto(m['aviso']),
      fontesCenario: _fontes(m['fontesCenario']),
    );
  }
}
