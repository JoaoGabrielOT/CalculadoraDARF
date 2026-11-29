import 'dart:io';

import 'package:calculadoradarf/app/plataforma/plataforma.dart';
import 'package:calculadoradarf/app/plataforma/segundo_plano.dart';
import 'package:calculadoradarf/nucleo/nucleo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workmanager/workmanager.dart';

import '../../integracoes/apoio/cliente_falso.dart';

/// Grava as chamadas que o `Workmanager` repassa à plataforma.
class _WorkmanagerFalso extends WorkmanagerPlatform {
  final List<String> chamadas = [];
  Map<String, Object?>? periodica;

  @override
  Future<void> initialize(
    Function callbackDispatcher, {
    bool isInDebugMode = false,
  }) async {
    expect(callbackDispatcher, same(despacharSegundoPlano));
    chamadas.add('initialize');
  }

  @override
  Future<void> registerPeriodicTask(
    String uniqueName,
    String taskName, {
    Duration? frequency,
    Duration? flexInterval,
    Map<String, dynamic>? inputData,
    Duration? initialDelay,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    BackoffPolicy? backoffPolicy,
    Duration? backoffPolicyDelay,
    String? tag,
    ForegroundServiceConfig? foregroundServiceConfig,
  }) async {
    chamadas.add('registrar');
    periodica = {
      'unico': uniqueName,
      'tarefa': taskName,
      'frequencia': frequency,
      'rede': constraints?.networkType,
      'politica': existingWorkPolicy,
      'dados': inputData,
    };
  }

  @override
  Future<void> cancelByUniqueName(String uniqueName) async =>
      chamadas.add('cancelar $uniqueName');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('agendarNoticias', () {
    // cada teste começa sem initialize feito, com um falso novo
    late _WorkmanagerFalso falso;
    setUp(() {
      esquecerInicioSegundoPlano();
      WorkmanagerPlatform.instance = falso = _WorkmanagerFalso();
    });

    test('ligado: tarefa periódica de 15 min, só com rede, que atualiza a '
        'existente e leva a pasta de dados', () async {
      await agendarNoticias(true, pastaDados: r'C:\dados');
      expect(falso.periodica, {
        'unico': 'noticias_radar',
        'tarefa': 'noticias_radar',
        'frequencia': const Duration(minutes: 15),
        'rede': NetworkType.connected,
        'politica': ExistingPeriodicWorkPolicy.update,
        'dados': {'pastaDados': r'C:\dados'},
      });
    });

    test('desligado: cancela pelo nome; initialize uma vez só', () async {
      await agendarNoticias(false, pastaDados: 'x');
      await agendarNoticias(true, pastaDados: 'x');
      expect(falso.chamadas, [
        'initialize',
        'cancelar noticias_radar',
        'registrar',
      ]);
    });

    test('duas chamadas juntas fazem um initialize só', () async {
      await Future.wait([
        agendarNoticias(false, pastaDados: 'x'),
        agendarNoticias(false, pastaDados: 'x'),
      ]);
      expect(falso.chamadas.where((c) => c == 'initialize'), hasLength(1));
    });

    test('pela PlataformaReal sem pasta, vai a mesma pasta do push', () async {
      final p = PlataformaReal(
        windows: false,
        pastaDados: () async => '/dados',
      );
      await p.agendarNoticiasSegundoPlano(true);
      expect(falso.periodica?['dados'], {'pastaDados': '/dados'});
    });
  });

  group('executarTarefa', () {
    late Directory pasta;
    late List<List<(String, String, String)>> mostradas;
    setUp(() {
      pasta = Directory.systemTemp.createTempSync('segundo_plano_');
      mostradas = [];
    });
    tearDown(() => pasta.deleteSync(recursive: true));

    Future<bool> executar(String tarefa, Map<String, dynamic>? dados) =>
        executarTarefa(
          tarefa,
          dados,
          cliente: ClienteFalso((_) => RespostaFalsa(500, motivo: 'Erro')),
          notificar: (textos) async => mostradas.add(textos),
        );

    test('tarefa desconhecida ou sem pasta: sucesso sem fazer nada', () async {
      expect(await executar('outra', {'pastaDados': pasta.path}), isTrue);
      expect(await executar('noticias_radar', null), isTrue);
      expect(await executar('noticias_radar', {'pastaDados': ''}), isTrue);
      expect(mostradas, isEmpty);
    });

    test('nada novo: sucesso e nada é mostrado', () async {
      expect(
        await executar('noticias_radar', {'pastaDados': pasta.path}),
        isTrue,
      );
      expect(mostradas, isEmpty);
    });

    test('erro no meio (config ilegível, disco, trava): devolve sucesso, sem '
        'backoff', () async {
      ArmazenamentoArquivos(pasta.path).gravar('noticias.json', '{}');
      final r = await executarTarefa(
        'noticias_radar',
        {'pastaDados': pasta.path},
        cliente: ClienteFalso((_) => RespostaFalsa(200)),
        notificar: (_) async => throw StateError('plugin'),
        verificar: (_) async => [('t', 'c', 'l')],
      );
      expect(r, isTrue);
    });
  });
}
