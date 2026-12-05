// Modelo tolerante dos relatórios (abertura e fechamento, schema 1 a 3; JSON
// gerado por uma automação externa). Campo ausente ou de tipo errado vira
// null ou lista vazia; enum desconhecido vira o valor neutro (ou null, quando
// o campo é opcional); campos extras são ignorados.

import '../compat/numeros.dart';
import '../compat/ordenacao.dart';
import '../formatacao.dart';

/// Maior `schemaVersion` que o app conhece; acima disso, aviso discreto.
const int versaoSchemaConhecida = 3;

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

/// Tendência das médias móveis (`indicadores.tendenciaMedias`).
enum TendenciaMedias { alta, baixa, lateral }

/// Tipo de um nível citado por analista (`niveisAnalistas[].tipo`).
enum TipoNivel { suporte, resistencia, alvoTecnico, stopCitado, outro }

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

/// `alta`, `baixa` ou `lateral` (sem caixa); outro valor: null.
TendenciaMedias? tendenciaDe(Object? v) => _enumDe(TendenciaMedias.values, v);

/// `suporte`, `resistencia`, `alvo_tecnico`, `stop_citado` ou `outro` (sem
/// caixa, sem `_` e sem acento); desconhecido ou null: `outro`.
TipoNivel tipoNivelDe(Object? v) =>
    _enumDe(TipoNivel.values, v is String ? v.replaceAll('ê', 'e') : v) ??
    TipoNivel.outro;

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

/// Texto que é só um número (sinal e `%` opcionais).
final _soNumero = RegExp(r'^[+\-−]?\d+(?:[.,]\d+)?\s*%?$');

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
    this.preMercado,
  });

  final String? ticker;
  final String? bolsa;
  final String? texto;
  final double? valor;
  final String? moeda;
  final String? data;
  final String? variacao;
  final Direcao direcao;

  /// Pré-mercado (abertura) ou after-hours (fechamento) nos EUA, em texto.
  final String? preMercado;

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
      preMercado: _textoOuNumero(m['preMercado']),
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
    this.pivosManha,
  });

  /// Null quando ausente ou desconhecida (não cai em neutra).
  final Leitura? leituraManha;

  /// Texto cru normalizado, como [Especialistas.consenso].
  final String? consensoManha;
  final String? variacaoDia;
  final Coerencia coerente;
  final String? explicacao;

  /// Como o preço se comportou frente aos pivôs da manhã (texto).
  final String? pivosManha;

  static ComparacaoManha? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    return ComparacaoManha(
      leituraManha: _enumDe(Leitura.values, m['leituraManha']),
      consensoManha: _normalizado(m['consensoManha']),
      variacaoDia: _variacao(m['variacaoDia']),
      coerente: coerenciaDe(m['coerente']),
      explicacao: _texto(m['explicacao']),
      pivosManha: _texto(m['pivosManha']),
    );
  }
}

// ---------------------------------------------------------------------------
// Schema 3: trading por ativo e Radar de trading.

/// Valor numérico que a tela mostra como [texto] e que as funções puras
/// (régua, ordenação, selos) leem como [valor]. Os construtores nomeados
/// devolvem null quando não há texto nem número.
class Medida {
  const Medida({this.texto, this.valor, this.deTexto = false});

  final String? texto;
  final double? valor;

  /// O [valor] foi lido de um texto do JSON, não de um número.
  final bool deTexto;

  static Medida? _de(String? texto, double? valor, Object? origem) =>
      texto == null && valor == null
      ? null
      : Medida(texto: texto, valor: valor, deTexto: origem is String);

  /// `38.5` -> `38,50`; texto como veio.
  static Medida? preco(Object? v) => _de(_textoOuNumero(v), valorDe(v), v);

  /// Com sinal: `2.4` -> `+2,40%`; texto como veio.
  static Medida? percentual(Object? v) => _de(_variacao(v), valorDe(v), v);

  /// Sem sinal: `4.2` -> `4,20%`; texto como veio.
  static Medida? amplitude(Object? v) {
    final n = _numero(v);
    return _de(
      n == null ? _texto(v) : '${precoTexto(n.abs())}%',
      valorDe(v),
      v,
    );
  }

  /// Inteiro com milhar: `12345678` -> `12.345.678`; texto como veio.
  static Medida? volume(Object? v) => _de(_volume(v), valorDe(v), v);

