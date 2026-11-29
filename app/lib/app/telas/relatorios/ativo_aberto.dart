// Relatório completo de um ativo, aberto pela grade: no celular em tela cheia
// com "voltar"; no PC numa janela grande (Esc fecha, ← → navegam). ‹ › passam
// pelos ativos na ordem e com os filtros da grade.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../componentes/controles.dart' show BotaoIcone;
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'cartao_ativo.dart';

/// Abre `ativos[indice]`; ‹ › andam por [ativos].
Future<void> abrirAtivo(
  BuildContext context, {
  required List<AtivoRelatorio> ativos,
  required int indice,
  required void Function(Uri) aoAbrirLink,
}) {
  final pc = expandido(context);
  Widget pagina(BuildContext _) => AtivoAberto(
    ativos: ativos,
    indice: indice,
    aoAbrirLink: aoAbrirLink,
    janela: pc,
  );
  if (pc) return showDialog<void>(context: context, builder: pagina);
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: pagina));
}

class AtivoAberto extends StatefulWidget {
  const AtivoAberto({
    super.key,
    required this.ativos,
    required this.indice,
    required this.aoAbrirLink,
    required this.janela,
  });

  final List<AtivoRelatorio> ativos;
  final int indice;
  final void Function(Uri) aoAbrirLink;

  /// PC: janela sobre a tela; senão, tela cheia com a barra e o "voltar".
  final bool janela;

  @override
  State<AtivoAberto> createState() => _EstadoAtivoAberto();
}

class _EstadoAtivoAberto extends State<AtivoAberto> {
  late int _i = widget.indice;

  /// Foco do corpo da janela, onde ← → valem.
  final _foco = FocusNode(debugLabel: 'relatorio-ativo');

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  /// O foco volta ao corpo: o botão da ponta pode ter ficado desabilitado.
  void _ir(int delta) {
    setState(() => _i += delta);
    if (widget.janela) _foco.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final a = widget.ativos[_i];
    final anterior = _i > 0 ? () => _ir(-1) : null;
    final proximo = _i < widget.ativos.length - 1 ? () => _ir(1) : null;
    final setas = [
      BotaoIcone(
        key: const Key('ativo-anterior'),
        icone: Icons.chevron_left,
        tooltip: 'Ativo anterior',
        onPressed: anterior,
      ),
      BotaoIcone(
        key: const Key('ativo-proximo'),
        icone: Icons.chevron_right,
        tooltip: 'Próximo ativo',
        onPressed: proximo,
      ),
    ];
    final empresa = a.empresa ?? a.descricao;
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          a.ticker,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (empresa != null)
          Text(
            empresa,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c.textoSuave, fontSize: 13),
          ),
      ],
    );
    // Com a chave do ativo, a rolagem volta ao topo ao trocar de ativo; o
    // cartão novo começa na aba Relatório (os gráficos só ao tocar).
    final corpo = SingleChildScrollView(
      key: ObjectKey(a),
      padding: EdgeInsets.all(widget.janela ? 16 : 12),
      child: CartaoAtivo(
        a,
        aoAbrirLink: widget.aoAbrirLink,
        mostrarTicker: false,
      ),
    );
    if (!widget.janela) {
      return Scaffold(
        key: const Key('relatorio-ativo'),
        appBar: AppBar(
          title: titulo,
          titleSpacing: 0,
          actions: [...setas, const SizedBox(width: 4)],
        ),
        body: corpo,
      );
    }
    final tela = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      clipBehavior: Clip.antiAlias,
      // ← → chegam como a intenção padrão de foco direcional do app: aqui
      // passam de ativo (sem `services.dart`, que fica em plataforma/).
      child: Actions(
        actions: {
          DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
            onInvoke: (i) => switch (i.direction) {
              TraversalDirection.left => anterior?.call(),
              TraversalDirection.right => proximo?.call(),
              _ => null,
            },
          ),
        },
        child: Focus(
          focusNode: _foco,
          autofocus: true,
          child: SizedBox(
            key: const Key('relatorio-ativo'),
            width: math.min(960, tela.width - 80),
            height: tela.height - 48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                  child: Row(
                    children: [
                      Expanded(child: titulo),
                      ...setas,
                      const SizedBox(width: 4),
                      BotaoIcone(
                        key: const Key('ativo-fechar'),
                        icone: Icons.close,
                        tooltip: 'Fechar',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: c.linha),
                Expanded(child: corpo),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
