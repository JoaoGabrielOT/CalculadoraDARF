// Escolha do relatório a exibir: identidade (data e tipo) pelo nome do
// arquivo, "hoje" em Brasília, ordenação (mais recente primeiro), agrupamento
// por dia e data por extenso.

import '../compat/ordenacao.dart';
import '../datas.dart';
import 'relatorio.dart';

final _nomeRelatorio = RegExp(
  r'^relatorio-(abertura|fechamento)-(\d{4}-\d{2}-\d{2})\.json$',
);

/// Identidade de um relatório: o dia e o tipo, tirados do nome do arquivo.
typedef IdRelatorio = ({String data, TipoRelatorio tipo});

/// Data e tipo embutidos no nome do arquivo; `null` se o nome não segue o
/// padrão ou a data não existe no calendário.
IdRelatorio? idDoNome(String nome) {
  final m = _nomeRelatorio.firstMatch(nome);
  if (m == null || _dataReal(m[2]!) == null) return null;
  return (data: m[2]!, tipo: TipoRelatorio.values.byName(m[1]!));
}

/// Data (`AAAA-MM-DD`) embutida no nome do arquivo; veja [idDoNome].
String? dataDoNome(String nome) => idDoNome(nome)?.data;

TipoRelatorio? tipoDoNome(String nome) => idDoNome(nome)?.tipo;

String nomeRelatorio(String data, TipoRelatorio tipo) =>
    'relatorio-${tipo.name}-$data.json';

/// `'AAAA-MM-DD#0'` (abertura) ou `'#1'` (fechamento), para comparar nomes
/// de tipos diferentes pela ordem do tempo; nome inválido: `''`.
String chaveOrdem(String nome) {
  final id = idDoNome(nome);
  return id == null ? '' : '${id.data}#${id.tipo.index}';
}

String rotuloTipo(TipoRelatorio t) => switch (t) {
  TipoRelatorio.abertura => 'Abertura',
  TipoRelatorio.fechamento => 'Fechamento',
};

DateTime? _dataReal(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  final d = DateTime.utc(p[0], p[1], p[2]);
  return d.year == p[0] && d.month == p[1] && d.day == p[2] ? d : null;
}

/// Dia atual em Brasília (UTC−3 fixo, como no resto do app).
String hojeBrasilia(DataHora agora) => agora.noFuso(fusoBrasilia).data;

class ResumoRelatorio {
  const ResumoRelatorio({
    required this.nome,
    required this.data,
    this.termometro,
    this.geradoEm,
  });
  final String nome;
  final String data;
  final Termometro? termometro;

  /// `geradoEm` do JSON, quando já foi baixado.
  final String? geradoEm;

  /// Pelo nome; fora do padrão vale abertura.
  TipoRelatorio get tipo => tipoDoNome(nome) ?? TipoRelatorio.abertura;
}

/// `HH:MM` de Brasília a partir do `geradoEm` (ISO 8601); com fuso, converte;
/// sem fuso, vale a hora escrita. Ilegível ou ausente: null.
String? horaDeGeracao(String? geradoEm) {
  final d = geradoEm == null ? null : DateTime.tryParse(geradoEm);
  if (d == null) return null;
  final b = geradoEm!.contains(RegExp(r'(Z|[+-]\d\d:?\d\d)$'))
      ? d.toUtc().subtract(const Duration(hours: 3))
      : d;
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(b.hour)}:${dois(b.minute)}';
}

/// Os itens de [ordenados] (de [ordenarRelatorios]) mais novos que [avisado]
/// (nome de arquivo; vazio = nenhum avisado ainda), do mais recente ao mais
/// antigo. Compara por data e depois tipo, nunca pelo texto do nome (entre
/// tipos, a ordem do texto não é a do tempo).
List<ResumoRelatorio> maisNovosQue(
  List<ResumoRelatorio> ordenados,
  String avisado,
) {
  final id = idDoNome(avisado);
  final data = id?.data ?? '';
  final tipo = id?.tipo.index ?? -1;
  return [
    for (final r in ordenados)
      if (compararTexto(r.data, data) > 0 ||
          (r.data == data && r.tipo.index > tipo))
        r,
  ];
}