  /// Razão contra a média: `2.1` -> `2,1× a média`. O valor é a razão (entre
  /// 0 e 20, de número ou de texto sem `%`); percentual ou fora da faixa:
  /// null, e o texto vira percentual (`"25"` e `25` dão o mesmo).
  static Medida? razao(Object? v) {
    // Texto que é só o número vale como o número.
    final x = v is String && _soNumero.hasMatch(v.trim()) ? valorDe(v) : v;
    // Texto com `%` não dá razão; o primeiro número de um texto passa pela
    // mesma faixa do número (`média de 20 dias: 1,8x` não vira 20).
    final n = x is num
        ? _numero(x)
        : (x is String && !x.contains('%') ? valorDe(x) : null);
    final double? valor = n != null && n > 0 && n < 20 ? n : null;
    return _de(_volumeVsMedia(x), valor, v);
  }
}

/// Último pregão do ativo (`trading.ultimoPregao`).
class UltimoPregao {
  const UltimoPregao({
    this.data,
    this.abertura,
    this.maxima,
    this.minima,
    this.fechamento,
    this.variacao,
    this.amplitude,
    this.gapAbertura,
  });

  final String? data;
  final Medida? abertura;
  final Medida? maxima;
  final Medida? minima;
  final Medida? fechamento;
  final Medida? variacao;
  final Medida? amplitude;
  final Medida? gapAbertura;

  bool get vazio => [
    data,
    abertura,
    maxima,
    minima,
    fechamento,
    variacao,
    amplitude,
    gapAbertura,
  ].every((e) => e == null);

  static UltimoPregao? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final u = UltimoPregao(
      data: _texto(m['data']),
      abertura: Medida.preco(m['abertura']),
      maxima: Medida.preco(m['maxima']),
      minima: Medida.preco(m['minima']),
      fechamento: Medida.preco(m['fechamento']),
      variacao: Medida.percentual(m['variacao']),
      amplitude: Medida.amplitude(m['amplitude']),
      gapAbertura: Medida.percentual(m['gapAbertura']),
    );
    return u.vazio ? null : u;
  }
}

/// Variações por período (`trading.variacoes`).
class VariacoesTrading {
  const VariacoesTrading({this.dia, this.semana, this.mes, this.ano});

  final Medida? dia;
  final Medida? semana;
  final Medida? mes;
  final Medida? ano;

  bool get vazio => [dia, semana, mes, ano].every((e) => e == null);

  static VariacoesTrading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final v = VariacoesTrading(
      dia: Medida.percentual(m['dia']),
      semana: Medida.percentual(m['semana']),
      mes: Medida.percentual(m['mes']),
      ano: Medida.percentual(m['ano']),
    );
    return v.vazio ? null : v;
  }
}

/// Volume negociado (`trading.volume`).
class VolumeTrading {
  const VolumeTrading({this.dia, this.media20, this.relacao});

  final Medida? dia;
  final Medida? media20;

  /// Razão contra a média de 20 dias.
  final Medida? relacao;

  bool get vazio => [dia, media20, relacao].every((e) => e == null);

  static VolumeTrading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final v = VolumeTrading(
      dia: Medida.volume(m['dia']),
      media20: Medida.volume(m['media20']),
      relacao: Medida.razao(m['relacao']),
    );
    return v.vazio ? null : v;
  }
}

/// Volatilidade (`trading.volatilidade`).
class Volatilidade {
  const Volatilidade({this.atr14, this.atrPercentual, this.texto});

  final Medida? atr14;
  final Medida? atrPercentual;
  final String? texto;

  bool get vazio => [atr14, atrPercentual, texto].every((e) => e == null);

  static Volatilidade? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final v = Volatilidade(
      atr14: Medida.preco(m['atr14']),
      atrPercentual: Medida.amplitude(m['atrPercentual']),
      texto: _texto(m['texto']),
    );
    return v.vazio ? null : v;
  }
}

/// IFR de 0 a 100: número JSON ou texto que é só o número (com `%` opcional);
/// outro texto ou valor fora da faixa: null.
double? _ifr(Object? v) {
  final n = v is String && !_soNumero.hasMatch(v.trim()) ? null : valorDe(v);
  return n != null && n >= 0 && n <= 100 ? n : null;
}

