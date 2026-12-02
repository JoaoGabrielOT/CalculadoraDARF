// Regras puras do trading do schema 3: rankings do Radar, alertas, faixa de
// IFR, dados do card, ordenação dos ativos. As telas só desenham.

import '../compat/numeros.dart';
import '../compat/ordenacao.dart';
import 'relatorio.dart';

enum RankingTrading { altas, baixas, volume, amplitude, ifr, semanas52 }

String rotuloRanking(RankingTrading r) => switch (r) {
  RankingTrading.altas => 'Altas',
  RankingTrading.baixas => 'Baixas',
  RankingTrading.volume => 'Volume',
  RankingTrading.amplitude => 'Amplitude',
  RankingTrading.ifr => 'IFR',
  RankingTrading.semanas52 => '52 semanas',
};

typedef GrupoRanking = ({String titulo, List<ParRanking> itens});

/// Os grupos de uma aba do Radar de trading, na ordem de exibição.
List<GrupoRanking> gruposDoRanking(
  RadarTrading r,
  RankingTrading ranking,
) => switch (ranking) {
  RankingTrading.altas => [(titulo: 'Maiores altas', itens: r.maioresAltas)],
  RankingTrading.baixas => [(titulo: 'Maiores baixas', itens: r.maioresBaixas)],
  RankingTrading.volume => [
    (titulo: 'Maior volume relativo', itens: r.maiorVolumeRelativo),
  ],
  RankingTrading.amplitude => [
    (titulo: 'Maior amplitude', itens: r.maiorAmplitude),
  ],
  RankingTrading.ifr => [
    (titulo: 'Sobrevendidos (IFR abaixo de 30)', itens: r.ifrSobrevendidos),
    (titulo: 'Sobrecomprados (IFR acima de 70)', itens: r.ifrSobrecomprados),
  ],
  RankingTrading.semanas52 => [
    (titulo: 'Perto da máxima de 52 semanas', itens: r.pertoMaxima52s),
    (titulo: 'Perto da mínima de 52 semanas', itens: r.pertoMinima52s),
  ],
};

String _umaCasa(double n) => fixoPython(n, 1).replaceAll('.', ',');

/// Texto do valor de um item do ranking: o texto do JSON como veio; número
/// formatado conforme a aba; sem valor, `—`.
String textoRanking(RankingTrading r, ParRanking p) {
  final b = p.bruto;
  if (b is String) return b;
  final n = p.numero;
  if (n == null) return '—';
  return switch (r) {
    RankingTrading.altas => Medida.percentual(n)!.texto!,
    // A aba de baixas é sempre queda: número positivo aparece com sinal -.
    RankingTrading.baixas => Medida.percentual(n > 0 ? -n : n)!.texto!,
    RankingTrading.amplitude => Medida.amplitude(n)!.texto!,
    RankingTrading.volume => '${_umaCasa(n)}×',
    RankingTrading.ifr => _umaCasa(n),
    RankingTrading.semanas52 => '${_umaCasa(n.abs())}%',
  };
}

enum FaixaIfr { sobrevendido, neutro, sobrecomprado }

/// Abaixo de 30 sobrevendido, acima de 70 sobrecomprado (30 e 70 são neutro).
/// Fora de 0 a 100 não classifica.
FaixaIfr? faixaIfr(double? ifr) {
  if (ifr == null || ifr < 0 || ifr > 100) return null;
  if (ifr < 30) return FaixaIfr.sobrevendido;
  if (ifr > 70) return FaixaIfr.sobrecomprado;
  return FaixaIfr.neutro;
}

/// Posição do ponteiro no medidor, de 0 a 1.
double posicaoIfr(double ifr) => (ifr / 100).clamp(0.0, 1.0);

String textoFaixaIfr(FaixaIfr f) => switch (f) {
  FaixaIfr.sobrevendido => 'Sobrevendido (abaixo de 30)',
  FaixaIfr.neutro => 'Neutro (entre 30 e 70)',
  FaixaIfr.sobrecomprado => 'Sobrecomprado (acima de 70)',
};

enum TomAlerta { ambar, azul, roxo, cinza, verde, ciano, vermelho }

TomAlerta tomDoAlerta(int codigo) => switch (codigo) {
  1 => TomAlerta.ambar,
  2 || 8 => TomAlerta.azul,
  3 || 9 => TomAlerta.roxo,
  5 => TomAlerta.verde,
  6 => TomAlerta.ciano,
  7 => TomAlerta.vermelho,
  _ => TomAlerta.cinza,
};

String rotuloAlerta(int codigo) => switch (codigo) {
  1 => 'IFR',
  2 => 'Volume',
  3 => 'Gap',
  4 => 'Variação',
  5 => '52 semanas',
  6 => 'Média',
  7 => 'Nível',
  8 => 'Evento',
  9 => 'BDR',
  _ => 'Alerta',
};

typedef AlertasDoTicker = ({String ticker, List<AlertaRadar> alertas});

/// Um item por ticker (sem caixa): primeiro os da lista [ativos], na ordem
/// dela, depois os de fora, na ordem de aparição. Dentro de cada um, código
/// crescente, sem repetir o mesmo código com o mesmo texto.
List<AlertasDoTicker> agruparAlertas(
  RadarTrading r,
  List<AtivoRelatorio> ativos,
) {
  final porTicker = <String, List<AlertaRadar>>{};
  final nomes = <String, String>{};
  for (final a in r.alertas) {
    final k = a.ticker.toUpperCase();
    nomes.putIfAbsent(k, () => a.ticker);
    (porTicker[k] ??= []).add(a);
  }
  final chaves = <String>[
    for (final a in ativos)
      if (porTicker.containsKey(a.ticker.toUpperCase())) a.ticker.toUpperCase(),
  ];
  final ordem = <String>[
    ...{...chaves},
    for (final k in porTicker.keys)
      if (!chaves.contains(k)) k,
  ];
  final tickerDe = {for (final a in ativos) a.ticker.toUpperCase(): a.ticker};
  return [
    for (final k in ordem)
      (
        ticker: tickerDe[k] ?? nomes[k]!,
        alertas: _semRepetidos(
          ordenadoCom(porTicker[k]!, (a, b) => a.codigo.compareTo(b.codigo)),
        ),
      ),
  ];
}

