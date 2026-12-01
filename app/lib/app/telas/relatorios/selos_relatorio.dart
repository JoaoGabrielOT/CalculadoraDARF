// Selos do schema 2: consenso e previsão das casas, coerência com a manhã e o
// contorno de "Sem recomendação". As cores seguem o mapeamento da leitura
// (`corLeitura`): fixas no tema claro, as do tema nos escuros.

import 'package:flutter/material.dart';

import '../../../nucleo/relatorios/destaques.dart';
import '../../../nucleo/relatorios/relatorio.dart';
import 'paleta_relatorio.dart';

/// "Compra", "Manter", "Venda", "Dividido"; sem dados, o contorno
/// "Sem recomendação".
String rotuloConsenso(Consenso c) => switch (c) {
  Consenso.compra => 'Compra',
  Consenso.neutra => 'Manter',
  Consenso.venda => 'Venda',
  Consenso.dividido => 'Dividido',
  Consenso.semDados => 'Sem recomendação',
};

Leitura _leituraConsenso(Consenso c) => switch (c) {
  Consenso.compra => Leitura.positiva,
  Consenso.venda => Leitura.negativa,
  Consenso.dividido => Leitura.mista,
  Consenso.neutra || Consenso.semDados => Leitura.neutra,
};

Widget seloConsenso(Consenso c, {Key? key}) {
  final texto = rotuloConsenso(c);
  return Semantics(
    key: key,
    label: 'Consenso das casas: $texto',
    excludeSemantics: true,
    child: c == Consenso.semDados
        ? SeloContorno(texto)
        : SeloLeitura(_leituraConsenso(c), texto: texto),
  );
}

/// "▲ Subida", "▼ Queda", "■ Estável", "Previsões divididas"; sem previsão
/// (ou `sem_dados`), null.
Widget? seloPrevisao(PrevisaoConsenso? p, {Key? key}) {
  final (leitura, texto, falado) = switch (p) {
    PrevisaoConsenso.subida => (Leitura.positiva, '▲ Subida', 'subida'),
    PrevisaoConsenso.queda => (Leitura.negativa, '▼ Queda', 'queda'),
    PrevisaoConsenso.estavel => (Leitura.neutra, '■ Estável', 'estável'),
    PrevisaoConsenso.dividido => (
      Leitura.mista,
      'Previsões divididas',
      'previsões divididas',
    ),
    PrevisaoConsenso.semDados || null => (null, '', ''),
  };
  if (leitura == null) return null;
  return Semantics(
    key: key,
    label: 'Previsão das casas: $falado',
    excludeSemantics: true,
    child: SeloLeitura(leitura, texto: texto),
  );
}

/// "Coerente", "Não coerente" ou "Inconclusivo".
Widget seloCoerencia(Coerencia c, {Key? key}) {
  final (leitura, texto) = switch (c) {
    Coerencia.sim => (Leitura.positiva, 'Coerente'),
    Coerencia.nao => (Leitura.negativa, 'Não coerente'),
    Coerencia.inconclusivo => (Leitura.neutra, 'Inconclusivo'),
  };
  return Semantics(
    key: key,
    label: 'Comparação com a manhã: $texto',
    excludeSemantics: true,
    child: SeloLeitura(leitura, texto: texto),
  );
}

/// Selo sem fundo, com borda de 1 px na cor neutra; mesmo tamanho do `Selo`
/// (a borda sai do espaçamento interno).
class SeloContorno extends StatelessWidget {
  const SeloContorno(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final cor = corLeitura(context, Leitura.neutra);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: cor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          texto,
          style: TextStyle(
            color: cor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// "▲" subida, "▼" queda, "■" estável; sem direção, "".
String setaPrevista(DirecaoPrevista? d) => switch (d) {
  DirecaoPrevista.subida => '▲',
  DirecaoPrevista.queda => '▼',
  DirecaoPrevista.estavel => '■',
  null => '',
};

/// Cor da seta: a da leitura equivalente.
Color corPrevista(BuildContext context, DirecaoPrevista d) =>
    corLeitura(context, switch (d) {
      DirecaoPrevista.subida => Leitura.positiva,
      DirecaoPrevista.queda => Leitura.negativa,
      DirecaoPrevista.estavel => Leitura.neutra,
    });

/// Seta colorida da direção prevista, com o nome para o leitor de tela.
class SetaPrevista extends StatelessWidget {
  const SetaPrevista(this.direcao, {super.key, this.tamanho = 13});

  final DirecaoPrevista direcao;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        'Direção prevista: ${switch (direcao) {
          DirecaoPrevista.subida => 'subida',
          DirecaoPrevista.queda => 'queda',
          DirecaoPrevista.estavel => 'estável',
        }}',
    excludeSemantics: true,
    child: Text(
      setaPrevista(direcao),
      style: TextStyle(
        color: corPrevista(context, direcao),
        fontSize: tamanho,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

String rotuloTipoPrevisao(TipoPrevisao t) => switch (t) {
  TipoPrevisao.precoAlvo => 'Preço-alvo',
  TipoPrevisao.analiseTecnica => 'Análise técnica',
  TipoPrevisao.projecaoResultado => 'Projeção de resultado',
  TipoPrevisao.comentario => 'Comentário',
};
