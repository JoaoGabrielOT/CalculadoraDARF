// Campos do fechamento no cartão do ativo: "Pregão de hoje" (fechamento,
// variação, mínima, máxima, volume e motivo) e "Comparação com a manhã"
// (selo da coerência, explicação e o que a manhã dizia). Cada peça tem a
// chave no próprio widget, dentro de um invólucro sem chave.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../tema/cores_app.dart';
import 'paleta_relatorio.dart';
import 'selos_relatorio.dart';

class PregaoAtivo extends StatelessWidget {
  const PregaoAtivo(
    this.ticker,
    this.pregao, {
    super.key,
    this.soMotivo = false,
  });

  final String ticker;
  final Pregao pregao;

  /// Só o motivo (o resto já está no "Último pregão" do trading); sem motivo,
  /// nada.
  final bool soMotivo;

  @override
  Widget build(BuildContext context) {
    final p = pregao;
    if (p.vazio) return const SizedBox.shrink();
    if (soMotivo) {
      return switch (p.motivo) {
        final m? => Text(
          m,
          key: Key('pregao-$ticker'),
          style: const TextStyle(fontSize: 13, height: 1.35),
        ),
        null => const SizedBox.shrink(),
      };
    }
    final c = CoresApp.de(context);
    const valor = TextStyle(fontSize: 15, fontWeight: FontWeight.bold);
    final suave = TextStyle(color: c.textoSuave, fontSize: 12);
    Widget item(String rotulo, List<Widget> filhos) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text(rotulo, style: suave.copyWith(fontWeight: FontWeight.w700)),
        ...filhos,
      ],
    );
    return Column(
      key: Key('pregao-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            if (p.fechamento != null || p.variacao != null)
              item('Fechamento', [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (p.fechamento case final f?) Text(f, style: valor),
                    if (p.variacao case final v?) PilulaDirecao(v, p.direcao),
                  ],
                ),
              ]),
            if (p.minima case final m?) item('Mínima', [Text(m, style: valor)]),
            if (p.maxima case final m?) item('Máxima', [Text(m, style: valor)]),
            if (p.volume != null || p.volumeVsMedia != null)
              item('Volume', [
                if (p.volume case final v?) Text(v, style: valor),
                if (p.volumeVsMedia case final v?) Text(v, style: suave),
              ]),
          ],
        ),
        if (p.motivo case final m?)
          Text(
            'Motivo: $m',
            style: const TextStyle(fontSize: 13, height: 1.35),
          ),
      ],
    );
  }
}

/// "Compra", "Manter"…, para o consenso da manhã (texto cru normalizado);
/// valor desconhecido fica como veio.
String _consensoManha(String s) => switch (s) {
  'compra' => 'Compra',
  'neutra' => 'Manter',
  'venda' => 'Venda',
  'dividido' => 'Dividido',
  'sem_dados' => 'Sem recomendação',
  _ => s,
};

class ComparacaoManhaAtivo extends StatelessWidget {
  const ComparacaoManhaAtivo(this.ticker, this.comparacao, {super.key});

  final String ticker;
  final ComparacaoManha comparacao;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final m = comparacao;
    final suave = TextStyle(color: c.textoSuave, fontSize: 12);
    final manha = juntar([
      if (m.leituraManha case final l?)
        'leitura ${rotuloLeitura(l).toLowerCase()}',
      if (m.consensoManha case final s?) 'consenso ${_consensoManha(s)}',
    ]);
    return Column(
      key: Key('comparacao-manha-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            seloCoerencia(m.coerente),
            if (m.variacaoDia case final v?)
              Text('Variação do dia: $v', style: suave),
          ],
        ),
        if (m.explicacao case final e?)
          Text(e, style: const TextStyle(fontSize: 13, height: 1.35)),
        if (manha.isNotEmpty) Text('De manhã: $manha', style: suave),
        if (m.pivosManha case final p?)
          Text(
            'Pivôs da manhã: $p',
            key: Key('pivos-manha-$ticker'),
            style: const TextStyle(fontSize: 13, height: 1.35),
          ),
      ],
    );
  }
}