List<AlertaRadar> _semRepetidos(List<AlertaRadar> l) {
  final vistos = <(int, String)>{};
  return [
    for (final a in l)
      if (vistos.add((a.codigo, a.texto))) a,
  ];
}

/// Preço com `R$` na frente quando o texto é só o número (`38,50`); texto que
/// já traz moeda ou palavra fica como veio; sem texto, `—`.
String textoPrecoMedida(Medida? m) {
  final t = m?.texto;
  if (t == null) return '—';
  return RegExp(r'^[\d+\-−]').hasMatch(t) ? 'R\$ $t' : t;
}

/// A medida de variação do dia: variações do dia, senão variação do último
/// pregão, senão a variação do preço. Prefere a que tem número.
Medida? _variacaoDia(AtivoRelatorio a) {
  final candidatas = [
    a.trading?.variacoes?.dia,
    a.trading?.ultimoPregao?.variacao,
    Medida.percentual(a.preco?.variacao),
  ];
  for (final m in candidatas) {
    if (m?.valor != null) return m;
  }
  for (final m in candidatas) {
    if (m?.texto != null) return m;
  }
  return null;
}

double? variacaoDiaDe(AtivoRelatorio a) => _variacaoDia(a)?.valor;

/// Razão contra a média de 20 dias: `volume.relacao`, senão dia ÷ média (só
/// quando os dois vieram como número JSON, não como texto).
double? volumeRelativoDe(AtivoRelatorio a) {
  final v = a.trading?.volume;
  final r = v?.relacao?.valor;
  if (r != null) return r;
  final d = v?.dia, m = v?.media20;
  if (d == null || m == null || d.deTexto || m.deTexto) return null;
  final dia = d.valor, media = m.valor;
  return dia != null && media != null && dia > 0 && media > 0
      ? dia / media
      : null;
}

double? ifrDe(AtivoRelatorio a) => a.trading?.indicadores?.ifr14;

/// O que o card de trading da grade mostra.
class CardTrading {
  const CardTrading({
    this.fechamento,
    this.variacao,
    this.variacaoValor,
    this.direcao = Direcao.neutra,
    this.tendencia,
    this.ifr,
    this.faixaIfr,
    this.alertas = 0,
    this.temTrading = false,
  });

  final String? fechamento;
  final String? variacao;
  final double? variacaoValor;
  final Direcao direcao;
  final TendenciaMedias? tendencia;
  final double? ifr;
  final FaixaIfr? faixaIfr;
  final int alertas;
  final bool temTrading;
}

CardTrading cardTradingDe(AtivoRelatorio a) {
  final t = a.trading;
  final fechamento = t?.ultimoPregao?.fechamento;
  final v = _variacaoDia(a);
  final valor = v?.valor;
  final ifr = ifrDe(a);
  return CardTrading(
    fechamento: fechamento != null
        ? textoPrecoMedida(fechamento)
        : a.preco?.texto,
    variacao: v?.texto,
    variacaoValor: valor,
    direcao: valor == null || valor == 0
        ? Direcao.neutra
        : (valor > 0 ? Direcao.alta : Direcao.queda),
    tendencia: t?.indicadores?.tendenciaMedias,
    ifr: ifr,
    faixaIfr: faixaIfr(ifr),
    alertas: t?.alertas.length ?? 0,
    temTrading: t != null,
  );
}

enum OrdemAtivos { radar, variacao, volumeRelativo, ifr }

String rotuloOrdem(OrdemAtivos o) => switch (o) {
  OrdemAtivos.radar => 'Posição no Radar',
  OrdemAtivos.variacao => 'Variação',
  OrdemAtivos.volumeRelativo => 'Volume relativo',
  OrdemAtivos.ifr => 'IFR',
};

/// Cópia ordenada: Radar e IFR do menor para o maior, variação e volume do
/// maior para o menor ([invertido] troca). Quem não tem o dado vai sempre
/// para o fim; empates e nulos ficam pela posição e, depois, pela ordem
/// recebida.
List<AtivoRelatorio> ordenarAtivos(
  List<AtivoRelatorio> ativos,
  OrdemAtivos ordem, {
  bool invertido = false,
}) {
  double? chave(AtivoRelatorio a) => switch (ordem) {
    OrdemAtivos.radar => a.posicao?.toDouble(),
    OrdemAtivos.variacao => variacaoDiaDe(a),
    OrdemAtivos.volumeRelativo => volumeRelativoDe(a),
    OrdemAtivos.ifr => ifrDe(a),
  };
  final decrescente =
      ordem == OrdemAtivos.variacao || ordem == OrdemAtivos.volumeRelativo;
  return ordenadoCom(ativos, (a, b) {
    final ka = chave(a), kb = chave(b);
    if (ka != null && kb != null) {
      final c = ka.compareTo(kb);
      if (c != 0) return decrescente != invertido ? -c : c;
    } else if (ka != kb) {
      return ka == null ? 1 : -1;
    }
    final pa = a.posicao, pb = b.posicao;
    if (pa == null || pb == null) return pa == pb ? 0 : (pa == null ? 1 : -1);
    return pa.compareTo(pb);
  });
}
