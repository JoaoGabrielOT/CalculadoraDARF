import 'package:calculadoradarf/nucleo/relatorios/regua_precos.dart';
import 'package:calculadoradarf/nucleo/relatorios/relatorio.dart';
import 'package:flutter_test/flutter_test.dart';

Medida _p(double v) => Medida.preco(v)!;

MarcaRegua _m(ReguaPrecos r, String rotulo) =>
    r.marcas.firstWhere((m) => m.rotulo == rotulo);

NivelAnalista _n(TipoNivel t, Object? valor, {String? fonte}) =>
    NivelAnalista(tipo: t, valor: Medida.preco(valor), fonte: fonte);

ReguaPrecos _a({double espaco = 0.12}) => montarRegua(
  preco: const Medida(texto: '38,50', valor: 38.5),
  pivos: PivosTrading(
    s2: _p(36.0),
    s1: _p(37.2),
    pivo: _p(38.0),
    r1: _p(38.8),
    r2: _p(40.0),
  ),
  niveis: [
    _n(TipoNivel.suporte, 37.0, fonte: 'XP'),
    _n(TipoNivel.resistencia, 41.0, fonte: 'BTG'),
  ],
  minimo52: _p(28.0),
  maximo52: _p(42.0),
  espacoMinimo: espaco,
)!;

