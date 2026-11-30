// Resultado por dia: agrupa as vendas da apuração do mês pela data da venda
// (lucro realizado após taxas, antes do imposto). Sem Flutter nem IO.

import '../../nucleo/nucleo.dart';
import 'filtros.dart';

/// Vendas de um dia e o resultado delas ([liquido] em centavos).
class ResultadoDia {
  ResultadoDia({
    required this.data,
    required this.liquido,
    required this.vendas,
    required this.dayTrade,
    required this.ops,
    required this.grupos,
    required this.valores,
  });

  final String data;
  final double liquido;

  /// Número de vendas (uma venda de vários lotes conta uma vez, como em
  /// "Vendas do mês").
  final int vendas;
  final bool dayTrade;
  final List<Operacao> ops;

  /// As vendas do dia, agrupadas como na lista "Vendas do mês".
  final List<GrupoVenda> grupos;

  /// Resultado de cada grupo em centavos, de modo que a soma bata com
  /// [liquido] (o resto do arredondamento vai para o acumulado).
  final List<double> valores;
}

/// Dias com venda, em ordem de data, e os totais do mês.
class ResumoDias {
  ResumoDias({
    required this.dias,
    required this.total,
    required this.bruto,
    required this.positivos,
    required this.negativos,
    required this.melhor,
    required this.pior,
  });

  final List<ResultadoDia> dias;
  final double total;

  /// Soma do bruto das vendas do mês (o "Lucro bruto" do topo), em centavos.
  final double bruto;
  final int positivos;
  final int negativos;

  /// Nulos com menos de 2 dias; [melhor] sem dia positivo e [pior] sem dia
  /// negativo também são nulos.
  final ResultadoDia? melhor;
  final ResultadoDia? pior;

  /// Taxas B3 e corretagem: [bruto] − [total], para a conta fechar no centavo.
  double get taxas => arredondar(bruto - total, 2);
}

ResumoDias resumirPorDia(List<Operacao> ops) {
  final porData = <String, List<Operacao>>{};
  for (final o in ops) {
    (porData[o.data] ??= []).add(o);
  }
  final dias = [
    for (final data in ordenadoPor(porData.keys.toList(), (d) => [d]))
      _dia(data, porData[data]!),
  ];
  final total = arredondar(dias.fold<double>(0, (s, d) => s + d.liquido), 2);
  final positivos = dias.where((d) => d.liquido > 0).toList();
  final negativos = dias.where((d) => d.liquido < 0).toList();
  ResultadoDia? extremo(List<ResultadoDia> l, bool maior) {
    if (dias.length < 2 || l.isEmpty) return null;
    return l.reduce(
      (a, b) => maior
          ? (b.liquido > a.liquido ? b : a)
          : (b.liquido < a.liquido ? b : a),
    );
  }

  return ResumoDias(
    dias: dias,
    total: total,
    bruto: arredondar(ops.fold<double>(0, (s, o) => s + o.bruto), 2),
    positivos: positivos.length,
    negativos: negativos.length,
    melhor: extremo(positivos, true),
    pior: extremo(negativos, false),
  );
}

ResultadoDia _dia(String data, List<Operacao> ops) {
  final grupos = agruparVendas(ops);
  // acumulado arredondado: cada linha é a diferença entre acumulados
  final valores = <double>[];
  var acum = 0.0;
  var anterior = 0;
  for (final g in grupos) {
    acum += g.op.liquido;
    final cents = (arredondar(acum, 2) * 100).round();
    valores.add((cents - anterior) / 100);
    anterior = cents;
  }
  return ResultadoDia(
    data: data,
    liquido: arredondar(ops.fold<double>(0, (s, o) => s + o.liquido), 2),
    vendas: grupos.length,
    dayTrade: ops.any((o) => o.dt || (o.qtdDt ?? 0) > 0),
    ops: ops,
    grupos: grupos,
    valores: valores,
  );
}
