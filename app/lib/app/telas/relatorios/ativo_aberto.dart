// Relatório completo de um ativo, aberto pela grade: no celular em tela cheia
// com "voltar"; no PC numa janela grande (Esc fecha, ← → navegam). ‹ › e o
// gesto de deslizar passam pelos ativos na ordem e com os filtros da grade;
// "Ver no Radar" fecha o relatório e abre o ativo na aba Radar.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../componentes/controles.dart' show BotaoIcone, BotaoSecundario;
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'cartao_ativo.dart';

/// Abre `ativos[indice]`; ‹ › andam por [ativos].
Future<void> abrirAtivo(
  BuildContext context, {
  required List<AtivoRelatorio> ativos,
  required int indice,
  required void Function(Uri) aoAbrirLink,
  void Function(AtivoRelatorio)? aoVerNoRadar,
  TipoRelatorio tipoRelatorio = TipoRelatorio.abertura,
}) {
  final pc = expandido(context);
  Widget pagina(BuildContext _) => AtivoAberto(
    ativos: ativos,
    indice: indice,
    aoAbrirLink: aoAbrirLink,
    aoVerNoRadar: aoVerNoRadar,
    janela: pc,
    tipoRelatorio: tipoRelatorio,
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
    this.aoVerNoRadar,
    this.tipoRelatorio = TipoRelatorio.abertura,
  });

  final List<AtivoRelatorio> ativos;
  final int indice;
  final void Function(Uri) aoAbrirLink;

  /// Pede o ativo à aba Radar, depois de fechar o relatório; null = sem o
  /// botão.
  final void Function(AtivoRelatorio)? aoVerNoRadar;

  /// PC: janela sobre a tela; senão, tela cheia com a barra e o "voltar".
  final bool janela;

  /// Do relatório de origem (rótulo do pré-mercado ou do after-hours).
  final TipoRelatorio tipoRelatorio;

  @override
  State<AtivoAberto> createState() => _EstadoAtivoAberto();
}

class _EstadoAtivoAberto extends State<AtivoAberto> {
  late int _i = widget.indice;

  /// Uma página por ativo: o gesto de deslizar e ‹ › andam pelas mesmas.
  late final _paginas = PageController(initialPage: widget.indice);

  /// Foco do corpo da janela, onde ← → valem.
  final _foco = FocusNode(debugLabel: 'relatorio-ativo');

  @override
  void dispose() {
    _paginas.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// O título acompanha na hora; a página desliza até lá. O foco volta ao
  /// corpo: o botão da ponta pode ter ficado desabilitado.
  void _ir(int delta) {
    final destino = (_i + delta).clamp(0, widget.ativos.length - 1);
    setState(() => _i = destino);
    unawaited(
      _paginas.animateToPage(
        destino,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
    if (widget.janela) _foco.requestFocus();
  }

  /// Nada fica por cima da aba Radar: fecha o relatório antes do pedido.
  void _verNoRadar(AtivoRelatorio a) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    widget.aoVerNoRadar!(a);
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
    // Cada página tem a própria rolagem, que começa no topo (sem o controle
    // primário, que as duas páginas do gesto dividiriam); só a página na tela
    // (e a vizinha durante o gesto) é construída, e o cartão começa na aba
    // Relatório (os gráficos só ao tocar).
    final corpo = PageView.builder(
      key: const Key('ativo-paginas'),
      controller: _paginas,
      itemCount: widget.ativos.length,
      onPageChanged: (i) => setState(() => _i = i),
      itemBuilder: (_, i) => SingleChildScrollView(
        primary: false,
        padding: EdgeInsets.all(widget.janela ? 16 : 12),
        child: CartaoAtivo(
          widget.ativos[i],
          aoAbrirLink: widget.aoAbrirLink,
          mostrarTicker: false,
          tipoRelatorio: widget.tipoRelatorio,
        ),
      ),
    );
    final radar = widget.aoVerNoRadar == null
        ? null
        : widget.janela
        ? BotaoSecundario(
            key: const Key('ativo-radar'),
            icone: Icons.show_chart,
            rotulo: 'Ver no Radar',
            compacto: true,
            onPressed: () => _verNoRadar(a),
          )
        : BotaoIcone(
            key: const Key('ativo-radar'),
            icone: Icons.show_chart,
            tooltip: 'Ver no Radar',
            onPressed: () => _verNoRadar(a),
          );
    if (!widget.janela) {
      return Scaffold(
        key: const Key('relatorio-ativo'),
        appBar: AppBar(
          title: titulo,
          titleSpacing: 0,
          actions: [?radar, ...setas, const SizedBox(width: 4)],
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
                      if (radar != null) ...[radar, const SizedBox(width: 8)],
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