void main() {
  group('montarRegua', () {
    test('A: pivôs completos', () {
      final r = _a();
      expect(r.dominioMin, closeTo(35.6, 1e-9));
      expect(r.dominioMax, closeTo(41.4, 1e-9));
      expect(_m(r, 'S2').posicao, closeTo(0.4 / 5.8, 1e-9));
      expect(_m(r, 'S1').posicao, closeTo(1.6 / 5.8, 1e-9));
      expect(_m(r, 'Pivô').posicao, closeTo(2.4 / 5.8, 1e-9));
      expect(_m(r, 'R1').posicao, closeTo(3.2 / 5.8, 1e-9));
      expect(_m(r, 'R2').posicao, closeTo(4.4 / 5.8, 1e-9));
      expect(_m(r, 'Preço').posicao, closeTo(0.5, 1e-9));
      expect(_m(r, 'Suporte').posicao, closeTo(1.4 / 5.8, 1e-9));
      expect(_m(r, 'Resistência').posicao, closeTo(5.4 / 5.8, 1e-9));
      expect(r.marcas, hasLength(8));
      expect(r.preco.rotulo, 'Preço');
      expect(r.minimo52!.valor, 28.0);
      expect(r.maximo52!.valor, 42.0);
      expect(r.abaixoDoPreco!.rotulo, 'Pivô');
      expect(r.acimaDoPreco!.rotulo, 'R1');
      expect(
        r.descricao,
        'Preço R\$ 38,50, entre Pivô R\$ 38,00 e R1 R\$ 38,80',
      );
      expect(r.marcas.every((m) => m.linha == 0), isTrue);
      expect((r.linhasAbaixo, r.linhasAcima), (1, 1));
      final posicoes = [for (final m in r.marcas) m.posicao];
      expect(posicoes, [...posicoes]..sort());
      expect(_m(r, 'Preço').texto, 'R\$ 38,50');
      expect(_m(r, 'Pivô').lado, LadoMarca.abaixo);
      expect(_m(r, 'Suporte').lado, LadoMarca.acima);
      expect(_m(r, 'Preço').lado, LadoMarca.preco);
    });

    test('A: espaço maior abre outra linha', () {
      final r = _a(espaco: 0.2);
      expect(
        [for (final t in ['S2', 'S1', 'Pivô', 'R1', 'R2']) _m(r, t).linha],
        [0, 0, 1, 0, 0],
      );
      expect((r.linhasAbaixo, r.linhasAcima), (2, 1));
    });

    test('B: sem pivôs', () {
      final r = montarRegua(
        preco: _p(10.0),
        pivos: null,
        niveis: [
          _n(TipoNivel.suporte, 9.2),
          _n(TipoNivel.resistencia, 11.0),
        ],
        minimo52: _p(7.0),
        maximo52: _p(14.0),
      )!;
      expect(r.dominioMin, closeTo(9.056, 1e-9));
      expect(r.dominioMax, closeTo(11.144, 1e-9));
      expect(_m(r, 'Suporte').posicao, closeTo(0.144 / 2.088, 1e-9));
      expect(_m(r, 'Preço').posicao, closeTo(0.944 / 2.088, 1e-9));
      expect(_m(r, 'Resistência').posicao, closeTo(1.944 / 2.088, 1e-9));
      expect(r.marcas, hasLength(3));
      expect(
        r.descricao,
        'Preço R\$ 10,00, entre Suporte R\$ 9,20 e Resistência R\$ 11,00',
      );
    });

    test('C: só 52 semanas e preço', () {
      final r = montarRegua(
        preco: _p(20.0),
        minimo52: _p(10.0),
        maximo52: _p(30.0),
      )!;
      expect(r.dominioMin, closeTo(8.4, 1e-9));
      expect(r.dominioMax, closeTo(31.6, 1e-9));
      expect([for (final m in r.marcas) m.rotulo], [
        'Mín. 52s',
        'Preço',
        'Máx. 52s',
      ]);
      expect(_m(r, 'Mín. 52s').posicao, closeTo(1.6 / 23.2, 1e-9));
      expect(_m(r, 'Preço').posicao, closeTo(0.5, 1e-9));
      expect(_m(r, 'Máx. 52s').posicao, closeTo(21.6 / 23.2, 1e-9));
    });

    test('D: sem escala ou sem preço válido', () {
      expect(montarRegua(preco: _p(10.0)), isNull);
      // Uma ponta de 52 semanas já monta a escala com o preço.
      expect(montarRegua(preco: _p(10.0), minimo52: _p(8.0)), isNotNull);
      expect(montarRegua(pivos: PivosTrading(pivo: _p(10.0))), isNull);
      expect(
        montarRegua(
          preco: const Medida(texto: 'x'),
          pivos: PivosTrading(pivo: _p(10.0)),
        ),
        isNull,
      );
      for (final v in [0.0, -3.0, double.nan]) {
        expect(
          montarRegua(
            preco: Medida(valor: v),
            pivos: PivosTrading(pivo: _p(10.0)),
          ),
          isNull,
          reason: '$v',
        );
      }
    });

    test('E: amplitude zero', () {
      final r = montarRegua(
        preco: _p(10.0),
        pivos: PivosTrading(pivo: _p(10.0)),
      )!;
      expect(r.dominioMin, closeTo(9.9, 1e-9));
      expect(r.dominioMax, closeTo(10.1, 1e-9));
      expect(_m(r, 'Preço').posicao, closeTo(0.5, 1e-9));
      expect(_m(r, 'Pivô').posicao, closeTo(0.5, 1e-9));
    });

    test('F: novo topo, a máxima de 52 semanas vira marcador', () {
      final r = montarRegua(
        preco: _p(46.0),
        pivos: PivosTrading(s2: _p(40.0), r2: _p(44.0)),
        minimo52: _p(25.0),
        maximo52: _p(45.0),
      )!;
      expect(r.dominioMin, closeTo(39.52, 1e-9));
      expect(r.dominioMax, closeTo(46.48, 1e-9));
      final max = _m(r, 'Máx. 52s');
      expect(max.lado, LadoMarca.abaixo);
      expect(r.marcas.any((m) => m.rotulo == 'Mín. 52s'), isFalse);
      expect(r.abaixoDoPreco!.rotulo, 'Máx. 52s');
      expect(r.acimaDoPreco, isNull);
      expect(r.descricao, 'Preço R\$ 46,00, acima de Máx. 52s R\$ 45,00');
    });

    test('G: pivôs parciais', () {
      final r = montarRegua(
        preco: _p(32.1),
        pivos: PivosTrading(pivo: _p(32.0), r1: _p(32.8)),
      )!;
      expect(r.marcas, hasLength(3));
      expect(
        r.descricao,
        'Preço R\$ 32,10, entre Pivô R\$ 32,00 e R1 R\$ 32,80',
      );
    });

    test('H: nível com valor inválido é ignorado', () {
      final r = montarRegua(
        preco: _p(10.0),
        niveis: [
          const NivelAnalista(tipo: TipoNivel.suporte),
          const NivelAnalista(valor: Medida(valor: 0)),
          const NivelAnalista(valor: Medida(valor: -4)),
          const NivelAnalista(valor: Medida(valor: double.nan)),
          const NivelAnalista(valor: Medida(texto: 'perto de 9')),
          _n(TipoNivel.resistencia, 11.0),
        ],
      )!;
      expect(r.marcas.map((m) => m.rotulo), ['Preço', 'Resistência']);
    });

    test('I: fonte só nos marcadores de analista', () {
      final r = _a();
      expect(_m(r, 'Suporte').fonte, 'XP');
      expect(_m(r, 'Resistência').fonte, 'BTG');
      expect(_m(r, 'Pivô').fonte, isNull);
      expect(_m(r, 'Preço').fonte, isNull);
    });

    test('rótulos dos tipos de nível e só um lado', () {
      final r = montarRegua(
        preco: _p(10.0),
        niveis: [
          _n(TipoNivel.alvoTecnico, 12.0),
          _n(TipoNivel.stopCitado, 9.0),
          _n(TipoNivel.outro, 13.0),
        ],
      )!;
      expect(r.marcas.map((m) => m.rotulo), [
        'Stop citado',
        'Preço',
        'Alvo técnico',
        'Nível',
      ]);
      final so = montarRegua(
        preco: _p(10.0),
        niveis: [_n(TipoNivel.resistencia, 12.0)],
      )!;
      expect(so.descricao, 'Preço R\$ 10,00, abaixo de Resistência R\$ 12,00');
    });

    test('preço com texto próprio e só o valor', () {
      final r = montarRegua(
        preco: const Medida(valor: 10.0),
        niveis: [_n(TipoNivel.suporte, 'R\$ 9,00')],
      )!;
      expect(r.preco.texto, 'R\$ 10,00');
      expect(_m(r, 'Suporte').texto, 'R\$ 9,00');
    });
  });

  group('compararComMedia', () {
    test('acima, abaixo e na média', () {
      final a = compararComMedia(38.5, 38.0)!;
      expect(a.posicao, PosicaoMedia.acima);
      expect(a.percentual, closeTo(1.3157894, 1e-6));
      expect(textoPosicaoMedia(a), 'acima (+1,3%)');
      final b = compararComMedia(38.0, 38.8)!;
      expect(b.posicao, PosicaoMedia.abaixo);
      expect(textoPosicaoMedia(b), 'abaixo (-2,1%)');
      expect(compararComMedia(38.0, 38.0)!.posicao, PosicaoMedia.naMedia);
      final c = compararComMedia(38.0, 38.01)!;
      expect(c.posicao, PosicaoMedia.naMedia);
      expect(textoPosicaoMedia(c), 'na média');
    });

    test('dados que faltam', () {
      expect(compararComMedia(null, 1), isNull);
      expect(compararComMedia(1, null), isNull);
      expect(compararComMedia(1, 0), isNull);
      expect(compararComMedia(1, -2), isNull);
    });
  });
}
