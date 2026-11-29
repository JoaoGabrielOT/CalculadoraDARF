import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'armazenamento.dart';
import 'trava_arquivo.dart';

/// Arquivos numa pasta do disco, em UTF-8 sem BOM. A gravação vai para um
/// `.tmp` e é renomeada, para nunca deixar um arquivo pela metade.
class ArmazenamentoArquivos implements Armazenamento {
  ArmazenamentoArquivos(this.pasta);

  final String pasta;

  File _arquivo(String nome) {
    if (nome.startsWith('/') ||
        nome.startsWith('\\') ||
        RegExp(r'^[A-Za-z]:').hasMatch(nome) ||
        nome.split(RegExp(r'[/\\]')).contains('..')) {
      throw ArgumentError.value(nome, 'nome', 'fora da pasta do app');
    }
    return File('$pasta${Platform.pathSeparator}$nome');
  }

  @override
  String? ler(String nome) {
    final arquivo = _arquivo(nome);
    if (!arquivo.existsSync()) return null;
    return utf8.decode(arquivo.readAsBytesSync());
  }

  @override
  void gravar(String nome, String conteudo) {
    _arquivo(nome).parent.createSync(recursive: true);
    final temporario = _arquivo('$nome.tmp');
    temporario.writeAsBytesSync(utf8.encode(conteudo), flush: true);
    temporario.renameSync(_arquivo(nome).path);
  }

  @override
  bool existe(String nome) => _arquivo(nome).existsSync();

  @override
  List<String> listar() {
    final dir = Directory(pasta);
    if (!dir.existsSync()) return [];
    return [
      for (final e in dir.listSync(followLinks: false))
        if (e is File) e.uri.pathSegments.last,
    ];
  }

  @override
  void apagar(String nome) {
    final arquivo = _arquivo(nome);
    if (arquivo.existsSync()) arquivo.deleteSync();
  }
}

// `File.lock()` usa `fcntl`, que é por processo e não separa dois isolates;
// por isso a trava é a criação exclusiva de um arquivo.
/// `<pasta>/<nome>` criado com `exclusive: true` (conteúdo: a hora) enquanto a
/// seção roda, e apagado no `finally`. Ocupada: tenta de novo a cada [espera]
/// por até [limite], e depois lança [TravaOcupada]. Uma trava mais velha que
/// [orfa] é de um engine que morreu no meio e é removida. Erro de disco com a
/// trava livre (pasta sumiu, sem permissão) chega a quem chamou na hora.
class TravaArquivo implements Trava {
  TravaArquivo(
    String pasta, {
    String nome = 'noticias.trava',
    this.espera = const Duration(milliseconds: 50),
    this.limite = const Duration(seconds: 10),
    this.orfa = const Duration(seconds: 30),
  }) : _arquivo = File('$pasta${Platform.pathSeparator}$nome');

  final File _arquivo;
  final Duration espera;
  final Duration limite;
  final Duration orfa;

  @override
  Future<T> com<T>(T Function() secao) async {
    final relogio = Stopwatch()..start();
    while (!_criar()) {
      if (relogio.elapsed >= limite) throw TravaOcupada(_arquivo.path);
      if (_removerOrfa()) continue;
      await Future<void>.delayed(espera);
    }
    try {
      return secao();
    } finally {
      try {
        _arquivo.deleteSync();
      } on FileSystemException {
        // já removida como órfã por outro escritor
      }
    }
  }

  bool _criar() {
    try {
      _arquivo.createSync(exclusive: true);
    } on FileSystemException {
      if (_arquivo.existsSync()) return false;
      // o dono pode ter soltado entre as duas chamadas: mais uma tentativa
      try {
        _arquivo.createSync(exclusive: true);
      } on FileSystemException {
        if (_arquivo.existsSync()) return false;
        rethrow;
      }
    }
    try {
      _arquivo.writeAsStringSync(DateTime.now().toIso8601String());
    } on FileSystemException {
      // a hora é só informativa: a idade vem da data de modificação
    }
    return true;
  }

  bool _orfa(File arquivo) =>
      DateTime.now().difference(arquivo.lastModifiedSync()) > orfa;

  /// `true` só se a trava sumiu ou foi removida agora: aí tenta criar de novo
  /// sem esperar. Qualquer outro erro espera, para não girar sem ceder.
  bool _removerOrfa() {
    try {
      if (!_orfa(_arquivo)) return false;
      // Renomeia antes de apagar: se duas esperas acham a mesma órfã, só um
      // rename vence, e ninguém apaga a trava nova que a outra criou depois.
      final retirada = File(
        '${_arquivo.path}.${DateTime.now().microsecondsSinceEpoch}'
        '.${Random().nextInt(1 << 32)}',
      );
      _arquivo.renameSync(retirada.path);
      if (_orfa(retirada)) {
        retirada.deleteSync();
        return true;
      }
      // pegou a trava viva criada depois da leitura: devolve se a vaga está livre
      if (!_arquivo.existsSync()) retirada.renameSync(_arquivo.path);
      if (retirada.existsSync()) retirada.deleteSync();
      return false;
    } on FileSystemException {
      return !_arquivo.existsSync();
    }
  }
}
