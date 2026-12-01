// Push dos relatórios na PlataformaReal: o canal `calculadoradarf/plataforma`
// no Android e nada no Windows.

import 'package:calculadoradarf/app/plataforma/plataforma.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _canal = MethodChannel('calculadoradarf/plataforma');

/// Responde as chamadas do Dart ao Kotlin com [resposta] e as grava.
List<MethodCall> _simularKotlin([Object? resposta]) {
  final chamadas = <MethodCall>[];
  final mensageiro =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  mensageiro.setMockMethodCallHandler(_canal, (c) async {
    chamadas.add(c);
    return resposta;
  });
  addTearDown(() => mensageiro.setMockMethodCallHandler(_canal, null));
  return chamadas;
}

/// Entrega ao Dart uma chamada vinda do Kotlin.
Future<void> _doKotlin(String metodo, Object? argumentos) async {
  final mensageiro =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  await mensageiro.handlePlatformMessage(
    _canal.name,
    const StandardMethodCodec().encodeMethodCall(
      MethodCall(metodo, argumentos),
    ),
    (_) {},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  PlataformaReal android() =>
      PlataformaReal(windows: false, pastaDados: () async => '/dados');

  test('no Android inscreverRelatorios manda o pedido e a pasta', () async {
    final chamadas = _simularKotlin();
    await android().inscreverRelatorios(true);
    await android().inscreverRelatorios(false);
    expect(chamadas.map((c) => c.method), [
      'inscreverRelatorios',
      'inscreverRelatorios',
    ]);
    expect(chamadas[0].arguments, {'inscrito': true, 'pastaDados': '/dados'});
    expect(chamadas[1].arguments, {'inscrito': false, 'pastaDados': '/dados'});
  });

  test('erro do Kotlin chega a quem chamou', () async {
    final mensageiro =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    mensageiro.setMockMethodCallHandler(
      _canal,
      (_) async => throw PlatformException(code: 'push'),
    );
    addTearDown(() => mensageiro.setMockMethodCallHandler(_canal, null));
    await expectLater(
      android().inscreverRelatorios(true),
      throwsA(isA<PlatformException>()),
    );
  });

  test('no Android relatorioDaPartida lê o Kotlin', () async {
    final chamadas = _simularKotlin('relatorio-abertura-2026-11-28.json');
    expect(
      await android().relatorioDaPartida(),
      'relatorio-abertura-2026-11-28.json',
    );
    expect(chamadas.single.method, 'relatorioDaPartida');
  });

  test('no Windows o push não chama o canal', () async {
    final chamadas = _simularKotlin('x');
    final p = PlataformaReal(windows: true, pastaDados: () async => '/dados');
    await p.inscreverRelatorios(true);
    expect(await p.relatorioDaPartida(), isNull);
    expect(chamadas, isEmpty);
  });

  test('ouvirPush entrega relatorioNovo e tocouRelatorio', () async {
    final novos = <String>[];
    final tocados = <String>[];
    android().ouvirPush(aoRelatorioNovo: novos.add, aoTocarRelatorio: tocados.add);
    addTearDown(() => _canal.setMethodCallHandler(null));
    await _doKotlin('relatorioNovo', 'relatorio-abertura-2026-11-28.json');
    await _doKotlin('tocouRelatorio', 'relatorio-abertura-2026-11-27.json');
    await _doKotlin('tocouRelatorio', 7); // argumento estranho é ignorado
    expect(novos, ['relatorio-abertura-2026-11-28.json']);
    expect(tocados, ['relatorio-abertura-2026-11-27.json']);
  });

  test('relatorioNovo de fechamento chega ao Dart', () async {
    final novos = <String>[];
    android().ouvirPush(
      aoRelatorioNovo: novos.add,
      aoTocarRelatorio: (_) {},
    );
    addTearDown(() => _canal.setMethodCallHandler(null));
    await _doKotlin('relatorioNovo', 'relatorio-fechamento-2026-12-01.json');
    expect(novos, ['relatorio-fechamento-2026-12-01.json']);
  });
}
