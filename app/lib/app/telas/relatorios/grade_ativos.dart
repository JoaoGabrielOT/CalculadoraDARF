// Grade de cards compactos dos ativos do relatório (seção h): 3 colunas no
// celular; no PC, quantas couberem com cada card de pelo menos 200 px. Tocar
// no card abre o relatório completo (ativo_aberto.dart). As linhas são
// preguiçosas e cada uma tem a altura do card mais alto.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/destaques.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../componentes/cartao.dart';
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'paleta_relatorio.dart';

/// "Maioria compra", "Opiniões divididas", "Sem análise"…
String textoConsenso(Consenso c) => switch (c) {
  Consenso.compra => 'Maioria compra',
  Consenso.neutra => 'Maioria neutra',
  Consenso.venda => 'Maioria venda',
  Consenso.dividido => 'Opiniões divididas',
  Consenso.semDados => 'Sem análise',
};

class SliverGradeAtivos extends StatelessWidget {
  const SliverGradeAtivos({
    super.key,
    required this.ativos,
    required this.destaques,
    required this.aoAbrir,
  });

  /// Largura mínima do card no PC.
  static const larguraMinima = 200.0;

  /// Espaço entre os cards (na linha e entre as linhas).
  static double espaco(BuildContext context) => expandido(context) ? 12 : 8;

  /// Na ordem de exibição, já filtrados.
  final List<AtivoRelatorio> ativos;

  /// Os ativos em destaque (por identidade), calculados uma vez pelo build.
  final Set<AtivoRelatorio> destaques;

  /// Recebe a posição do ativo em [ativos].
  final void Function(int) aoAbrir;

  @override
  Widget build(BuildContext context) {
    final pc = expandido(context);
    final e = espaco(context);
    return SliverLayoutBuilder(
      builder: (context, caixa) {
        // O número de colunas no PC vem do espaço da vista, não da janela.
        final colunas = pc
            ? math.max(
                1,
                ((caixa.crossAxisExtent + e) / (larguraMinima + e)).floor(),
              )
            : 3;
        return SliverList.builder(
          itemCount: (ativos.length / colunas).ceil(),
          itemBuilder: (context, linha) => Padding(
            padding: EdgeInsets.only(bottom: e),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: e,
                children: [
                  for (var j = 0; j < colunas; j++)
                    Expanded(
                      child: switch (linha * colunas + j) {
                        final i when i < ativos.length => _CardAtivo(
                          ativos[i],
                          destaque: destaques.contains(ativos[i]),
                          detalhado: pc,
                          aoTocar: () => aoAbrir(i),
                        ),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Card de um ativo: ★ e ticker, variação do dia e o selo da leitura; no PC
/// ([detalhado]) também a empresa, o último preço e o consenso. A chave fica
/// no cartão, dentro deste invólucro sem chave: tickers repetidos não viram
/// chaves duplicadas entre irmãos.
class _CardAtivo extends StatelessWidget {
  const _CardAtivo(
    this.ativo, {
    required this.destaque,
    required this.detalhado,
    required this.aoTocar,
  });

  final AtivoRelatorio ativo;
  final bool destaque;
  final bool detalhado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final a = ativo;
    final (corFaixa, _) = PaletaRelatorio.coresLeitura(a.leitura);
    final verde = PaletaRelatorio.verdeDestaque(context);
    final preco = a.preco;
    final variacao = preco?.variacao;
    final empresa = a.empresa ?? a.descricao;
    Widget linha(String s, TextStyle estilo, {Key? key}) => Text(
      s,
      key: key,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: estilo,
    );
    // O leitor de tela ouve um rótulo só, sem a "estrela" nem as setas.
    final rotulo = [
      a.ticker,
      rotuloLeitura(a.leitura),
      if (destaque) 'em destaque',
      if (variacao != null) 'variação $variacao',
      if (detalhado) ...[
        ?empresa,
        preco?.texto ?? '—',
        textoConsenso(consensoDe(a.especialistas)),
      ],
    ].join(', ');
    return Cartao(
      key: Key('grade-${a.ticker}'),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(c.raioCartao),
        child: Material(
          type: MaterialType.transparency,
          child: Semantics(
            button: true,
            label: rotulo,
            excludeSemantics: true,
            onTap: aoTocar,
            child: InkWell(
              onTap: aoTocar,
              // A mesma marcação do cartão completo: faixa na cor da leitura e,
              // no destaque, a borda verde.
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: destaque
                      ? Border(
                          left: BorderSide(color: corFaixa, width: 5),
                          top: BorderSide(color: verde, width: 2),
                          right: BorderSide(color: verde, width: 2),
                          bottom: BorderSide(color: verde, width: 2),
                        )
                      : Border(left: BorderSide(color: corFaixa, width: 5)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    8,
                    detalhado ? 10 : 8,
                    detalhado ? 10 : 6,
                    detalhado ? 10 : 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Row(
                        children: [
                          if (destaque)
                            Padding(
                              padding: const EdgeInsets.only(right: 3),
                              child: Text(
                                '★',
                                key: Key('estrela-grade-${a.ticker}'),
                                style: TextStyle(
                                  color: verde,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          Flexible(
                            child: linha(
                              a.ticker,
                              const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (detalhado && empresa != null)
                        linha(
                          empresa,
                          TextStyle(color: c.textoSuave, fontSize: 12),
                        ),
                      if (detalhado)
                        linha(
                          preco?.texto ?? '—',
                          const TextStyle(fontSize: 13),
                        ),
                      if (variacao != null)
                        linha(
                          textoVariacao(variacao, preco!.direcao),
                          TextStyle(
                            color: corDirecao(context, preco.direcao),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      const Spacer(),
                      if (detalhado)
                        linha(
                          textoConsenso(consensoDe(a.especialistas)),
                          TextStyle(color: c.textoSuave, fontSize: 12),
                        ),
                      SeloLeitura(a.leitura),
                    ],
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