/// IFR, médias e faixa de 52 semanas (`trading.indicadores`).
class IndicadoresTrading {
  const IndicadoresTrading({
    this.ifr14,
    this.ifrLeitura,
    this.mm9,
    this.mm21,
    this.mm200,
    this.precoVsMedias,
    this.tendenciaMedias,
    this.maxima52s,
    this.minima52s,
    this.distanciaMax52s,
    this.distanciaMin52s,
    this.fonte,
    this.dataReferencia,
  });

  final double? ifr14;
  final String? ifrLeitura;
  final Medida? mm9;
  final Medida? mm21;
  final Medida? mm200;
  final String? precoVsMedias;
  final TendenciaMedias? tendenciaMedias;
  final Medida? maxima52s;
  final Medida? minima52s;
  final Medida? distanciaMax52s;
  final Medida? distanciaMin52s;
  final String? fonte;
  final String? dataReferencia;

  bool get vazio => [
    ifr14,
    ifrLeitura,
    mm9,
    mm21,
    mm200,
    precoVsMedias,
    tendenciaMedias,
    maxima52s,
    minima52s,
    distanciaMax52s,
    distanciaMin52s,
    fonte,
    dataReferencia,
  ].every((e) => e == null);

  static IndicadoresTrading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final raw = m['precoVsMedias'];
    final i = IndicadoresTrading(
      ifr14: _ifr(m['ifr14']),
      ifrLeitura: _texto(m['ifrLeitura']),
      mm9: Medida.preco(m['mm9']),
      mm21: Medida.preco(m['mm21']),
      mm200: Medida.preco(m['mm200']),
      precoVsMedias: raw is List ? _juntar(_textos(raw)) : _texto(raw),
      tendenciaMedias: tendenciaDe(m['tendenciaMedias']),
      maxima52s: Medida.preco(m['maxima52s']),
      minima52s: Medida.preco(m['minima52s']),
      distanciaMax52s: Medida.percentual(m['distanciaMax52s']),
      distanciaMin52s: Medida.percentual(m['distanciaMin52s']),
      fonte: _texto(m['fonte']),
      dataReferencia: _texto(m['dataReferencia']),
    );
    return i.vazio ? null : i;
  }
}

/// Pivôs clássicos (`trading.pivos`).
class PivosTrading {
  const PivosTrading({this.base, this.pivo, this.r1, this.r2, this.s1, this.s2});

  /// Descrição da base do cálculo (texto ou número).
  final String? base;
  final Medida? pivo;
  final Medida? r1;
  final Medida? r2;
  final Medida? s1;
  final Medida? s2;

  /// Nenhum nível (só a base não basta).
  bool get vazio => [pivo, r1, r2, s1, s2].every((e) => e == null);

  static PivosTrading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final p = PivosTrading(
      base: _textoOuNumero(m['base']),
      pivo: Medida.preco(m['pivo']),
      r1: Medida.preco(m['r1']),
      r2: Medida.preco(m['r2']),
      s1: Medida.preco(m['s1']),
      s2: Medida.preco(m['s2']),
    );
    return p.vazio ? null : p;
  }
}

/// Nível de preço citado por um analista (`trading.niveisAnalistas`).
class NivelAnalista {
  const NivelAnalista({
    this.fonte,
    this.tipo = TipoNivel.outro,
    this.valor,
    this.texto,
    this.data,
    this.url,
  });

  final String? fonte;
  final TipoNivel tipo;

  /// Null quando o nível veio só em texto.
  final Medida? valor;
  final String? texto;
  final String? data;

  /// Como veio; quem desenha filtra com `linkSeguro`.
  final String? url;

  static NivelAnalista? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final n = NivelAnalista(
      fonte: _texto(m['fonte']),
      tipo: tipoNivelDe(m['tipo']),
      valor: Medida.preco(m['valor']),
      texto: _texto(m['texto']),
      data: _texto(m['data']),
      url: _texto(m['url']),
    );
    final vazio =
        [n.fonte, n.valor, n.texto, n.data, n.url].every((e) => e == null) &&
        _texto(m['tipo']) == null;
    return vazio ? null : n;
  }
}

