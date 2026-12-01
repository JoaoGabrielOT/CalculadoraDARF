// Campo "Previsões dos analistas" do cartão: o rótulo de terceiros no topo e
// uma linha por previsão (seta, tipo, horizonte, níveis, texto, data e link).
// Sem previsões, nada aparece (nem o rótulo).

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../tema/cores_app.dart';
import 'paleta_relatorio.dart';
import 'selos_relatorio.dart';

const textoPrevisaoTerceiros = 'Previsão de terceiros, não garantia.';

class PrevisoesAtivo extends StatelessWidget {
  const PrevisoesAtivo(
    this.ticker,
    this.previsoes, {
    super.key,
    required this.aoAbrirLink,
  });

  final String ticker;
  final List<PrevisaoAnalista> previsoes;
  final void Function(Uri) aoAbrirLink;

  @override
  Widget build(BuildContext context) {
    if (previsoes.isEmpty) return const SizedBox.shrink();
    final c = CoresApp.de(context);
    return Column(
      key: Key('previsoes-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          textoPrevisaoTerceiros,
          style: TextStyle(
            color: c.textoSuave,
            fontSize: 12,
            fontStyle: FontStyle.italic,
          ),
        ),
        for (final p in previsoes) _LinhaPrevisao(p, aoAbrirLink),
      ],
    );
  }
}

class _LinhaPrevisao extends StatelessWidget {
  const _LinhaPrevisao(this.p, this.aoAbrirLink);

  final PrevisaoAnalista p;
  final void Function(Uri) aoAbrirLink;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final suave = TextStyle(color: c.textoSuave, fontSize: 12);
    final direcao = p.direcao;
    final temLink = p.fonte != null || linkSeguro(p.url) != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: c.cartaoBorda),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (direcao != null)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: SetaPrevista(direcao, tamanho: 14),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        rotuloTipoPrevisao(p.tipo),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (p.horizonte case final h?) Text(h, style: suave),
                    ],
                  ),
                  if (p.niveis case final n?)
                    Text(
                      'Níveis de preço: $n',
                      style: const TextStyle(fontSize: 13),
                    ),
                  if (p.texto case final t?)
                    Text(t, style: const TextStyle(fontSize: 13, height: 1.35)),
                  if (temLink || p.data != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (temLink)
                          LinkRelatorio(
                            texto: p.fonte ?? 'Ver fonte',
                            url: p.url,
                            aoAbrir: aoAbrirLink,
                          ),
                        if (p.data case final d?)
                          Text(dataCurta(d), style: suave),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
