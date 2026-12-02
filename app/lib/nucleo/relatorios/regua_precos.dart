// Régua de preços: posiciona o preço, os pivôs, os níveis de analistas e as
// pontas de 52 semanas numa barra de 0 a 1. Só geometria; a tela desenha.

import '../compat/numeros.dart';
import '../compat/ordenacao.dart';
import '../formatacao.dart';
import 'relatorio.dart';
import 'trading.dart' show textoPrecoMedida;

enum TipoMarca {
  s2,
  s1,
  pivo,
  r1,
  r2,
  preco,
  minimo52,
  maximo52,
  suporte,
  resistencia,
  alvoTecnico,
  stopCitado,
  outro,
}

/// Onde o marcador fica em relação à barra: pivôs e pontas de 52 semanas
/// abaixo, níveis de analistas acima, o preço sobre ela.
enum LadoMarca { abaixo, acima, preco }

class MarcaRegua {
  const MarcaRegua({
    required this.rotulo,
    required this.tipo,
    required this.lado,
    required this.valor,
    required this.posicao,
    required this.linha,
    required this.texto,
    this.fonte,
  });

  final String rotulo;
  final TipoMarca tipo;
  final LadoMarca lado;
  final double valor;

  /// De 0 a 1 dentro do domínio.
  final double posicao;

  /// Linha dentro do lado, a partir de 0.
  final int linha;

  /// O valor para exibir (`R$ 38,50`).
  final String texto;

  /// Só nos níveis de analistas.
  final String? fonte;
}

class ReguaPrecos {
  const ReguaPrecos({
    required this.dominioMin,
    required this.dominioMax,
    required this.marcas,
    required this.preco,
    this.abaixoDoPreco,
    this.acimaDoPreco,
    this.minimo52,
    this.maximo52,
    this.distanciaMin52,
    this.distanciaMax52,
    this.linhasAbaixo = 0,
    this.linhasAcima = 0,
    this.foraDaEscala = const [],
  });

  final double dominioMin;
  final double dominioMax;

  /// Inclui o preço; em ordem crescente de posição.
  final List<MarcaRegua> marcas;
  final MarcaRegua preco;

  /// Marcador (fora o preço) mais próximo de baixo (valor menor ou igual ao
  /// preço) e de cima (valor maior).
  final MarcaRegua? abaixoDoPreco;
  final MarcaRegua? acimaDoPreco;
  final Medida? minimo52;
  final Medida? maximo52;
  final Medida? distanciaMin52;
  final Medida? distanciaMax52;
  final int linhasAbaixo;
  final int linhasAcima;

  /// Níveis de analistas muito distantes do preço (fora de 0,5x a 2x), que
  /// não entram na escala; sem posição na barra (`posicao` encostada na
  /// ponta, `linha` 0). A tela pode listá-los à parte.
  final List<MarcaRegua> foraDaEscala;

  /// Texto de apoio e rótulo de acessibilidade da régua.
  String get descricao {
    final base = 'Preço ${preco.texto}';
    final b = abaixoDoPreco, a = acimaDoPreco;
    String m(MarcaRegua x) => '${x.rotulo} ${x.texto}';
    if (b != null && a != null) return '$base, entre ${m(b)} e ${m(a)}';
    if (b != null) return '$base, acima de ${m(b)}';
    if (a != null) return '$base, abaixo de ${m(a)}';
    return base;
  }
}

bool _valido(double? v) => v != null && v.isFinite && v > 0;

class _Ponto {
  _Ponto(this.rotulo, this.tipo, this.lado, this.valor, this.texto, this.fonte);

  final String rotulo;
  final TipoMarca tipo;
  final LadoMarca lado;
  final double valor;
  final String texto;
  final String? fonte;
}

/// Texto com `R$` para o valor da [m] (que pode ter só o número).
String _texto(Medida m) => textoPrecoMedida(
  m.texto != null ? m : Medida(texto: precoTexto(m.valor!), valor: m.valor),
);