/// Resumo técnico de terceiros (`trading.resumoTecnicoTerceiros`).
class ResumoTecnico {
  const ResumoTecnico({this.fonte, this.prazo, this.resumo, this.url});

  final String? fonte;
  final String? prazo;
  final String? resumo;
  final String? url;

  static ResumoTecnico? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final r = ResumoTecnico(
      fonte: _texto(m['fonte']),
      prazo: _texto(m['prazo']),
      resumo: _texto(m['resumo']),
      url: _texto(m['url']),
    );
    return [r.fonte, r.prazo, r.resumo, r.url].every((e) => e == null)
        ? null
        : r;
  }
}

/// Código do alerta: inteiro, inteiro-decimal (`3.0`) ou texto numérico
/// (`"3"`), maior que 0; ausente ou ilegível: 0.
int _codigoAlerta(Object? v) {
  final n = v is String
      ? (int.tryParse(v.trim()) ?? _inteiro(double.tryParse(v.trim())))
      : _inteiro(v);
  return n == null || n < 1 ? 0 : n;
}

/// Alerta do ativo (`trading.alertas`). Código 0: ausente ou ilegível.
class AlertaTrading {
  const AlertaTrading({required this.codigo, required this.texto});

  final int codigo;
  final String texto;

  /// Sem texto e sem código válido: null (com código e sem texto, texto
  /// vazio).
  static AlertaTrading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final codigo = _codigoAlerta(m['codigo']);
    final texto = _texto(m['texto']);
    if (texto == null && codigo == 0) return null;
    return AlertaTrading(codigo: codigo, texto: texto ?? '');
  }
}

/// Catalisador de curto prazo (`trading.catalisadoresCurtoPrazo`).
class CatalisadorCurto {
  const CatalisadorCurto({this.data, this.evento});

  final String? data;
  final String? evento;

  static CatalisadorCurto? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final c = CatalisadorCurto(
      data: _texto(m['data']),
      evento: _texto(m['evento']),
    );
    return c.data == null && c.evento == null ? null : c;
  }
}

/// Dados de operação de curto prazo de um ativo (schema 3).
class Trading {
  const Trading({
    this.resumoTrader,
    this.liquidez,
    this.ultimoPregao,
    this.variacoes,
    this.volume,
    this.volatilidade,
    this.indicadores,
    this.pivos,
    this.niveisAnalistas = const [],
    this.resumoTecnicoTerceiros = const [],
    this.alertas = const [],
    this.catalisadoresCurtoPrazo = const [],
  });

  final String? resumoTrader;
  final String? liquidez;
  final UltimoPregao? ultimoPregao;
  final VariacoesTrading? variacoes;
  final VolumeTrading? volume;
  final Volatilidade? volatilidade;
  final IndicadoresTrading? indicadores;
  final PivosTrading? pivos;
  final List<NivelAnalista> niveisAnalistas;
  final List<ResumoTecnico> resumoTecnicoTerceiros;
  final List<AlertaTrading> alertas;
  final List<CatalisadorCurto> catalisadoresCurtoPrazo;

  bool get vazio =>
      resumoTrader == null &&
      liquidez == null &&
      ultimoPregao == null &&
      variacoes == null &&
      volume == null &&
      volatilidade == null &&
      indicadores == null &&
      pivos == null &&
      niveisAnalistas.isEmpty &&
      resumoTecnicoTerceiros.isEmpty &&
      alertas.isEmpty &&
      catalisadoresCurtoPrazo.isEmpty;

  /// Não é mapa ou não tem nenhum conteúdo: null.
  static Trading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final t = Trading(
      resumoTrader: _texto(m['resumoTrader']),
      liquidez: _texto(m['liquidez']),
      ultimoPregao: UltimoPregao.deJson(m['ultimoPregao']),
      variacoes: VariacoesTrading.deJson(m['variacoes']),
      volume: VolumeTrading.deJson(m['volume']),
      volatilidade: Volatilidade.deJson(m['volatilidade']),
      indicadores: IndicadoresTrading.deJson(m['indicadores']),
      pivos: PivosTrading.deJson(m['pivos']),
      niveisAnalistas: [
        for (final e in _lista(m['niveisAnalistas'])) ?NivelAnalista.deJson(e),
      ],
      resumoTecnicoTerceiros: [
        for (final e in _lista(m['resumoTecnicoTerceiros']))
          ?ResumoTecnico.deJson(e),
      ],
      alertas: [
        for (final e in _lista(m['alertas'])) ?AlertaTrading.deJson(e),
      ],
      catalisadoresCurtoPrazo: [
        for (final e in _lista(m['catalisadoresCurtoPrazo']))
          ?CatalisadorCurto.deJson(e),
      ],
    );
    return t.vazio ? null : t;
  }
}

