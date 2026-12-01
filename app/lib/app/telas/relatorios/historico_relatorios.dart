// Histórico da aba Relatórios: uma linha por dia, com os selos "Abertura" e
// "Fechamento" (cada um abre aquele relatório) e o termômetro do principal do
// dia, e os filtros de período e de tipo acima dela.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../nucleo/nucleo.dart';
import '../../../nucleo/relatorios/filtros_relatorio.dart';
import '../../componentes/controles.dart';
import '../../servicos/api.dart';
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'controle_relatorios.dart';
import 'paleta_relatorio.dart';

const tituloHistorico = 'Histórico';

const textoTituloHistorico = Text(
  tituloHistorico,
  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
);

/// "Nenhum relatório[ de abertura| de fechamento][ neste período]".
String textoHistoricoVazio(int? dias, TipoRelatorio? tipo) =>
    'Nenhum relatório'
    '${tipo == null ? '' : ' de ${rotuloTipo(tipo).toLowerCase()}'}'
    '${dias == null ? '' : ' neste período'}';

/// Período e tipo, um embaixo do outro.
class FiltrosHistorico extends StatelessWidget {
  const FiltrosHistorico(this.controle, {super.key});

  final ControleRelatorios controle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      // compactos também no PC: na coluna da lista, com o ✓ os rótulos
      // quebram em duas linhas
      Segmentado<int?>(
        key: const Key('periodo-relatorios'),
        compacto: true,
        opcoes: const [
          (7, '7 dias'),
          (30, '30 dias'),
          (90, '90 dias'),
          (null, 'Todos'),
        ],
        valor: controle.periodoDias,
        aoMudar: controle.definirPeriodo,
        chaveOpcao: (dias) => Key('periodo-${dias ?? 'todos'}'),
      ),
      Segmentado<TipoRelatorio?>(
        key: const Key('tipo-relatorios'),
        compacto: true,
        opcoes: [
          (null, 'Todos'),
          for (final t in TipoRelatorio.values) (t, rotuloTipo(t)),
        ],
        valor: controle.tipoLista,
        aoMudar: controle.definirTipoLista,
        chaveOpcao: (t) => Key('tipo-${t?.name ?? 'todos'}'),
      ),
    ],
  );
}

/// Lista preguiçosa dos dias: só as linhas à vista são construídas. [antes]
/// roda antes de abrir um relatório (no celular, fecha a folha).
class ListaHistorico extends StatelessWidget {
  const ListaHistorico({
    super.key,
    required this.controle,
    required this.visao,
    this.rolagem,
    this.padding,
    this.antes,
  });

  final ControleRelatorios controle;
  final VisaoRelatorios visao;
  final ScrollController? rolagem;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? antes;

  @override
  Widget build(BuildContext context) {
    final periodo = controle.periodoDias;
    final tipo = controle.tipoLista;
    final dias = agruparPorDia(
      filtrarPorPeriodo(visao.itens, periodo, visao.hoje),
      tipo: tipo,
    );
    if (dias.isEmpty && (periodo != null || tipo != null)) {
      return ListView(
        controller: rolagem,
        padding: padding,
        children: [
          Padding(
            key: const Key('periodo-vazio'),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Text(textoHistoricoVazio(periodo, tipo)),
          ),
        ],
      );
    }
    return ListView.builder(
      controller: rolagem,
      padding: padding,
      itemCount: dias.length,
      itemBuilder: (_, n) => _LinhaDia(
        dias[n],
        nomeAberto: controle.nomeAberto,
        aoAbrir: (nome) {
          antes?.call();
          unawaited(controle.abrir(nome));
        },
      ),
    );
  }
}

/// Data por extenso, os selos dos tipos do dia e o termômetro do principal
/// nas cores da leitura. Tocar fora dos selos abre o principal.
class _LinhaDia extends StatelessWidget {
  const _LinhaDia(this.dia, {required this.nomeAberto, required this.aoAbrir});

  final DiaRelatorios dia;
  final String? nomeAberto;
  final ValueChanged<String> aoAbrir;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final principal = dia.principal;
    final t = principal.termometro;
    final aberto =
        nomeAberto != null &&
        (dia.abertura?.nome == nomeAberto ||
            dia.fechamento?.nome == nomeAberto);
    return Padding(
      key: Key('item-relatorio-${dia.data}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      // Material próprio: o fundo do item aberto fica sobre o cartão
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          selected: aberto,
          selectedColor: c.texto,
          selectedTileColor: c.navAtivo.withValues(alpha: .14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: aberto ? BorderSide(color: c.navAtivo) : BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(
            dataPorExtenso(dia.data),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tipo in TipoRelatorio.values)
                      if (dia.doTipo(tipo) case final r?)
                        _SeloTipo(
                          key: Key('selo-relatorio-${dia.data}-${tipo.name}'),
                          rotulo: rotuloTipo(tipo),
                          marcado: r.nome == nomeAberto,
                          aoTocar: () => aoAbrir(r.nome),
                        ),
                  ],
                ),
                if (t != null)
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final l in Leitura.values)
                        SeloLeitura(l, texto: contagemLeitura(l, t.de(l))),
                    ],
                  ),
              ],
            ),
          ),
          onTap: () => aoAbrir(principal.nome),
        ),
      ),
    );
  }
}

/// Selo de um tipo do dia, que abre aquele relatório; o aberto fica marcado
/// com a borda e o fundo do item aberto e o texto em negrito.
class _SeloTipo extends StatelessWidget {
  const _SeloTipo({
    super.key,
    required this.rotulo,
    required this.marcado,
    required this.aoTocar,
  });

  final String rotulo;
  final bool marcado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    // 48 dp no celular (Material/Android); no PC o ponteiro é preciso.
    final alvo = expandido(context) ? 36.0 : 48.0;
    return Semantics(
      button: true,
      selected: marcado,
      label: rotulo,
      excludeSemantics: true,
      onTap: aoTocar,
      child: Material(
        color: marcado ? c.navAtivo.withValues(alpha: .14) : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: marcado ? c.navAtivo : c.bordaCampo,
            width: marcado ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: aoTocar,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: alvo, minWidth: alvo),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                child: Text(
                  rotulo,
                  style: TextStyle(
                    color: c.texto,
                    fontSize: 13,
                    fontWeight: marcado ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
