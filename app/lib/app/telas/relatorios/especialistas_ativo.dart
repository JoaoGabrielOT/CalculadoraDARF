// Peças do campo "O que dizem os especialistas" do cartão: caixa do guia para
// leigos, régua dos alvos (ou a comparação preço × alvo médio em texto),
// sub-cartão por casa e as mudanças recentes.
// Cada peça tem a chave no próprio widget, dentro de um invólucro sem chave:
// tickers repetidos não viram chaves duplicadas entre irmãos.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/destaques.dart';
import '../../../nucleo/relatorios/guia.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import '../../tema/cores_app.dart';
import 'paleta_relatorio.dart';
import 'selos_relatorio.dart';

/// Explicação do preço-alvo no topo da aba.
const textoExplicacaoPrecoAlvo =
    'Preço-alvo é quanto a casa acha que a ação vai valer no prazo indicado '
    '(em geral 12 meses). Não é preço para comprar nem para vender.';

class ExplicacaoPrecoAlvo extends StatelessWidget {
  const ExplicacaoPrecoAlvo({super.key});

  @override
  Widget build(BuildContext context) => caixaRelatorio(
    key: const Key('explicacao-preco-alvo'),
    fundo: PaletaRelatorio.azulFundoDe(context),
    child: Text(
      textoExplicacaoPrecoAlvo,
      style: TextStyle(
        color: PaletaRelatorio.azulTextoDe(context),
        fontSize: 13,
      ),
    ),
  );
}

class GuiaAtivo extends StatelessWidget {
  const GuiaAtivo(this.ticker, this.texto, {super.key});

  final String ticker;
  final String texto;

  @override
  Widget build(BuildContext context) => caixaRelatorio(
    key: Key('guia-$ticker'),
    fundo: PaletaRelatorio.azulFundoDe(context),
    child: Text(
      texto,
      style: TextStyle(
        color: PaletaRelatorio.azulTextoDe(context),
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// "Último preço" | "Alvo médio" com o potencial em selo, e a faixa embaixo.
/// [precoUltimo] é o texto do preço do ativo, usado se faltar a referência.
class ComparacaoAlvo extends StatelessWidget {
  const ComparacaoAlvo(this.ticker, this.esp, this.precoUltimo, {super.key});

  final String ticker;
  final Especialistas esp;
  final String precoUltimo;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final faixa = _textoFaixa(esp);
    final potencial = esp.potencialMedio;
    Widget coluna(String rotulo, List<Widget> filhos) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Text(
            rotulo,
            style: TextStyle(
              color: c.textoSuave,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          ...filhos,
        ],
      ),
    );
    const valor = TextStyle(fontSize: 15, fontWeight: FontWeight.bold);
    return Column(
      key: Key('comparacao-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            coluna('Último preço', [
              Text(esp.precoReferencia ?? precoUltimo, style: valor),
            ]),
            coluna('Alvo médio', [
              Text(esp.alvoMedio!, style: valor),
              if (potencial != null) _SeloPotencial(potencial),
            ]),
          ],
        ),
        if (faixa != null)
          Text(faixa, style: TextStyle(color: c.textoSuave, fontSize: 12)),
      ],
    );
  }
}

class _SeloPotencial extends StatelessWidget {
  const _SeloPotencial(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = texto.trim();
    final leitura = t.startsWith('+')
        ? Leitura.positiva
        : (t.startsWith('-') || t.startsWith('−')
              ? Leitura.negativa
              : Leitura.neutra);
    return Align(
      alignment: Alignment.centerLeft,
      child: SeloLeitura(leitura, texto: texto),
    );
  }
}

/// "Faixa dos alvos: A a B" (ou só A, quando iguais); sem os dois, null.
String? _textoFaixa(Especialistas esp) {
  final min = esp.alvoMin, max = esp.alvoMax;
  if (min == null || max == null) return null;
  return min == max ? 'Faixa dos alvos: $min' : 'Faixa dos alvos: $min a $max';
}

/// Régua dos alvos: os mesmos textos da comparação ("Último preço", "Alvo
/// médio" com o potencial, "Faixa dos alvos") e, entre eles, a faixa
/// mín–máx desenhada com os marcadores do preço e do alvo médio.
class ReguaAlvos extends StatelessWidget {
  const ReguaAlvos(
    this.ticker,
    this.especialistas, {
    super.key,
    this.precoAtual,
    this.precoTexto = '—',
  });

  final String ticker;
  final Especialistas especialistas;

  /// Valor do preço do ativo, usado se faltar a referência das casas.
  final double? precoAtual;

  /// Texto do preço do ativo, mostrado se faltar o da referência.
  final String precoTexto;

