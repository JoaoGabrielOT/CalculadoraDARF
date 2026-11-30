import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// No Windows, o path_provider monta a pasta de dados com o CompanyName e o
// ProductName do recurso de versão do exe: %APPDATA%\<CompanyName>\<ProductName>.
// Mudar qualquer um dos dois muda a pasta, e o app abre sem os dados de quem
// já usa (o instalador e a migração da 1.12 também gravam nessa pasta).
// O nome exibido (Carteira B3) fica no FileDescription, que não afeta a pasta.
void main() {
  final rc = File('windows/runner/Runner.rc').readAsStringSync();

  String valor(String chave) {
    final m = RegExp('VALUE "$chave", "([^"]*)"').firstMatch(rc);
    expect(m, isNotNull, reason: '$chave ausente no Runner.rc');
    return m!.group(1)!;
  }

  test('CompanyName e ProductName mantêm a pasta de dados de sempre', () {
    expect(valor('CompanyName'), 'JoaoGabrielOT');
    expect(valor('ProductName'), 'Calculadora DARF');
  });

  test('FileDescription mostra o nome novo', () {
    expect(valor('FileDescription'), 'Carteira B3');
  });
}
