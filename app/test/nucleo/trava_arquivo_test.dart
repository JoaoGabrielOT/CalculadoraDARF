import 'dart:io';
import 'dart:isolate';

import 'package:calculadoradarf/nucleo/armazenamento_arquivos.dart';
import 'package:calculadoradarf/nucleo/trava_arquivo.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory pasta;

File get arquivoTrava =>
    File('${pasta.path}${Platform.pathSeparator}noticias.trava');

void main() {
  setUp(() => pasta = Directory.systemTemp.createTempSync('trava_'));
  tearDown(() => pasta.deleteSync(recursive: true));

  test('roda a seção, devolve o valor e apaga o arquivo da trava', () async {
    final trava = TravaArquivo(pasta.path);
    var dentro = false;
    final r = await trava.com(() {
      dentro = arquivoTrava.existsSync();
      return 7;
    });
    expect(r, 7);
    expect(dentro, isTrue, reason: 'a seção roda com a trava criada');
    expect(arquivoTrava.existsSync(), isFalse);
  });

  test('ocupada: espera quem a tem soltar e só então roda a seção', () async {
    arquivoTrava.writeAsStringSync('outro dono');
    final trava = TravaArquivo(pasta.path, espera: Duration(milliseconds: 10));
    var rodou = false;
    final f = trava.com(() => rodou = true);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(rodou, isFalse);
    arquivoTrava.deleteSync();
    await f;
    expect(rodou, isTrue);
    expect(arquivoTrava.existsSync(), isFalse);
  });

  test('trava órfã (mais de 30 s) é removida', () async {
    arquivoTrava.writeAsStringSync('engine morto');
    arquivoTrava.setLastModifiedSync(
      DateTime.now().subtract(const Duration(seconds: 31)),
    );
    final trava = TravaArquivo(pasta.path, limite: Duration(seconds: 1));
    expect(await trava.com(() => 'ok'), 'ok');
    expect(arquivoTrava.existsSync(), isFalse);
  });

  test('trava recente não é órfã', () async {
    arquivoTrava.writeAsStringSync('vivo');
    arquivoTrava.setLastModifiedSync(
      DateTime.now().subtract(const Duration(seconds: 20)),
    );
    final trava = TravaArquivo(
      pasta.path,
      espera: Duration(milliseconds: 10),
      limite: Duration(milliseconds: 100),
    );
    await expectLater(trava.com(() => 1), throwsA(isA<TravaOcupada>()));
    expect(arquivoTrava.existsSync(), isTrue, reason: 'não é dela');
  });

  test('tempo esgotado lança e não roda a seção', () async {
    arquivoTrava.writeAsStringSync('outro dono');
    final trava = TravaArquivo(
      pasta.path,
      espera: Duration(milliseconds: 10),
      limite: Duration(milliseconds: 100),
    );
    var rodou = false;
    await expectLater(
      trava.com(() => rodou = true),
      throwsA(isA<TravaOcupada>()),
    );
    expect(rodou, isFalse);
  });

  test('exceção na seção chega a quem chamou e a trava é apagada', () async {
    final trava = TravaArquivo(pasta.path);
    await expectLater(
      trava.com<void>(() => throw StateError('falhou')),
      throwsA(isA<StateError>()),
    );
    expect(arquivoTrava.existsSync(), isFalse);
    expect(await trava.com(() => 2), 2, reason: 'a trava ficou livre');
  });

  test('pasta inexistente: o erro de disco chega logo, sem esperar o limite',
      () async {
    final trava = TravaArquivo('${pasta.path}${Platform.pathSeparator}nao_ha');
    final relogio = Stopwatch()..start();
    await expectLater(
      trava.com(() => 1),
      throwsA(isA<FileSystemException>()),
    );
    expect(relogio.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('pasta existe e o create falha (o nome está ocupado por uma pasta, '
      'como um arquivo em exclusão pendente no Windows): espera, sem lançar o '
      'erro de disco, e roda quando o nome libera', () async {
    final ocupante = Directory(arquivoTrava.path)..createSync();
    final trava = TravaArquivo(pasta.path, espera: Duration(milliseconds: 10));
    var rodou = false;
    final f = trava.com(() => rodou = true);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(rodou, isFalse);
    ocupante.deleteSync();
    await f;
    expect(rodou, isTrue);
    expect(arquivoTrava.existsSync(), isFalse);
  });

  test('create falhando sempre com a pasta existente: espera até o limite e '
      'lança TravaOcupada', () async {
    Directory(arquivoTrava.path).createSync();
    final trava = TravaArquivo(
      pasta.path,
      espera: Duration(milliseconds: 10),
      limite: Duration(milliseconds: 150),
    );
    final relogio = Stopwatch()..start();
    await expectLater(trava.com(() => 1), throwsA(isA<TravaOcupada>()));
    expect(relogio.elapsed, greaterThanOrEqualTo(Duration(milliseconds: 150)));
  });

  test('a órfã removida não deixa outro arquivo na pasta', () async {
    arquivoTrava.writeAsStringSync('engine morto');
    arquivoTrava.setLastModifiedSync(
      DateTime.now().subtract(const Duration(seconds: 31)),
    );
    await TravaArquivo(pasta.path).com(() => 0);
    expect(pasta.listSync(), isEmpty);
  });

  test('dois isolates disputando a trava não perdem incremento', () async {
    final caminho = pasta.path;
    final contador = File('$caminho${Platform.pathSeparator}contador');
    contador.writeAsStringSync('0');
    Future<void> incrementar() => Isolate.run(() async {
      final trava = TravaArquivo(caminho, espera: Duration(milliseconds: 1));
      final arquivo = File('$caminho${Platform.pathSeparator}contador');
      for (var i = 0; i < 40; i++) {
        await trava.com(() {
          final n = int.parse(arquivo.readAsStringSync());
          sleep(const Duration(milliseconds: 1)); // abre a janela da corrida
          arquivo.writeAsStringSync('${n + 1}');
        });
      }
    });
    await Future.wait([incrementar(), incrementar()]);
    expect(contador.readAsStringSync(), '80');
    expect(arquivoTrava.existsSync(), isFalse);
  });

  test('TravaNula só roda a seção', () async {
    expect(await const TravaNula().com(() => 3), 3);
  });
}
