// Medidor de IFR(14): barra de 0 a 100 em três faixas (sobrevendido, neutro,
// sobrecomprado), ponteiro na posição do valor, o número e a leitura. A
// leitura é descritiva; nada de compra ou venda.

import 'package:flutter/material.dart';

import '../../../nucleo/compat/numeros.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../../nucleo/relatorios/trading.dart';
import '../../tema/cores_app.dart';
import 'paleta_relatorio.dart';
import 'selos_trading.dart';

class MedidorIfr extends StatelessWidget {
  const MedidorIfr(this.ticker, this.ifr, {super.key, this.leitura});

  final String ticker;
  final double ifr;

  /// O `ifrLeitura` do JSON; sem ele vale o texto da faixa.
  final String? leitura;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final faixa = faixaIfr(ifr) ?? FaixaIfr.neutro;
    final cor = corFaixaIfr(context, faixa);
    final numero = fixoPython(ifr, 1).replaceAll('.', ',');
    final falado = switch (faixa) {
      FaixaIfr.sobrevendido => 'sobrevendido',
      FaixaIfr.neutro => 'neutro',
      FaixaIfr.sobrecomprado => 'sobrecomprado',
    };
    Widget faixaBarra(int peso, Leitura l) => Expanded(
      flex: peso,
      child: ColoredBox(color: corLeitura(context, l).withValues(alpha: 0.35)),
    );
    const marcas = [(0.0, '0'), (0.3, '30'), (0.7, '70'), (1.0, '100')];
    return Semantics(
      label: 'IFR $numero, $falado',
      excludeSemantics: true,
      child: Column(
        key: Key('medidor-ifr-$ticker'),
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            'IFR(14): $numero',
            style: TextStyle(
              color: cor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          LayoutBuilder(
            builder: (context, caixa) {
              final w = caixa.maxWidth;
              final x = posicaoIfr(ifr) * w;
              return SizedBox(
                width: w,
                height: 12 + 8 + 16,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      key: Key('medidor-ifr-barra-$ticker'),
                      left: 0,
                      top: 8,
                      width: w,
                      height: 12,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            faixaBarra(30, Leitura.positiva),
                            faixaBarra(40, Leitura.neutra),
                            faixaBarra(30, Leitura.negativa),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: x - 5,
                      top: 0,
                      width: 10,
                      height: 8,
                      child: CustomPaint(painter: _Triangulo(cor)),
                    ),
                    Positioned(
                      key: Key('medidor-ifr-ponteiro-$ticker'),
                      left: x - 1.5,
                      top: 6,
                      width: 3,
                      height: 16,
                      child: ColoredBox(color: cor),
                    ),
                    for (final (p, t) in marcas)
                      Positioned(
                        left: p == 0.0 ? 0 : (p == 1.0 ? null : p * w - 15),
                        right: p == 1.0 ? 0 : null,
                        top: 22,
                        width: p == 0.0 || p == 1.0 ? null : 30,
                        child: Text(
                          t,
                          textAlign: p == 0.0
                              ? TextAlign.left
                              : (p == 1.0 ? TextAlign.right : TextAlign.center),
                          style: TextStyle(color: c.textoSuave, fontSize: 11),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          Text(
            leitura ?? textoFaixaIfr(faixa),
            key: Key('medidor-ifr-leitura-$ticker'),
            style: TextStyle(color: c.textoSuave, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Triangulo extends CustomPainter {
  const _Triangulo(this.cor);

  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_Triangulo antiga) => antiga.cor != cor;
}