  /// Preço, mínimo, médio e máximo viram número, com mínimo ≤ máximo.
  static bool desenhavel(Especialistas e, double? precoAtual) {
    final min = e.alvoMinValor, max = e.alvoMaxValor;
    return (e.precoReferenciaValor ?? precoAtual) != null &&
        e.alvoMedioValor != null &&
        min != null &&
        max != null &&
        min <= max;
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final esp = especialistas;
    final preco = esp.precoReferenciaValor ?? precoAtual;
    final medio = esp.alvoMedioValor;
    if (preco == null || medio == null || !desenhavel(esp, precoAtual)) {
      return const SizedBox.shrink();
    }
    final corAlvo = corLeitura(
      context,
      medio > preco
          ? Leitura.positiva
          : (medio < preco ? Leitura.negativa : Leitura.neutra),
    );
    final corFaixa = corLeitura(context, Leitura.neutra).withValues(alpha: .5);
    final potencial = esp.potencialMedio;
    final faixa = _textoFaixa(esp);
    const valor = TextStyle(fontSize: 15, fontWeight: FontWeight.bold);
    final rotulo = TextStyle(
      color: c.textoSuave,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    Widget coluna(Widget marca, String texto, List<Widget> filhos) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Row(
            spacing: 6,
            children: [
              marca,
              Flexible(child: Text(texto, style: rotulo)),
            ],
          ),
          ...filhos,
        ],
      ),
    );
    return Column(
      key: Key('regua-$ticker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            coluna(_MarcaPreco(c.texto, altura: 12), 'Último preço', [
              Text(esp.precoReferencia ?? precoTexto, style: valor),
            ]),
            coluna(_MarcaAlvo(corAlvo, c.cartao, tamanho: 10), 'Alvo médio', [
              Text(esp.alvoMedio ?? '—', style: valor),
              if (potencial != null) _SeloPotencial(potencial),
            ]),
          ],
        ),
        ExcludeSemantics(
          child: _BarraAlvos(
            ticker: ticker,
            preco: preco,
            medio: medio,
            min: esp.alvoMinValor!,
            max: esp.alvoMaxValor!,
            corPreco: c.texto,
            corAlvo: corAlvo,
            corFaixa: corFaixa,
            corTrilho: c.linha,
            corBorda: c.cartao,
          ),
        ),
        if (faixa != null)
          Row(
            spacing: 6,
            children: [
              Container(
                width: 14,
                height: 6,
                decoration: BoxDecoration(
                  color: corFaixa,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Flexible(
                child: Text(
                  faixa,
                  style: TextStyle(color: c.textoSuave, fontSize: 12),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Traço vertical do preço.
class _MarcaPreco extends StatelessWidget {
  const _MarcaPreco(this.cor, {super.key, required this.altura});

  final Color cor;
  final double altura;

  @override
  Widget build(BuildContext context) => Container(
    width: 3,
    height: altura,
    decoration: BoxDecoration(
      color: cor,
      borderRadius: BorderRadius.circular(1.5),
    ),
  );
}

/// Bolinha do alvo médio, com a borda na cor do cartão.
class _MarcaAlvo extends StatelessWidget {
  const _MarcaAlvo(this.cor, this.borda, {super.key, required this.tamanho});

  final Color cor;
  final Color borda;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    decoration: BoxDecoration(
      color: cor,
      shape: BoxShape.circle,
      border: Border.all(color: borda, width: 2),
    ),
  );
}

class _BarraAlvos extends StatelessWidget {
  const _BarraAlvos({
    required this.ticker,
    required this.preco,
    required this.medio,
    required this.min,
    required this.max,
    required this.corPreco,
    required this.corAlvo,
    required this.corFaixa,
    required this.corTrilho,
    required this.corBorda,
  });

  /// Margem das pontas: os marcadores não saem da caixa.
  static const _margem = 8.0;
  static const _altura = 24.0;

  final String ticker;
  final double preco, medio, min, max;
  final Color corPreco, corAlvo, corFaixa, corTrilho, corBorda;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, caixa) {
      final largura = caixa.maxWidth - 2 * _margem;
      // preço e alvo médio também entram no intervalo: nenhum marcador sai
      final lo = [preco, medio, min].reduce((a, b) => a < b ? a : b);
      final hi = [preco, medio, max].reduce((a, b) => a > b ? a : b);
      final extensao = hi - lo;
      // Tudo no mesmo valor: os marcadores no meio.
      double x(double v) =>
          _margem + (extensao == 0 ? .5 : (v - lo) / extensao) * largura;
      final xMin = x(min), xMax = x(max);
      final larguraFaixa = xMax - xMin < 4 ? 4.0 : xMax - xMin;
      return SizedBox(
        height: _altura,
        child: Stack(
          children: [
            Positioned(
              left: _margem,
              right: _margem,
              top: _altura / 2 - 2,
              height: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: corTrilho,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Positioned(
              left: (xMin + xMax - larguraFaixa) / 2,
              width: larguraFaixa,
              top: _altura / 2 - 4,
              height: 8,
              child: DecoratedBox(
                key: Key('regua-faixa-$ticker'),
                decoration: BoxDecoration(
                  color: corFaixa,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Positioned(
              left: x(preco) - 1.5,
              top: 2,
              child: _MarcaPreco(
                corPreco,
                key: Key('regua-preco-$ticker'),
                altura: _altura - 4,
              ),
            ),
            Positioned(
              left: x(medio) - 8,
              top: _altura / 2 - 8,
              child: _MarcaAlvo(
                corAlvo,
                corBorda,
                key: Key('regua-alvo-$ticker'),
                tamanho: 16,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// `mudancasRecentes` numa caixa âmbar, como lista.
class MudancasRecentes extends StatelessWidget {
  const MudancasRecentes(this.ticker, this.itens, {super.key});

  final String ticker;
  final List<String> itens;

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) return const SizedBox.shrink();
    const estilo = TextStyle(
      color: PaletaRelatorio.textoCaixa,
      fontSize: 13,
      height: 1.35,
    );
    return caixaRelatorio(
      key: Key('mudancas-$ticker'),
      fundo: PaletaRelatorio.ambarFundo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            'Mudanças recentes',
            style: estilo.copyWith(fontWeight: FontWeight.bold),
          ),
          for (final s in itens)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                const Text('•', style: estilo),
                Expanded(child: Text(s, style: estilo)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Item com `fraseGuia` ou `motivo` ganha sub-cartão.
bool itemComGuia(ItemEspecialista i) => i.fraseGuia != null || i.motivo != null;

class CasaEspecialista extends StatelessWidget {
  const CasaEspecialista(
    this.ticker,
    this.indice,
    this.item, {
    super.key,
    required this.aoAbrirLink,
  });

  final String ticker;
  final int indice;
  final ItemEspecialista item;
  final void Function(Uri) aoAbrirLink;

  @override
  Widget build(BuildContext context) {
    final c = CoresApp.de(context);
    final i = item;
    final voto = votoDoItem(i);
    final frase = i.fraseGuia == null
        ? null
        : fraseSemMotivo(i.fraseGuia!, i.motivo);
    // Sem a frase do guia, a recomendação, o alvo e o potencial da linha antiga.
    final linhaAntiga = i.fraseGuia != null
        ? ''
        : juntar([
            i.recomendacao,
            if (i.precoAlvo case final p?) 'alvo $p',
            i.potencial,
          ]);
    return DecoratedBox(
      key: Key('casa-$ticker-$indice'),
      decoration: BoxDecoration(
        border: Border.all(color: c.cartaoBorda),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (voto != null) seloVoto(voto),
                if (i.casa case final casa?)
                  Text(
                    casa,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (i.analista case final a?)
                  Text(a, style: TextStyle(color: c.textoSuave, fontSize: 12)),
                if (i.direcaoEsperada case final d?) SetaPrevista(d),
                if (i.data case final d?)
                  Text(
                    dataCurta(d),
                    style: TextStyle(color: c.textoSuave, fontSize: 12),
                  ),
              ],
            ),
            if (linhaAntiga.isNotEmpty)
              Text(
                linhaAntiga,
                style: TextStyle(color: c.textoSuave, fontSize: 12),
              ),
            if (frase != null && frase.isNotEmpty)
              Text(frase, style: const TextStyle(fontSize: 13, height: 1.35)),
            if (i.motivo case final m?)
              Text(
                'Motivo: $m',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  fontStyle: FontStyle.italic,
                  color: c.textoSuave,
                ),
              ),
            if (linkSeguro(i.url) != null)
              LinkRelatorio(
                texto: 'Ver fonte',
                url: i.url,
                aoAbrir: aoAbrirLink,
              ),
          ],
        ),
      ),
    );
  }
}

/// Selo da classificação de uma casa.
Widget seloVoto(Consenso v) => switch (v) {
  Consenso.compra => const SeloLeitura(Leitura.positiva, texto: 'Compra'),
  Consenso.venda => const SeloLeitura(Leitura.negativa, texto: 'Venda'),
  Consenso.neutra => const SeloLeitura(Leitura.neutra, texto: 'Manter'),
  _ => const SeloLeitura(Leitura.neutra, texto: 'Sem classificação'),
};
