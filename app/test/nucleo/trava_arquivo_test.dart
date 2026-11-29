import 'dart:io';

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

  test('TravaNula só roda a seção', () async {
    expect(await const TravaNula().com(() => 3), 3);
  });
}
