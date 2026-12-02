// Peças de trading compartilhadas: chip de alerta por código (cores
// legíveis nos quatro temas), selo de tendência das médias e cor da faixa de
// IFR.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/relatorio.dart';
import '../../../nucleo/relatorios/trading.dart';
import '../../componentes/controles.dart' show Selo;
import '../../tema/cores_app.dart';
import '../../tema/layout.dart';
import 'paleta_relatorio.dart';

/// Razão de contraste WCAG entre [a] e [b] (de 1 a 21).
double razaoContraste(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final claro = la > lb ? la : lb, escuro = la > lb ? lb : la;
  return (claro + 0.05) / (escuro + 0.05);
}

/// A [cor] se ela já tem [minimo]:1 contra [fundo]; senão a mesma cor com a
/// luminosidade (HSL) mudada em passos de 0,02, mais clara em fundo escuro e
/// mais escura em fundo claro, até passar.
Color garantirContraste(Color cor, Color fundo, {double minimo = 4.5}) {
  if (razaoContraste(cor, fundo) >= minimo) return cor;
  final hsl = HSLColor.fromColor(cor);
  final passo = fundo.computeLuminance() < 0.5 ? 0.02 : -0.02;
  var l = hsl.lightness;
  var atual = cor;
  while (l > 0 && l < 1 && razaoContraste(atual, fundo) < minimo) {
    l = (l + passo).clamp(0.0, 1.0);
    atual = hsl.withLightness(l).toColor();
  }
  return atual;
}

/// A superfície em que o chip aparece: o cartão sobre o fundo (no tema
/// Moderno o cartão é translúcido).
Color _superficie(CoresApp c) => Color.alphaBlend(c.cartao, c.fundo);

/// Cor do tom do alerta. No tema claro, as fixas da paleta; nos escuros, as
/// do tema (aviso, texto suave, alta, queda) e três azul, roxo e ciano
/// próprios; sempre com contraste de 4,5:1 contra o cartão.
Color corDoTom(BuildContext context, TomAlerta tom) {
  final c = CoresApp.de(context);
  final escuro = Theme.of(context).brightness == Brightness.dark;
  final base = switch (tom) {
    TomAlerta.ambar => escuro ? c.aviso : const Color(0xFFB06000),
    TomAlerta.azul =>
      escuro ? const Color(0xFF8AB4F8) : const Color(0xFF174EA6),
    TomAlerta.roxo =>
      escuro ? const Color(0xFFC9A3F0) : const Color(0xFF6A3FA0),
    TomAlerta.cinza => escuro ? c.textoSuave : const Color(0xFF5F6368),
    TomAlerta.verde => escuro ? c.alta : const Color(0xFF1B7F3B),
    TomAlerta.ciano =>
      escuro ? const Color(0xFF7FD7EB) : const Color(0xFF00677C),
    TomAlerta.vermelho => escuro ? c.queda : const Color(0xFFB3261E),
  };
  return garantirContraste(base, _superficie(c));
}

/// Chip em contorno com o rótulo curto do código do alerta; o texto completo
/// vai na dica e no `Semantics`.
class ChipAlerta extends StatelessWidget {
  const ChipAlerta({
    super.key,
    required this.codigo,
    this.texto,
    this.rotulo,
    this.aoTocar,
  });

  final int codigo;
  final String? texto;

  /// Troca o rótulo padrão do código.
  final String? rotulo;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final cor = corDoTom(context, tomDoAlerta(codigo));
    final nome = rotulo ?? rotuloAlerta(codigo);
    final completo = texto != null && texto!.trim().isNotEmpty ? texto : null;
    Widget chip = Material(
      color: Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: cor)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: aoTocar,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: expandido(context) ? 32 : 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (completo != null) chip = Tooltip(message: completo, child: chip);
    return Semantics(
      button: aoTocar != null,
      label: completo == null ? nome : '$nome: $completo',
      excludeSemantics: true,
      onTap: aoTocar,
      child: chip,
    );
  }
}

/// "↗ Alta", "↘ Baixa" ou "→ Lateral" na cor da leitura equivalente.
Widget seloTendencia(TendenciaMedias t, {Key? key}) {
  final (leitura, texto, falado) = switch (t) {
    TendenciaMedias.alta => (Leitura.positiva, '↗ Alta', 'alta'),
    TendenciaMedias.baixa => (Leitura.negativa, '↘ Baixa', 'baixa'),
    TendenciaMedias.lateral => (Leitura.neutra, '→ Lateral', 'lateral'),
  };
  return Semantics(
    key: key,
    label: 'Tendência de $falado',
    excludeSemantics: true,
    child: Builder(
      builder: (context) =>
          Selo(texto: texto, cor: corLeitura(context, leitura)),
    ),
  );
}

/// Sobrevendido na cor positiva, sobrecomprado na negativa, neutro na neutra.
Color corFaixaIfr(BuildContext context, FaixaIfr f) =>
    corLeitura(context, switch (f) {
      FaixaIfr.sobrevendido => Leitura.positiva,
      FaixaIfr.neutro => Leitura.neutra,
      FaixaIfr.sobrecomprado => Leitura.negativa,
    });
