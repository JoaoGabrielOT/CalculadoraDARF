// Resultado por dia: lucro realizado (após taxas, antes do imposto) de cada
// dia com venda no mês, com o total e os extremos. Mesmo cartão no expandido
// e no compacto; [sliver] só o embrulha para a lista do celular.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../nucleo/nucleo.dart';
import '../../componentes/cartao.dart' show Cartao;
import '../../regras/apresentacao.dart';
import '../../regras/resultado_dia.dart';
import '../../tema/cores_app.dart';
import '../../tema/temas.dart';
import 'controle_apuracao.dart';
import 'lista_lotes.dart' show CabecalhoLista;

class ResultadoPorDia extends StatelessWidget {
  const ResultadoPorDia({super.key, this.sliver = false});

  final bool sliver;

  @override
  Widget build(BuildContext context) {
    final visao = context.watch<ControleApuracao>().visao;
    final Widget corpo = visao == null
        ? const SizedBox.shrink()
        : _Cartao(mes: visao.mes, resumo: resumirPorDia(visao.apuracao.ops));
    if (!sliver) return corpo;
    if (visao == null) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 24),
      sliver: SliverToBoxAdapter(child: corpo),
    );
  }
}

class _Cartao extends StatefulWidget {
  const _Cartao({required this.mes, required this.resumo});

  final String mes;
  final ResumoDias resumo;

  @override
  State<_Cartao> createState() => _CartaoState();
}

class _CartaoState extends State<_Cartao> {
  /// Datas dos dias abertos.
  final _abertos = <String>{};

  @override
  void didUpdateWidget(_Cartao antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.mes != widget.mes) _abertos.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final r = widget.resumo;
    return Cartao(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          CabecalhoLista(
            titulo: 'Resultado por dia',
            contagemKey: const Key('contagem-resultado-dia'),
            contagem: fmtMes(widget.mes),
          ),
          if (r.dias.isEmpty)
            Text(
              'Nenhuma venda neste mês.',
              style: TextStyle(color: c.textoSuave),
            )
          else ...[
            for (final d in r.dias) ...[
              _LinhaDia(
                dia: d,
                aberto: _abertos.contains(d.data),
                aoTocar: () => setState(() {
                  if (!_abertos.remove(d.data)) _abertos.add(d.data);
                }),
              ),
              if (_abertos.contains(d.data)) _VendasDoDia(dia: d),
            ],
            Divider(height: 8, color: c.cartaoBorda),
            _Rodape(resumo: r),
          ],
        ],
      ),
    );
  }
}

String _ddmm(String iso) => fmtData(iso).substring(0, 5);

String _plural(int n, String um, String varios) => n == 1 ? um : varios;

class _LinhaDia extends StatelessWidget {
  const _LinhaDia({
    required this.dia,
    required this.aberto,
    required this.aoTocar,
  });

  final ResultadoDia dia;
  final bool aberto;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final cor = corVariacao(context, dia.liquido);
    // Material próprio: o realce do InkWell fica acima do fundo do cartão
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: Key('dia-${dia.data}'),
        borderRadius: BorderRadius.circular(8),
        mouseCursor: SystemMouseCursors.click,
        hoverColor: c.texto.withValues(alpha: .08),
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text(
                _ddmm(dia.data),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      textoResultado(dia.liquido, null),
                      style: TextStyle(fontWeight: FontWeight.bold, color: cor),
                    ),
                    Text(
                      '${dia.vendas} ${_plural(dia.vendas, 'venda', 'vendas')}'
                      '${dia.dayTrade ? ' · day trade' : ''}',
                      style: TextStyle(fontSize: 12, color: c.textoSuave),
                    ),
                  ],
                ),
              ),
              Icon(
                aberto ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: c.textoSuave,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VendasDoDia extends StatelessWidget {
  const _VendasDoDia({required this.dia});

  final ResultadoDia dia;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return Padding(
      key: Key('vendas-dia-${dia.data}'),
      padding: const EdgeInsets.only(left: 12, bottom: 4),
      child: Column(
        spacing: 4,
        children: [
          for (final (i, g) in dia.grupos.indexed)
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    '${g.op.ticker} · ${g.op.qtd} un.',
                    style: TextStyle(fontSize: 12, color: c.textoSuave),
                  ),
                ),
                Text(
                  brlComSinal(dia.valores[i]),
                  style: TextStyle(
                    fontSize: 12,
                    color: corVariacao(context, dia.valores[i]),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Rodape extends StatelessWidget {
  const _Rodape({required this.resumo});

  final ResumoDias resumo;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final r = resumo;
    final dias = [
      if (r.positivos > 0)
        '${r.positivos} ${_plural(r.positivos, 'dia', 'dias')} no azul',
      if (r.negativos > 0)
        r.positivos > 0
            ? '${r.negativos} no vermelho'
            : '${r.negativos} ${_plural(r.negativos, 'dia', 'dias')} '
                  'no vermelho',
    ];
    final extremos = [
      if (r.melhor != null)
        'Melhor dia ${_ddmm(r.melhor!.data)} ${brlComSinal(r.melhor!.liquido)}',
      if (r.pior != null)
        'Pior dia ${_ddmm(r.pior!.data)} ${brlComSinal(r.pior!.liquido)}',
    ];
    final suave = TextStyle(fontSize: 12, color: c.textoSuave);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            const Expanded(
              child: Text(
                'Total do mês (após taxas)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Text(
              textoResultado(r.total, null),
              key: const Key('total-resultado-dia'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: corVariacao(context, r.total),
              ),
            ),
          ],
        ),
        Text(
          'Bruto ${brl(r.bruto)} - taxas ${brl(r.taxas)} = ${brl(r.total)}',
          key: const Key('conferencia-resultado-dia'),
          style: suave,
        ),
        if (dias.isNotEmpty) Text(dias.join(' · '), style: suave),
        if (extremos.isNotEmpty) Text(extremos.join(' · '), style: suave),
      ],
    );
  }
}