/// Data decrescente; no mesmo dia, fechamento antes da abertura; empate por
/// nome decrescente.
List<ResumoRelatorio> ordenarRelatorios(Iterable<ResumoRelatorio> itens) =>
    ordenadoCom(itens, (a, b) {
      var c = compararTexto(b.data, a.data);
      if (c == 0) c = b.tipo.index - a.tipo.index;
      return c != 0 ? c : compararTexto(b.nome, a.nome);
    });

/// Os relatórios de um dia (um ou os dois tipos).
class DiaRelatorios {
  const DiaRelatorios({required this.data, this.abertura, this.fechamento});

  final String data;
  final ResumoRelatorio? abertura;
  final ResumoRelatorio? fechamento;

  /// O fechamento quando existe; senão a abertura.
  ResumoRelatorio get principal => fechamento ?? abertura!;

  ResumoRelatorio? doTipo(TipoRelatorio t) => switch (t) {
    TipoRelatorio.abertura => abertura,
    TipoRelatorio.fechamento => fechamento,
  };
}

/// Um item por data, data decrescente. Com [tipo], só os dias que têm aquele
/// tipo, e só ele preenchido. No mesmo dia e tipo, vale o primeiro de
/// [ordenados].
List<DiaRelatorios> agruparPorDia(
  List<ResumoRelatorio> ordenados, {
  TipoRelatorio? tipo,
}) {
  final porData = <String, List<ResumoRelatorio>>{};
  for (final r in ordenados) {
    if (tipo == null || r.tipo == tipo) (porData[r.data] ??= []).add(r);
  }
  final datas = ordenadoCom(porData.keys, (a, b) => compararTexto(b, a));
  return [for (final d in datas) _dia(d, porData[d]!)];
}

/// O dia [data] de [itens]; nenhum item daquele dia: null.
DiaRelatorios? diaDe(List<ResumoRelatorio> itens, String data) {
  final doDia = [
    for (final r in itens)
      if (r.data == data) r,
  ];
  return doDia.isEmpty ? null : _dia(data, doDia);
}

DiaRelatorios _dia(String data, List<ResumoRelatorio> doDia) {
  ResumoRelatorio? primeiro(TipoRelatorio t) {
    for (final r in doDia) {
      if (r.tipo == t) return r;
    }
    return null;
  }

  return DiaRelatorios(
    data: data,
    abertura: primeiro(TipoRelatorio.abertura),
    fechamento: primeiro(TipoRelatorio.fechamento),
  );
}

/// O relatório de [hoje], se existir (o fechamento quando já saiu); senão o
/// mais recente. [ordenados] vem de [ordenarRelatorios].
({ResumoRelatorio? escolhido, bool ehHoje}) escolherRelatorio(
  List<ResumoRelatorio> ordenados,
  String hoje,
) {
  for (final r in ordenados) {
    if (r.data == hoje) return (escolhido: r, ehHoje: true);
  }
  return (escolhido: ordenados.isEmpty ? null : ordenados.first, ehHoje: false);
}

const _dias = [
  'segunda-feira',
  'terça-feira',
  'quarta-feira',
  'quinta-feira',
  'sexta-feira',
  'sábado',
  'domingo',
];

const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

final _iso = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// `'2026-11-26'` -> `'Quinta-feira, 26 de novembro de 2026'`; data inválida
/// volta como veio (a tela nunca trava por ela).
String dataPorExtenso(String iso) {
  final d = _iso.hasMatch(iso) ? _dataReal(iso) : null;
  if (d == null) return iso;
  final texto =
      '${_dias[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]} de ${d.year}';
  return texto[0].toUpperCase() + texto.substring(1);
}
