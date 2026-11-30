// Resultado por dia: agrupa as vendas da apuração do mês pela data da venda
// (lucro realizado após taxas, antes do imposto). Sem Flutter nem IO.

import '../../nucleo/nucleo.dart';

/// Vendas de um dia e o resultado delas ([liquido] em centavos).
class ResultadoDia {
  ResultadoDia({
    required this.data,
    required this.liquido,
    required this.vendas,
    required this.dayTrade,
    required this.ops,
  });

  final String data;
  final double liquido;
  final int vendas;
  final bool dayTrade;
  final List<Operacao> ops;
}

/// Dias com venda, em ordem de data, e os totais do mês.
class ResumoDias {
  ResumoDias({
    required this.dias,
    required this.total,
    required this.positivos,
    required this.negativos,
    required this.melhor,
    required this.pior,
  });

  final List<ResultadoDia> dias;
  final double total;
  final int positivos;
  final int negativos;

  /// Nulos com menos de 2 dias; [melhor] sem dia positivo e [pior] sem dia
  /// negativo também são nulos.
  final ResultadoDia? melhor;
  final ResultadoDia? pior;
}

ResumoDias resumirPorDia(List<Operacao> ops) {
  final porData = <String, List<Operacao>>{};
  for (final o in ops) {
    (porData[o.data] ??= []).add(o);
  }
  final dias = [
    for (final data in ordenadoPor(porData.keys.toList(), (d) => [d]))
      ResultadoDia(
        data: data,
        liquido: arredondar(
          porData[data]!.fold<double>(0, (s, o) => s + o.liquido),
          2,
        ),
        vendas: porData[data]!.length,
        dayTrade: porData[data]!.any((o) => o.dt || (o.qtdDt ?? 0) > 0),
        ops: porData[data]!,
      ),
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
    positivos: positivos.length,
    negativos: negativos.length,
    melhor: extremo(positivos, true),
    pior: extremo(negativos, false),
  );
}
