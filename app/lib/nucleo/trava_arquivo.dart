// Exclusão mútua entre os escritores de `noticias.json`: o isolate de serviços
// do app e o engine da tarefa de segundo plano, no mesmo processo Android.
// A trava no disco (`TravaArquivo`) fica em `armazenamento_arquivos.dart`, o
// único arquivo do núcleo que acessa o disco.

/// Roda uma seção curta e síncrona sem outro escritor no meio.
abstract interface class Trava {
  Future<T> com<T>(T Function() secao);
}

/// Um só escritor (Web, testes): só roda a seção.
class TravaNula implements Trava {
  const TravaNula();

  @override
  Future<T> com<T>(T Function() secao) async => secao();
}

/// A trava não ficou livre dentro do [TravaArquivo.limite].
class TravaOcupada implements Exception {
  TravaOcupada(this.caminho);

  final String caminho;

  @override
  String toString() => 'Trava ocupada: $caminho';
}
