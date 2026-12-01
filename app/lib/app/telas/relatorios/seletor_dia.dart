// Seletor do dia acima do relatório: "Abertura | Fechamento" quando o dia tem
// os dois; com um só, o selo do tipo e, se o dia é hoje e o fechamento ainda
// não saiu, o aviso de quando ele sai.

import 'package:flutter/material.dart';

import '../../../nucleo/nucleo.dart';
import '../../componentes/cartao.dart';
import '../../componentes/controles.dart';
import '../../tema/cores_app.dart';

const textoFechamentoPendente = 'Fechamento disponível após ~18h40';

class SeletorDia extends StatelessWidget {
  const SeletorDia({
    super.key,
    required this.dia,
    required this.tipoAberto,
    required this.ehHoje,
    required this.aoEscolher,
  });

  final DiaRelatorios dia;
  final TipoRelatorio tipoAberto;
  final bool ehHoje;
  final ValueChanged<TipoRelatorio> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final unico = dia.abertura == null || dia.fechamento == null;
    return Cartao(
      key: const Key('seletor-dia'),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            ehHoje ? 'Relatórios de hoje' : dataPorExtenso(dia.data),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (!unico)
            Segmentado<TipoRelatorio>(
              opcoes: [
                for (final t in TipoRelatorio.values) (t, rotuloTipo(t)),
              ],
              valor: tipoAberto,
              aoMudar: aoEscolher,
              chaveOpcao: (t) => Key('seletor-${t.name}'),
            )
          else
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Selo(texto: rotuloTipo(dia.principal.tipo), cor: c.navAtivo),
                if (ehHoje && dia.fechamento == null)
                  Text(
                    textoFechamentoPendente,
                    key: const Key('fechamento-pendente'),
                    style: TextStyle(color: c.textoSuave, fontSize: 13),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