(String, TipoMarca) _dadosDoNivel(TipoNivel t) => switch (t) {
  TipoNivel.suporte => ('Suporte', TipoMarca.suporte),
  TipoNivel.resistencia => ('Resistência', TipoMarca.resistencia),
  TipoNivel.alvoTecnico => ('Alvo técnico', TipoMarca.alvoTecnico),
  TipoNivel.stopCitado => ('Stop citado', TipoMarca.stopCitado),
  TipoNivel.outro => ('Nível', TipoMarca.outro),
};

/// Monta a régua; null quando não há preço válido ou nada para comparar com
/// ele. A escala usa os pivôs e os níveis de analistas (os de fora de 0,5x a
/// 2x o preço vão para `foraDaEscala`); sem nenhum dos dois, as pontas de 52
/// semanas (uma só já serve); os extremos de 52 semanas que caem dentro da
/// escala viram marcadores também. [espacoMinimo] é a distância mínima (em
/// fração da largura) entre dois marcadores na mesma linha.
ReguaPrecos? montarRegua({
  Medida? preco,
  PivosTrading? pivos,
  List<NivelAnalista> niveis = const [],
  Medida? minimo52,
  Medida? maximo52,
  Medida? distanciaMin52,
  Medida? distanciaMax52,
  double espacoMinimo = 0.12,
}) {
  final pv = preco?.valor;
  if (preco == null || !_valido(pv)) return null;

  final doPivo = <_Ponto>[
    for (final (r, t, m) in [
      ('S2', TipoMarca.s2, pivos?.s2),
      ('S1', TipoMarca.s1, pivos?.s1),
      ('Pivô', TipoMarca.pivo, pivos?.pivo),
      ('R1', TipoMarca.r1, pivos?.r1),
      ('R2', TipoMarca.r2, pivos?.r2),
    ])
      if (m != null && _valido(m.valor))
        _Ponto(r, t, LadoMarca.abaixo, m.valor!, _texto(m), null),
  ];
  // Nível de analista longe demais do preço esticaria a escala e achataria o
  // resto: fica de fora (de 0,5x a 2x o preço entra).
  bool perto(double v) => v >= pv! * 0.5 && v <= pv * 2;
  final doAnalistaTodos = <_Ponto>[
    for (final n in niveis)
      if (n.valor != null && _valido(n.valor!.valor))
        _Ponto(
          _dadosDoNivel(n.tipo).$1,
          _dadosDoNivel(n.tipo).$2,
          LadoMarca.acima,
          n.valor!.valor!,
          _texto(n.valor!),
          n.fonte,
        ),
  ];
  final doAnalista = [
    for (final p in doAnalistaTodos)
      if (perto(p.valor)) p,
  ];
  final extremos = <_Ponto>[
    if (minimo52 != null && _valido(minimo52.valor))
      _Ponto(
        'Mín. 52s',
        TipoMarca.minimo52,
        LadoMarca.abaixo,
        minimo52.valor!,
        _texto(minimo52),
        null,
      ),
    if (maximo52 != null && _valido(maximo52.valor))
      _Ponto(
        'Máx. 52s',
        TipoMarca.maximo52,
        LadoMarca.abaixo,
        maximo52.valor!,
        _texto(maximo52),
        null,
      ),
  ];

  final List<double> escala;
  if (doPivo.isNotEmpty) {
    escala = [
      for (final p in [...doPivo, ...doAnalista]) p.valor,
    ];
  } else if (doAnalista.isNotEmpty) {
    escala = [for (final p in doAnalista) p.valor];
  } else if (extremos.isNotEmpty) {
    escala = [for (final p in extremos) p.valor];
  } else {
    return null;
  }
  escala.add(pv!);

  final menor = escala.reduce((a, b) => a < b ? a : b);
  final maior = escala.reduce((a, b) => a > b ? a : b);
  final amplitude = maior - menor;
  final folga = amplitude == 0
      ? (menor == 0 ? 0.5 : menor * 0.01)
      : amplitude * 0.08;
  final dominioMin = menor - folga;
  final dominioMax = maior + folga;
  final largura = dominioMax - dominioMin;
  double posicao(double v) => ((v - dominioMin) / largura).clamp(0.0, 1.0);

  // Ordem de desempate: pivôs, extremos de 52 semanas, analistas, preço.
  final pontos = <_Ponto>[
    ...doPivo,
    for (final e in extremos)
      if (e.valor >= dominioMin && e.valor <= dominioMax) e,
    ...doAnalista,
    _Ponto('Preço', TipoMarca.preco, LadoMarca.preco, pv, _texto(preco), null),
  ];
  final ordenados = ordenadoCom([
    for (final p in pontos) (p, posicao(p.valor)),
  ], (a, b) => a.$2.compareTo(b.$2));

  // Linhas: em cada lado, a primeira cuja última posição deixa o espaço.
  final ultimas = {LadoMarca.abaixo: <double>[], LadoMarca.acima: <double>[]};
  final marcas = <MarcaRegua>[];
  for (final (p, pos) in ordenados) {
    var linha = 0;
    final l = ultimas[p.lado];
    if (l != null) {
      linha = l.indexWhere((u) => u <= pos - espacoMinimo + 1e-9);
      if (linha < 0) {
        l.add(pos);
        linha = l.length - 1;
      } else {
        l[linha] = pos;
      }
    }
    marcas.add(
      MarcaRegua(
        rotulo: p.rotulo,
        tipo: p.tipo,
        lado: p.lado,
        valor: p.valor,
        posicao: pos,
        linha: linha,
        texto: p.texto,
        fonte: p.fonte,
      ),
    );
  }

  final marcaPreco = marcas.firstWhere((m) => m.lado == LadoMarca.preco);
  MarcaRegua? abaixo, acima;
  for (final m in marcas) {
    if (m.lado == LadoMarca.preco) continue;
    if (m.valor <= pv) {
      if (abaixo == null || m.valor > abaixo.valor) abaixo = m;
    } else if (acima == null || m.valor < acima.valor) {
      acima = m;
    }
  }

  return ReguaPrecos(
    dominioMin: dominioMin,
    dominioMax: dominioMax,
    marcas: marcas,
    preco: marcaPreco,
    abaixoDoPreco: abaixo,
    acimaDoPreco: acima,
    minimo52: minimo52,
    maximo52: maximo52,
    distanciaMin52: distanciaMin52,
    distanciaMax52: distanciaMax52,
    linhasAbaixo: ultimas[LadoMarca.abaixo]!.length,
    linhasAcima: ultimas[LadoMarca.acima]!.length,
    foraDaEscala: [
      for (final p in doAnalistaTodos)
        if (!perto(p.valor))
          MarcaRegua(
            rotulo: p.rotulo,
            tipo: p.tipo,
            lado: p.lado,
            valor: p.valor,
            posicao: p.valor > pv ? 1.0 : 0.0,
            linha: 0,
            texto: p.texto,
            fonte: p.fonte,
          ),
    ],
  );
}

enum PosicaoMedia { acima, abaixo, naMedia }

/// Quanto o [preco] está acima ou abaixo da [media], em percentual; null se
/// faltar um dos dois ou a média não for positiva. Menos de 0,05% é "na
/// média".
({double percentual, PosicaoMedia posicao})? compararComMedia(
  double? preco,
  double? media,
) {
  if (preco == null || media == null || media <= 0) return null;
  final p = (preco / media - 1) * 100;
  return (
    percentual: p,
    posicao: p.abs() < 0.05
        ? PosicaoMedia.naMedia
        : (p > 0 ? PosicaoMedia.acima : PosicaoMedia.abaixo),
  );
}

String textoPosicaoMedia(({double percentual, PosicaoMedia posicao}) c) {
  final n = fixoPython(c.percentual, 1, sinal: true).replaceAll('.', ',');
  return switch (c.posicao) {
    PosicaoMedia.acima => 'acima ($n%)',
    PosicaoMedia.abaixo => 'abaixo ($n%)',
    PosicaoMedia.naMedia => 'na média',
  };
}