/// Item de um ranking do Radar de trading.
class ParRanking {
  const ParRanking({required this.ticker, this.bruto});

  final String ticker;

  /// O `valor` cru: texto não vazio ou número finito; senão null.
  final Object? bruto;

  double? get numero => valorDe(bruto);

  static ParRanking? deJson(Object? json) {
    final m = _mapa(json);
    final ticker = _texto(m?['ticker']);
    if (m == null || ticker == null) return null;
    final v = m['valor'];
    return ParRanking(
      ticker: ticker,
      bruto: v is String ? _texto(v) : _numero(v),
    );
  }
}

/// Alerta do Radar de trading (`radarTrading.alertas`).
class AlertaRadar {
  const AlertaRadar({
    required this.ticker,
    required this.codigo,
    required this.texto,
  });

  final String ticker;
  final int codigo;
  final String texto;

  static AlertaRadar? deJson(Object? json) {
    final m = _mapa(json);
    final ticker = _texto(m?['ticker']);
    if (m == null || ticker == null) return null;
    final codigo = _codigoAlerta(m['codigo']);
    final texto = _texto(m['texto']);
    if (texto == null && codigo == 0) return null;
    return AlertaRadar(ticker: ticker, codigo: codigo, texto: texto ?? '');
  }
}

List<ParRanking> _pares(Object? v) => [
  for (final e in _lista(v)) ?ParRanking.deJson(e),
];

/// Rankings e alertas do Radar inteiro (schema 3).
class RadarTrading {
  const RadarTrading({
    this.maioresAltas = const [],
    this.maioresBaixas = const [],
    this.maiorVolumeRelativo = const [],
    this.maiorAmplitude = const [],
    this.ifrSobrevendidos = const [],
    this.ifrSobrecomprados = const [],
    this.pertoMaxima52s = const [],
    this.pertoMinima52s = const [],
    this.alertas = const [],
    this.observacao,
  });

  final List<ParRanking> maioresAltas;
  final List<ParRanking> maioresBaixas;
  final List<ParRanking> maiorVolumeRelativo;
  final List<ParRanking> maiorAmplitude;
  final List<ParRanking> ifrSobrevendidos;
  final List<ParRanking> ifrSobrecomprados;
  final List<ParRanking> pertoMaxima52s;
  final List<ParRanking> pertoMinima52s;
  final List<AlertaRadar> alertas;
  final String? observacao;

  bool get vazio =>
      maioresAltas.isEmpty &&
      maioresBaixas.isEmpty &&
      maiorVolumeRelativo.isEmpty &&
      maiorAmplitude.isEmpty &&
      ifrSobrevendidos.isEmpty &&
      ifrSobrecomprados.isEmpty &&
      pertoMaxima52s.isEmpty &&
      pertoMinima52s.isEmpty &&
      alertas.isEmpty &&
      observacao == null;

