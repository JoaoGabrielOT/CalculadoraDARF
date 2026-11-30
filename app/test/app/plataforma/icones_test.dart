import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';

// sha256 do ic_launcher.png padrão do `flutter create`, anotado antes de gerar os ícones.
const hashPadraoAnotado =
    '3c34e1f298d0c9ea3455d46db6b7759c8211a49e9ec6e44b635fc5c87dfb4180';

// sha256 do web/icons/Icon-512.png padrão do `flutter create`, anotado antes de gerar os ícones.
const hashWebPadraoAnotado =
    'baccb205ae45f0b421be1657259b4943ac40c95094ab877f3bcbe12cd544dcbe';

// sha256 dos ic_launcher.png xxxhdpi e do assets/icone.ico anteriores ao ícone Radar B3.
const hashLauncherAntigo =
    '2d3157212aaec68455d1f8e333a8dc7555498ae101e7ee4d8c0481c21b693c03';
const hashIcoAntigo =
    '29691c53afd7a38041db211b1dde7a848e581dc06e06efc31cbc746aee5ad649';

// sha256 dos mesmos arquivos do ícone Radar B3 (2.15.0), substituído pelo da Carteira B3.
const hashLauncherRadar =
    '0ade5eda2d4fa27fd84484b3ae23454d281483897ebf66ef389e4ecb15ab5fe1';
const hashIcoRadar =
    '5413be8014e40b3c1fac5baaf51a2db3db9e6059534b519e609a162385b4a850';

const camadas = {
  'mdpi': 108,
  'hdpi': 162,
  'xhdpi': 216,
  'xxhdpi': 324,
  'xxxhdpi': 432,
};

const tamanhos = {
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

void main() {
  test('app_icon.ico do Windows é o assets/icone.ico da raiz', () {
    expect(
      File('windows/runner/resources/app_icon.ico').readAsBytesSync(),
      File('../assets/icone.ico').readAsBytesSync(),
    );
  });
  for (final e in tamanhos.entries) {
    test('mipmap-${e.key}/ic_launcher.png tem ${e.value}x${e.value}', () {
      final img = decodePng(
        File('android/app/src/main/res/mipmap-${e.key}/ic_launcher.png')
            .readAsBytesSync(),
      )!;
      expect((img.width, img.height), (e.value, e.value));
    });
  }
  test('mipmap-xxxhdpi não é o ícone padrão do Flutter', () {
    expect(
      sha256
          .convert(
            File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png')
                .readAsBytesSync(),
          )
          .toString(),
      isNot(hashPadraoAnotado),
    );
  });
  const web = {
    'web/icons/Icon-192.png': 192,
    'web/icons/Icon-512.png': 512,
    'web/icons/Icon-maskable-192.png': 192,
    'web/icons/Icon-maskable-512.png': 512,
    'web/icons/apple-touch-icon.png': 180,
    'web/favicon.png': 32,
  };
  for (final e in web.entries) {
    test('${e.key} tem ${e.value}x${e.value}', () {
      final img = decodePng(File(e.key).readAsBytesSync())!;
      expect((img.width, img.height), (e.value, e.value));
    });
  }
  for (final c in [
    'web/icons/apple-touch-icon.png',
    'web/icons/Icon-maskable-512.png',
  ]) {
    test('$c tem fundo opaco #0D1117 no canto', () {
      final img = decodePng(File(c).readAsBytesSync())!;
      final p = img.getPixel(0, 0);
      expect((p.r, p.g, p.b, p.a), (0x0D, 0x11, 0x17, 255));
    });
  }
  test('Icon-512 da web não é o ícone padrão do Flutter', () {
    expect(
      sha256
          .convert(File('web/icons/Icon-512.png').readAsBytesSync())
          .toString(),
      isNot(hashWebPadraoAnotado),
    );
  });
  test('ic_launcher.png xxxhdpi não é o ícone anterior ao Radar B3', () {
    expect(
      sha256
          .convert(
            File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png')
                .readAsBytesSync(),
          )
          .toString(),
      isNot(hashLauncherAntigo),
    );
  });
  test('assets/icone.ico não é o ícone anterior ao Radar B3', () {
    expect(
      sha256.convert(File('../assets/icone.ico').readAsBytesSync()).toString(),
      isNot(hashIcoAntigo),
    );
  });
  test('ic_launcher.png xxxhdpi não é o ícone do Radar B3', () {
    expect(
      sha256
          .convert(
            File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png')
                .readAsBytesSync(),
          )
          .toString(),
      isNot(hashLauncherRadar),
    );
  });
  test('assets/icone.ico não é o ícone do Radar B3', () {
    expect(
      sha256.convert(File('../assets/icone.ico').readAsBytesSync()).toString(),
      isNot(hashIcoRadar),
    );
  });
  test(
    'mipmap-anydpi-v26/ic_launcher.xml tem fundo, frente e monocromático',
    () {
      final xml = File(
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
      ).readAsStringSync();
      expect(
        xml,
        contains(
          '<background android:drawable="@mipmap/ic_launcher_background"/>',
        ),
      );
      expect(
        xml,
        contains(
          '<foreground android:drawable="@mipmap/ic_launcher_foreground"/>',
        ),
      );
      expect(
        xml,
        contains(
          '<monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>',
        ),
      );
    },
  );
  for (final d in camadas.entries) {
    for (final nome in ['foreground', 'background', 'monochrome']) {
      test(
        'mipmap-${d.key}/ic_launcher_$nome.png tem ${d.value}x${d.value}',
        () {
          final img = decodePng(
            File(
              'android/app/src/main/res/mipmap-${d.key}/ic_launcher_$nome.png',
            ).readAsBytesSync(),
          )!;
          expect((img.width, img.height), (d.value, d.value));
        },
      );
    }
  }
  for (final nome in ['foreground', 'monochrome']) {
    test('ic_launcher_$nome.png xxxhdpi tem margem transparente e centro', () {
      final img = decodePng(
        File('android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_$nome.png')
            .readAsBytesSync(),
      )!;
      final m = (img.width * 0.2).floor();
      var alfaBorda = 0;
      for (final p in img) {
        final borda =
            p.x < m || p.y < m || p.x >= img.width - m || p.y >= img.height - m;
        if (borda && p.a > alfaBorda) alfaBorda = p.a.toInt();
      }
      expect(alfaBorda, 0);
      expect(img.getPixel(img.width ~/ 2, img.height ~/ 2).a, greaterThan(0));
    });
  }
}
