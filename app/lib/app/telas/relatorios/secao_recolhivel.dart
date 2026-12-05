// Seção recolhível do relatório: cabeçalho tocável (título, resumo e seta) e
// conteúdo construído só quando aberta.

import 'package:flutter/material.dart';

import '../../componentes/cartao.dart';
import '../../tema/cores_app.dart';
import 'paleta_relatorio.dart';

class SecaoRecolhivel extends StatefulWidget {
  const SecaoRecolhivel({
    super.key,
    required this.id,
    required this.titulo,
    required this.construtor,
    this.resumo,
    this.aberta = false,
    this.embutida = false,
  });

  /// Base das chaves: `recolhivel-<id>`, `-cabecalho` e `-conteudo`.
  final String id;
  final String titulo;

  /// Linha de apoio ao lado do título, visível aberta ou fechada.
  final String? resumo;

  /// Estado inicial; depois disso quem manda é o toque.
  final bool aberta;

  /// Dentro de outro cartão: sem cartão nem borda próprios, só um divisor
  /// fino em cima, o cabeçalho e o conteúdo.
  final bool embutida;

  /// Só é chamado com a seção aberta.
  final WidgetBuilder construtor;

  @override
  State<SecaoRecolhivel> createState() => _SecaoRecolhivelState();
}

class _SecaoRecolhivelState extends State<SecaoRecolhivel> {
  late bool _aberta = widget.aberta;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final id = widget.id;
    final corpo = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embutida) Divider(height: 1, color: c.linha),
        Semantics(
          button: true,
          expanded: _aberta,
          label: widget.titulo,
          child: InkWell(
            key: Key('recolhivel-$id-cabecalho'),
            onTap: () => setState(() => _aberta = !_aberta),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        tituloSecao(widget.titulo),
                        if (widget.resumo case final r?)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              r,
                              style: TextStyle(
                                color: c.textoSuave,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    _aberta ? Icons.expand_less : Icons.expand_more,
                    color: c.textoSuave,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_aberta)
          Padding(
            key: Key('recolhivel-$id-conteudo'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Builder(builder: widget.construtor),
          ),
      ],
    );
    if (widget.embutida) {
      return KeyedSubtree(key: Key('recolhivel-$id'), child: corpo);
    }
    return Cartao(
      key: Key('recolhivel-$id'),
      padding: EdgeInsets.zero,
      child: corpo,
    );
  }
}