  /// Não é mapa ou não tem nada: null.
  static RadarTrading? deJson(Object? json) {
    final m = _mapa(json);
    if (m == null) return null;
    final r = RadarTrading(
      maioresAltas: _pares(m['maioresAltas']),
      maioresBaixas: _pares(m['maioresBaixas']),
      maiorVolumeRelativo: _pares(m['maiorVolumeRelativo']),
      maiorAmplitude: _pares(m['maiorAmplitude']),
      ifrSobrevendidos: _pares(m['ifrSobrevendidos']),
      ifrSobrecomprados: _pares(m['ifrSobrecomprados']),
      pertoMaxima52s: _pares(m['pertoMaxima52s']),
      pertoMinima52s: _pares(m['pertoMinima52s']),
      alertas: [for (final e in _lista(m['alertas'])) ?AlertaRadar.deJson(e)],
      observacao: _texto(m['observacao']),
    );
    return r.vazio ? null : r;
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
    this.trading,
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

  /// Dados de trading do schema 3; null nos schemas 1 e 2.
  final Trading? trading;
  final String? noticias;
  final Especialistas especialistas;
  final String? riscos;
  final List<String> proximosEventos;
  final List<Fonte> fontes;

  AtivoRelatorio _comTrading(Trading t) => AtivoRelatorio(
    posicao: posicao,
    ticker: ticker,
    empresa: empresa,
    descricao: descricao,
    tipoAtivo: tipoAtivo,
    leitura: leitura,
    explicacao: explicacao,
    dono: dono,
    preco: preco,
    precoExterior: precoExterior,
    pregao: pregao,
    comparacaoManha: comparacaoManha,
    trading: t,
    noticias: noticias,
    especialistas: especialistas,
    riscos: riscos,
    proximosEventos: proximosEventos,
    fontes: fontes,
  );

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
      trading: Trading.deJson(m['trading']),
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

/// Une aos alertas de cada ativo os do Radar para o mesmo ticker (sem caixa),
/// sem repetir o código (sem código, o texto). Ativo sem trading ganha um só
/// com esses alertas.
List<AtivoRelatorio> _comAlertasDoRadar(
  List<AtivoRelatorio> ativos,
  RadarTrading? radar,
) {
  if (radar == null || radar.alertas.isEmpty) return ativos;
  return [
    for (final a in ativos)
      () {
        final doRadar = [
          for (final r in radar.alertas)
            if (r.ticker.toUpperCase() == a.ticker.toUpperCase())
              AlertaTrading(codigo: r.codigo, texto: r.texto),
        ];
        if (doRadar.isEmpty) return a;
        final t = a.trading ?? const Trading();
        final vistos = {
          for (final x in t.alertas) x.codigo > 0 ? '#${x.codigo}' : x.texto,
        };
        final novos = [
          for (final x in doRadar)
            if (vistos.add(x.codigo > 0 ? '#${x.codigo}' : x.texto)) x,
        ];
        if (novos.isEmpty) return a;
        return a._comTrading(
          Trading(
            resumoTrader: t.resumoTrader,
            liquidez: t.liquidez,
            ultimoPregao: t.ultimoPregao,
            variacoes: t.variacoes,
            volume: t.volume,
            volatilidade: t.volatilidade,
            indicadores: t.indicadores,
            pivos: t.pivos,
            niveisAnalistas: t.niveisAnalistas,
            resumoTecnicoTerceiros: t.resumoTecnicoTerceiros,
            alertas: [...t.alertas, ...novos],
            catalisadoresCurtoPrazo: t.catalisadoresCurtoPrazo,
          ),
        );
      }(),
  ];
}

class Relatorio {
  const Relatorio({
    required this.schemaVersion,
    this.tipo = TipoRelatorio.abertura,
    required this.data,
    this.dataExtenso,
    this.geradoEm,
    this.titulo,
    this.foco,
    this.radarTrading,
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

  /// `day_trade_swing_trade` no schema 3.
  final String? foco;

  /// Rankings e alertas do Radar (schema 3); null quando ausente ou vazio.
  final RadarTrading? radarTrading;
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

  /// Layout de trading: Radar de trading preenchido ou algum ativo com
  /// `trading`.
  bool get temTrading =>
      (radarTrading != null && !radarTrading!.vazio) ||
      ativos.any((a) => a.trading != null);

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
    final radar = RadarTrading.deJson(m['radarTrading']);
    return Relatorio(
      schemaVersion: _inteiro(m['schemaVersion']) ?? 1,
      tipo:
          tipoRelatorioDe(m['tipo']) ?? tipoDoArquivo ?? TipoRelatorio.abertura,
      data: _dataIso(m['data']) ?? dataDoArquivo ?? '',
      dataExtenso: _texto(m['dataExtenso']),
      geradoEm: _texto(m['geradoEm']),
      titulo: _texto(m['titulo']),
      foco: _texto(m['foco']),
      radarTrading: radar,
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
      ativos: _comAlertasDoRadar(ativos, radar),
      glossario: [
        for (final e in _lista(m['glossario'])) ?TermoGlossario.deJson(e),
      ],
      educacaoRisco: EducacaoRisco.deJson(m['educacaoRisco']),
      aviso: _texto(m['aviso']),
      fontesCenario: _fontes(m['fontesCenario']),
    );
  }
}
