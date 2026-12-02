// "Ordenar por" dos cards do relatório de trading: chips de seleção única e o
// botão que inverte a direção. Só desenha; quem usa guarda a ordem.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/trading.dart';
import '../../componentes/cartao.dart';
import '../../componentes/controles.dart' show BotaoIcone;
import '../../tema/cores_app.dart';

class SeletorOrdemAtivos extends StatelessWidget {
  const SeletorOrdemAtivos({
    super.key,
    required this.ordem,
    required this.invertido,
    required this.aoMudar,
  });

  final OrdemAtivos ordem;
  final bool invertido;

  /// Outro chip chega com `invertido == false`; o botão só inverte.
  final void Function(OrdemAtivos ordem, bool invertido) aoMudar;

  static const _chaves = {
    OrdemAtivos.radar: 'ordem-radar',
    OrdemAtivos.variacao: 'ordem-variacao',
    OrdemAtivos.volumeRelativo: 'ordem-volume',
    OrdemAtivos.ifr: 'ordem-ifr',
  };

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return Cartao(
      key: const Key('ordem-ativos'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            'Ordenar por',
            style: TextStyle(
              color: c.textoSuave,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final o in OrdemAtivos.values)
                      ChipFiltro(
                        key: Key(_chaves[o]!),
                        rotulo: rotuloOrdem(o),
                        selecionado: o == ordem,
                        aoTocar: () => aoMudar(o, false),
                      ),
                  ],
                ),
              ),
              Semantics(
                label: invertido ? 'Ordem invertida' : 'Ordem normal',
                container: true,
                child: BotaoIcone(
                  key: const Key('ordem-inverter'),
                  icone: Icons.swap_vert,
                  tooltip: 'Inverter a ordem',
                  marcado: invertido,
                  onPressed: () => aoMudar(ordem, !invertido),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
