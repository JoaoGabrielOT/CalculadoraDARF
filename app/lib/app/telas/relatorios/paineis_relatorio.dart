// Blocos de topo do schema 2 na vista: os painéis "Consenso das casas" e
// "Previsões das casas" (grupos de chips de ticker; o toque abre o ativo),
// a agenda do dia e o glossário (diálogo no PC, folha no celular). Grupo
// vazio some; painel todo vazio some.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/destaques.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../componentes/cartao.dart';
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'paleta_relatorio.dart';
import 'selos_relatorio.dart';

/// Um grupo do painel: sufixo da chave do chip, selo do título e tickers.
typedef _Grupo = (String chave, Widget titulo, List<String> tickers);

class PaineisRelatorio extends StatelessWidget {
  const PaineisRelatorio({
    super.key,
    this.especialistas,
    this.previsoes,
    required this.ativos,
    required this.aoAbrir,
  });

  final PainelEspecialistas? especialistas;
  final PainelPrevisoes? previsoes;

  /// Na ordem de exibição, sem filtros: o índice vai para [aoAbrir].
  final List<AtivoRelatorio> ativos;
  final void Function(int indice) aoAbrir;

  /// Algum dos dois painéis tem ticker.
  static bool temConteudo(PainelEspecialistas? e, PainelPrevisoes? p) =>
      (e != null && !e.vazio) || (p != null && !p.vazio);

  @override
  Widget build(BuildContext context) {
    final indices = <String, int>{};
    for (final (i, a) in ativos.indexed) {
      indices.putIfAbsent(a.ticker, () => i);
    }
    final e = especialistas, p = previsoes;
    final paineis = [
      if (e != null && !e.vazio)
        _Painel(
          'Consenso das casas',
          [
            ('compra', seloConsenso(Consenso.compra), e.compra),
            ('neutra', seloConsenso(Consenso.neutra), e.neutra),
            ('venda', seloConsenso(Consenso.venda), e.venda),
            ('dividido', seloConsenso(Consenso.dividido), e.dividido),
            ('sem-dados', seloConsenso(Consenso.semDados), e.semDados),
          ],
          indices,
          aoAbrir,
        ),
      if (p != null && !p.vazio)
        _Painel(
          'Previsões das casas',
          [
            (
              'subida',
              const SeloLeitura(Leitura.positiva, texto: '▲ Subida'),
              p.subida,
            ),
            (
              'queda',
              const SeloLeitura(Leitura.negativa, texto: '▼ Queda'),
              p.queda,
            ),
            (
              'estavel',
              const SeloLeitura(Leitura.neutra, texto: '■ Estável'),
              p.estavel,
            ),
            (
              'divididas',
              const SeloLeitura(Leitura.mista, texto: 'Divididas'),
              p.dividido,
            ),
            ('sem-previsao', const SeloContorno('Sem previsão'), p.semDados),
          ],
          indices,
          aoAbrir,
        ),
    ];
    return KeyedSubtree(
      key: const Key('secao-paineis'),
      child: LayoutBuilder(
        builder: (context, caixa) =>
            paineis.length == 2 && caixa.maxWidth >= 720
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [for (final w in paineis) Expanded(child: w)],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: paineis,
              ),
      ),
    );
  }
}

class _Painel extends StatelessWidget {
  const _Painel(this.titulo, this.grupos, this.indices, this.aoAbrir);

  final String titulo;
  final List<_Grupo> grupos;
  final Map<String, int> indices;
  final void Function(int indice) aoAbrir;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      tituloSecao(titulo),
      Cartao(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            for (final (chave, selo, tickers) in grupos)
              if (tickers.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    selo,
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tk in tickers)
                          _ChipPainel('$chave-$tk', tk, switch (indices[tk]) {
                            final i? => () => aoAbrir(i),
                            null => null,
                          }),
                      ],
                    ),
                  ],
                ),
          ],
        ),
      ),
    ],
  );
}

/// A chave fica no chip, dentro deste invólucro sem chave: tickers repetidos
/// não viram chaves duplicadas entre irmãos.
class _ChipPainel extends StatelessWidget {
  const _ChipPainel(this.chave, this.ticker, this.aoTocar);

  final String chave;
  final String ticker;

  /// null: o ticker não está nos ativos (chip sem toque).
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => ChipFiltro(
    key: Key('painel-$chave'),
    rotulo: ticker,
    selecionado: false,
    aoTocar: aoTocar,
  );
}

/// "Agenda de hoje" na abertura, "Agenda do próximo pregão" no fechamento:
/// horário, evento e os ativos citados.
class AgendaRelatorio extends StatelessWidget {
  const AgendaRelatorio(this.agenda, {super.key, required this.tipo});

  final List<EventoAgenda> agenda;
  final TipoRelatorio tipo;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    return Column(
      key: const Key('secao-agenda'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        tituloSecao(
          tipo == TipoRelatorio.fechamento
              ? 'Agenda do próximo pregão'
              : 'Agenda de hoje',
        ),
        Cartao(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (final e in agenda)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    SizedBox(
                      width: 48,
                      child: Text(
                        e.horario ?? '—',
                        style: TextStyle(
                          color: e.horario == null ? c.textoSuave : null,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          if (e.evento case final s?)
                            Text(s, style: const TextStyle(fontSize: 13)),
                          if (e.ativos.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final tk in e.ativos) Pilula(texto: tk),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lista do glossário: termo em negrito e a explicação embaixo.
class ConteudoGlossario extends StatelessWidget {
  const ConteudoGlossario(this.termos, {super.key});

  final List<TermoGlossario> termos;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('glossario'),
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [
      for (final t in termos)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              t.termo,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            if (t.explicacao case final s?)
              Text(s, style: const TextStyle(fontSize: 13, height: 1.35)),
          ],
        ),
    ],
  );
}

/// Diálogo no PC, folha inferior no celular.
Future<void> abrirGlossario(BuildContext context, List<TermoGlossario> termos) {
  if (expandido(context)) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Glossário'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(child: ConteudoGlossario(termos)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .6,
      minChildSize: .3,
      maxChildSize: .9,
      builder: (_, rolagem) => ListView(
        controller: rolagem,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          tituloSecao('Glossário'),
          const SizedBox(height: 12),
          ConteudoGlossario(termos),
        ],
      ),
    ),
  );
}
