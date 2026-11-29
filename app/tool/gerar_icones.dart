// Gera os ícones do app a partir de ../assets (PNGs de tool/renderizar_marca.py): icone.ico e
// app_icon.ico (Windows), ic_launcher.png e as camadas do ícone adaptativo de cada densidade
// (Android) e os ícones da Web (web/). Rodar dentro de app/:
// dart run tool/gerar_icones.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart';

const tamanhos = {
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

// Camadas do ícone adaptativo: 108 dp por densidade.
const camadas = {
  'mdpi': 108,
  'hdpi': 162,
  'xhdpi': 216,
  'xxhdpi': 324,
  'xxxhdpi': 432,
};

Image _carregar(String caminho) =>
    decodePng(File('../assets/$caminho').readAsBytesSync())!;

// Redimensiona com alfa pré-multiplicado, para os pixels transparentes não escurecerem as bordas.
Image _redim(Image img, int lado) {
  final pre = img.clone();
  for (final p in pre) {
    final a = p.a / 255;
    p
      ..r = (p.r * a).round()
      ..g = (p.g * a).round()
      ..b = (p.b * a).round();
  }
  final r = copyResize(
    pre,
    width: lado,
    height: lado,
    interpolation: Interpolation.average,
  );
  for (final p in r) {
    final a = p.a / 255;
    if (a == 0) continue;
    p
      ..r = (p.r / a).round().clamp(0, 255)
      ..g = (p.g / a).round().clamp(0, 255)
      ..b = (p.b / a).round().clamp(0, 255);
  }
  return r;
}

Future<void> main() async {
  _gerarIco();
  final ico = File('../assets/icone.ico').readAsBytesSync();
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(ico);

  var fonte = decodePng(File('../assets/icone_janela.png').readAsBytesSync())!;
  if (fonte.width < 192) {
    fonte = decodeIco(ico)!;
  }

  for (final e in tamanhos.entries) {
    final redim = _redim(fonte, e.value);
    File('android/app/src/main/res/mipmap-${e.key}/ic_launcher.png')
        .writeAsBytesSync(encodePng(redim));
  }

  _gerarAdaptativo();
  _gerarWeb();
}

// icone.ico com PNGs embutidos: 16 e 24 da variante pequena, 32 a 256 do ícone completo.
void _gerarIco() {
  final pequeno = _carregar('icone_pequeno.png');
  final cheio = _carregar('logo.png');
  final quadros = <int, List<int>>{
    for (final t in [16, 24]) t: encodePng(_redim(pequeno, t)),
    for (final t in [32, 48, 64, 128, 256]) t: encodePng(_redim(cheio, t)),
  };
  final b = BytesBuilder();
  void u16(int v) => b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void u32(int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);
  u16(0);
  u16(1);
  u16(quadros.length);
  var offset = 6 + 16 * quadros.length;
  for (final e in quadros.entries) {
    b.add([e.key == 256 ? 0 : e.key, e.key == 256 ? 0 : e.key, 0, 0]);
    u16(1);
    u16(32);
    u32(e.value.length);
    u32(offset);
    offset += e.value.length;
  }
  for (final e in quadros.values) {
    b.add(e);
  }
  File('../assets/icone.ico').writeAsBytesSync(b.toBytes());
}

// Só a transparência importa no ícone monocromático: força o RGB para branco puro.
Image _branco(Image img) {
  for (final p in img) {
    p
      ..r = 255
      ..g = 255
      ..b = 255;
  }
  return img;
}

// Frente e monocromático ocupam 72 dos 108 dp (zona segura da máscara), centrados e transparentes.
Image _naZonaSegura(Image img, int lado) {
  final tela = Image(width: lado, height: lado, numChannels: 4);
  final t = (lado * 2 / 3).round();
  final off = (lado - t) ~/ 2;
  return compositeImage(tela, _redim(img, t), dstX: off, dstY: off);
}

// Ícone adaptativo (Android 8+): fundo, frente e monocromático a 108 dp por densidade.
void _gerarAdaptativo() {
  final frente = _carregar('icone_frente.png');
  final fundo = _carregar('icone_fundo.png');
  final mono = _carregar('icone_mono.png');
  for (final e in camadas.entries) {
    final dir = 'android/app/src/main/res/mipmap-${e.key}';
    File('$dir/ic_launcher_foreground.png')
        .writeAsBytesSync(encodePng(_naZonaSegura(frente, e.value)));
    File('$dir/ic_launcher_background.png')
        .writeAsBytesSync(encodePng(_redim(fundo, e.value)));
    File('$dir/ic_launcher_monochrome.png')
        .writeAsBytesSync(encodePng(_branco(_naZonaSegura(mono, e.value))));
  }
  final anydpi = Directory('android/app/src/main/res/mipmap-anydpi-v26')
    ..createSync(recursive: true);
  File('${anydpi.path}/ic_launcher.xml')
      .writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''');
}

// Ícones da PWA a partir de ../assets/logo.png (1024x1024).
void _gerarWeb() {
  final logo = decodePng(File('../assets/logo.png').readAsBytesSync())!;
  Image redim(int t) => _redim(logo, t);
  void salvar(String caminho, Image img) =>
      File('web/$caminho').writeAsBytesSync(encodePng(img));

  // Logo a `fracao` do lado, centrado sobre quadrado opaco #0D1117.
  Image sobreFundo(int lado, double fracao) {
    final fundo = Image(width: lado, height: lado, numChannels: 4);
    fill(fundo, color: ColorRgba8(0x0D, 0x11, 0x17, 255));
    final t = (lado * fracao).round();
    final off = (lado - t) ~/ 2;
    return compositeImage(fundo, redim(t), dstX: off, dstY: off);
  }

  salvar('icons/Icon-192.png', redim(192));
  salvar('icons/Icon-512.png', redim(512));
  salvar('favicon.png', _redim(_carregar('icone_pequeno.png'), 32));
  salvar('icons/Icon-maskable-192.png', sobreFundo(192, 0.8));
  salvar('icons/Icon-maskable-512.png', sobreFundo(512, 0.8));
  salvar('icons/apple-touch-icon.png', sobreFundo(180, 1.0));
}
