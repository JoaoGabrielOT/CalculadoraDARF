import 'package:calculadoradarf/nucleo/datas.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:calculadoradarf/nucleo/relatorios/selecao.dart';
import 'package:flutter_test/flutter_test.dart';

ResumoRelatorio _r(String data) =>
    ResumoRelatorio(nome: 'relatorio-abertura-$data.json', data: data);

ResumoRelatorio _f(String data) =>
    ResumoRelatorio(nome: 'relatorio-fechamento-$data.json', data: data);

final _a01 = _r('2026-12-01');
final _f01 = _f('2026-12-01');
final _a02 = _r('2026-12-02');
final _f30 = _f('2026-11-30');

List<String> _nomes(Iterable<ResumoRelatorio> l) => [for (final r in l) r.nome];

void main() {
  test('data pelo nome do arquivo', () {
    expect(dataDoNome('relatorio-abertura-2026-11-26.json'), '2026-11-26');
    for (final n in [
      'relatorio-abertura-2026-02-30.json',
      'relatorio-abertura-2026-11-26.json.bak',
      'copia relatorio-abertura-2026-11-26.json',
      'relatorio-abertura-26-11-2026.json',
      '',
    ]) {
      expect(dataDoNome(n), isNull, reason: n);
    }
  });
  test('hoje no fuso de Brasília (UTC−3 fixo)', () {
    expect(hojeBrasilia(DataHora.parse('2026-11-27T02:00:00Z')), '2026-11-26');
    expect(hojeBrasilia(DataHora.parse('2026-11-27T03:00:00Z')), '2026-11-27');
    expect(
      hojeBrasilia(DataHora.parse('2026-11-26T23:59:00-03:00')),
      '2026-11-26',
    );
  });
  test('escolha: existe o de hoje', () {
    final l = ordenarRelatorios([
      _r('2026-11-25'),
      _r('2026-11-26'),
      _r('2026-11-24'),
    ]);
    expect(l.map((r) => r.data), ['2026-11-26', '2026-11-25', '2026-11-24']);
    final e = escolherRelatorio(l, '2026-11-26');
    expect((e.escolhido!.data, e.ehHoje), ('2026-11-26', true));
  });
  test('escolha: hoje não existe, cai no mais recente', () {
    final e = escolherRelatorio(
      ordenarRelatorios([_r('2026-11-24'), _r('2026-11-25')]),
      '2026-11-26',
    );
    expect((e.escolhido!.data, e.ehHoje), ('2026-11-25', false));
    expect(escolherRelatorio(const [], '2026-11-26').escolhido, isNull);
  });
  test('data por extenso', () {
    expect(
      dataPorExtenso('2026-11-26'),
      'Quinta-feira, 26 de novembro de 2026',
    );
    expect(dataPorExtenso('2026-03-01'), 'Domingo, 1 de março de 2026');
  });

  test('data por extenso: data inválida volta como veio, sem lançar', () {
    for (final s in ['', 'abc', '2026-02-30', '2026-11', '26/11/2026']) {
      expect(dataPorExtenso(s), s);
    }
  });

  group('abertura e fechamento', () {
    test('idDoNome', () {
      expect(idDoNome('relatorio-fechamento-2026-12-01.json'), (
        data: '2026-12-01',
        tipo: TipoRelatorio.fechamento,
      ));
      expect(idDoNome('relatorio-abertura-2026-12-01.json'), (
        data: '2026-12-01',
        tipo: TipoRelatorio.abertura,
      ));
      for (final n in [
        'relatorio-abertura-2026-02-30.json',
        'relatorio-Fechamento-2026-12-01.json',
        'relatorio-fechamento-2026-12-01.json.bak',
        'relatorio-outro-2026-12-01.json',
        'relatorio-fechamentos-2026-12-01.json',
        '',
      ]) {
        expect(idDoNome(n), isNull, reason: n);
        expect(tipoDoNome(n), isNull, reason: n);
        expect(dataDoNome(n), isNull, reason: n);
      }
      expect(dataDoNome('relatorio-fechamento-2026-12-01.json'), '2026-12-01');
      expect(
        tipoDoNome('relatorio-fechamento-2026-12-01.json'),
        TipoRelatorio.fechamento,
      );
    });

    test('chaveOrdem, nomeRelatorio e rotuloTipo', () {
      expect(chaveOrdem('relatorio-abertura-2026-12-01.json'), '2026-12-01#0');
      expect(
        chaveOrdem('relatorio-fechamento-2026-12-01.json'),
        '2026-12-01#1',
      );
      expect(chaveOrdem('x'), '');
      expect(
        nomeRelatorio('2026-12-01', TipoRelatorio.fechamento),
        'relatorio-fechamento-2026-12-01.json',
      );
      expect(
        nomeRelatorio('2026-12-01', TipoRelatorio.abertura),
        'relatorio-abertura-2026-12-01.json',
      );
      expect(rotuloTipo(TipoRelatorio.abertura), 'Abertura');
      expect(rotuloTipo(TipoRelatorio.fechamento), 'Fechamento');
    });

    test('ordem: data decrescente e, no dia, fechamento antes', () {
      expect(_nomes(ordenarRelatorios([_f01, _f30, _a02, _a01])), [
        _a02.nome,
        _f01.nome,
        _a01.nome,
        _f30.nome,
      ]);
      expect(_nomes(ordenarRelatorios([_a01, _a02, _f30, _f01])), [
        _a02.nome,
        _f01.nome,
        _a01.nome,
        _f30.nome,
      ]);
    });

    test('mais novos entre tipos', () {
      final l = ordenarRelatorios([_a01, _f01, _a02]);
      expect(_nomes(maisNovosQue(l, _f01.nome)), [_a02.nome]);
      expect(_nomes(maisNovosQue(l, _a01.nome)), [_a02.nome, _f01.nome]);
      expect(_nomes(maisNovosQue(l, '')), [_a02.nome, _f01.nome, _a01.nome]);
      expect(maisNovosQue(l, _a02.nome), isEmpty);
      expect(_nomes(maisNovosQue(l, 'relatorio-abertura-2026-11-30.json')), [
        _a02.nome,
        _f01.nome,
        _a01.nome,
      ]);
    });

    test('escolher hoje', () {
      final dois = escolherRelatorio(
        ordenarRelatorios([_a01, _f01, _f30]),
        '2026-12-01',
      );
      expect((dois.escolhido!.nome, dois.ehHoje), (_f01.nome, true));
      final so = escolherRelatorio(
        ordenarRelatorios([_a01, _f30]),
        '2026-12-01',
      );
      expect((so.escolhido!.nome, so.ehHoje), (_a01.nome, true));
      final nada = escolherRelatorio(
        ordenarRelatorios([_a01, _f01, _f30]),
        '2026-12-02',
      );
      expect((nada.escolhido!.nome, nada.ehHoje), (_f01.nome, false));
    });

    test('agrupar por dia', () {
      final l = ordenarRelatorios([_a02, _f01, _a01, _f30]);
      final dias = agruparPorDia(l);
      expect(dias.map((d) => d.data), [
        '2026-12-02',
        '2026-12-01',
        '2026-11-30',
      ]);
      expect((dias[0].abertura?.nome, dias[0].fechamento), (_a02.nome, null));
      expect(
        (dias[1].abertura?.nome, dias[1].fechamento?.nome),
        (_a01.nome, _f01.nome),
      );
      expect(dias[1].principal.nome, _f01.nome);
      expect(dias[0].principal.nome, _a02.nome);
      expect((dias[2].abertura, dias[2].fechamento?.nome), (null, _f30.nome));
      expect(dias[2].principal.nome, _f30.nome);
      expect(dias[1].doTipo(TipoRelatorio.abertura)!.nome, _a01.nome);
      expect(dias[1].doTipo(TipoRelatorio.fechamento)!.nome, _f01.nome);

      final fech = agruparPorDia(l, tipo: TipoRelatorio.fechamento);
      expect(fech.map((d) => d.data), ['2026-12-01', '2026-11-30']);
      expect(fech[0].doTipo(TipoRelatorio.abertura), isNull);
      expect(fech[0].principal.nome, _f01.nome);

      final aber = agruparPorDia(l, tipo: TipoRelatorio.abertura);
      expect(aber.map((d) => d.data), ['2026-12-02', '2026-12-01']);
      expect(aber[1].fechamento, isNull);
      expect(aber[1].principal.nome, _a01.nome);

      expect(agruparPorDia(const []), isEmpty);
    });

    test('diaDe', () {
      final l = ordenarRelatorios([_a02, _f01, _a01, _f30]);
      final d = diaDe(l, '2026-12-01')!;
      expect((d.abertura?.nome, d.fechamento?.nome), (_a01.nome, _f01.nome));
      expect(diaDe(l, '2026-11-30')!.abertura, isNull);
      expect(diaDe(l, '2026-11-29'), isNull);
    });

    test('ResumoRelatorio.tipo', () {
      expect(_f01.tipo, TipoRelatorio.fechamento);
      expect(_a01.tipo, TipoRelatorio.abertura);
      expect(
        const ResumoRelatorio(nome: 'outro.json', data: '2026-12-01').tipo,
        TipoRelatorio.abertura,
      );
    });
  });
}
