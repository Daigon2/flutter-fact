import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// Das „!“ des FACT-Logos als Umriss, P34.
///
/// ## Woher der Pfad kommt
///
/// Wortgleich aus `02_Frontend/app/icon.svg` der PWA, Stand `3744b99`
/// (23.10.2026). Die PWA erzeugt die Datei mit
/// `02_Frontend/build/make_brand_images.py:85-110` aus Nunito Black, Schnitt
/// 900; der Pfad ist also das Zeichen der Schrift, nicht eine Nachzeichnung.
/// Eine Kopie der SVG liegt unter `tool/brand/fact_icon.svg`, und daraus
/// erzeugt `tool/generate_launcher_icon.py` alle App-Symbole und die
/// Startbild-Marke beider Plattformen.
///
/// ## Warum ein Pfad und kein `Text('!')`
///
/// Weil die Marke in `LaunchVeil` auf den Pixel dort stehen muss, wo das
/// System sie vor dem ersten Flutter-Frame hingemalt hat. Das Bild des
/// Systems kommt aus demselben Pfad. Ein Text dagegen liegt auf den
/// Schriftmetriken von Flutter (Zeilenhöhe, Oberlänge), Pillow setzt ihn auf
/// seinen eigenen, und schon drei Pixel Versatz wären beim Übergang ein
/// sichtbares Zucken.
///
/// `test/app/launch/fact_glyph_test.dart` vergleicht [factGlyphPathData] und
/// die Transformation mit der SVG-Datei. Wer das Logo austauscht, ersetzt die
/// SVG, lässt das Skript laufen und zieht diese Konstanten nach.
const String factGlyphPathData =
    'M136.493896484375 231.09619140625'
    'Q109.831298828125 231.09619140625 94.222900390625 247.88531494140625'
    'Q78.614501953125 264.6744384765625 74.6988525390625 294.9755859375'
    'L40.22900390625 597.1568603515625'
    'Q33.397705078125 648.843505859375 59.10247802734375 681.560302734375'
    'Q84.8072509765625 714.277099609375 136.493896484375 714.277099609375'
    'Q187.819091796875 714.277099609375 213.02386474609375 681.560302734375'
    'Q238.2286376953125 648.843505859375 231.3973388671875 597.1568603515625'
    'L196.927490234375 294.9755859375'
    'Q193.373291015625 264.6744384765625 178.08416748046875 247.88531494140625'
    'Q162.7950439453125 231.09619140625 136.493896484375 231.09619140625Z'
    'M136.493896484375 -5.6385498046875'
    'Q91 -5.6385498046875 64.43377685546875 21.42767333984375'
    'Q37.8675537109375 48.493896484375 37.8675537109375 91.710693359375'
    'Q37.8675537109375 134.5660400390625 64.43377685546875 161.13226318359375'
    'Q91 187.698486328125 136.493896484375 187.698486328125'
    'Q182.98779296875 187.698486328125 208.55401611328125 161.13226318359375'
    'Q234.1202392578125 134.5660400390625 234.1202392578125 91.710693359375'
    'Q234.1202392578125 48.493896484375 208.55401611328125 21.42767333984375'
    'Q182.98779296875 -5.6385498046875 136.493896484375 -5.6385498046875Z';

/// `transform="translate(221.2 338.7) scale(0.25600 -0.25600)"` der SVG.
///
/// Die Schrift zählt y nach oben, die SVG nach unten, daher das negative
/// Vorzeichen. Damit steht die Tinte des Zeichens mittig auf einer Kachel von
/// 512 und ein Vierundsechzigstel über deren Mitte, wie in der PWA.
const ({double translateX, double translateY, double scale})
factGlyphTransform = (translateX: 221.2, translateY: 338.7, scale: 0.256);

/// Kantenlänge der Kachel, auf die sich der Pfad bezieht (`viewBox` 512).
const double factGlyphTileExtent = 512;

/// Eckradius der Kachel im selben Raum, `rx="152"` der SVG.
const double factGlyphTileRadius = 152;

/// Der Umriss auf einer Kachel der Kantenlänge [tileExtent], Ursprung oben
/// links.
Path factGlyphPath({required double tileExtent}) {
  final double k = tileExtent / factGlyphTileExtent;
  final Path glyph = _parse(factGlyphPathData);
  // Erst die Transformation der SVG, dann auf die Kachel skaliert. Die Matrix
  // ist spaltenweise: x' = a·x + tx, y' = d·y + ty.
  final double a = factGlyphTransform.scale * k;
  return glyph.transform(
    Float64List.fromList(<double>[
      a, 0, 0, 0, //
      0, -a, 0, 0, //
      0, 0, 1, 0, //
      factGlyphTransform.translateX * k,
      factGlyphTransform.translateY * k,
      0,
      1,
    ]),
  );
}

final RegExp _token = RegExp(r'[A-Za-z]|-?\d*\.?\d+(?:[eE][-+]?\d+)?');

/// Liest die vier Befehle, die das Logo benutzt: `M`, `L`, `Q`, `Z`, absolut.
///
/// Ein allgemeiner SVG-Leser wäre ein neues Paket (Eskalationsstufe nach
/// `docs/ai/escalation.md`) für zwanzig Befehle. Ein anderer Befehl wirft,
/// statt still ein falsches Zeichen zu malen; der Test oben fängt das beim
/// Austausch des Logos.
Path _parse(String data) {
  final List<String> tokens = _token
      .allMatches(data)
      .map((match) => match.group(0)!)
      .toList(growable: false);
  final Path path = Path();
  var index = 0;
  String? command;
  double next() => double.parse(tokens[index++]);
  while (index < tokens.length) {
    final String token = tokens[index];
    if (RegExp('[A-Za-z]').hasMatch(token)) {
      command = token;
      index++;
      if (command == 'Z') {
        path.close();
        continue;
      }
    }
    switch (command) {
      case 'M':
        path.moveTo(next(), next());
        command = 'L';
      case 'L':
        path.lineTo(next(), next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), next(), next());
      default:
        throw FormatException('Pfadbefehl $command wird nicht unterstützt.');
    }
  }
  return path;
}
