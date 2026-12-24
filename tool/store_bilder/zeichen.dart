/// Schreibt die Zeichen, Farben und Knopftexte der App für die Store-Bilder
/// heraus (E-822).
///
/// ```
/// dart run tool/store_bilder/zeichen.dart <Ausgabeordner>
/// ```
///
/// `szene.js` malt Ballons, Pille und Knöpfe groß nach. Früher hatte es dafür
/// eine eigene Tabelle, und die blieb beim Wechsel von Emojis auf eigene
/// Zeichen stehen. Jetzt kommen Zeichen und Farben aus `FactCategory` und
/// `AppSymbols`. Die Datei entsteht bei jedem Lauf neu und liegt nie im Repo.
///
/// Vier Dinge hängen in der App an Flutter, das dieses Werkzeug nicht laden
/// kann: [storeSymbolInBalloon], [storeCoin], [storeTexts] und
/// [storeMapCredits]. Sie stehen hier ein zweites Mal, und
/// `test/tool/store_symbols_test.dart` vergleicht sie mit der App.
library;

import 'dart:convert';
import 'dart:io';

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';

/// Kantenlänge des Zeichens im Verhältnis zum Ballon, `symbolInBalloon`.
const double storeSymbolInBalloon = 0.62;

/// Die Farben von `AppCoin`: Verlauf, Kante und Prägung.
const ({int from, int to, int edge, int stamp}) storeCoin = (
  from: 0xFFFFE066,
  to: 0xFFF5C518,
  edge: 0xFFC49A0A,
  stamp: 0xFF7A5C00,
);

/// Texte der App, die auf den Bildern groß nachgezeichnet sind: `fact.collect`
/// mit 50 und 10, `puzzle.task` und `daily.fmt.truefalse`.
const Map<String, Map<String, String>> storeTexts =
    <String, Map<String, String>>{
      'de': <String, String>{
        'sammeln': 'Fakt sammeln · +50 Coins · +10 XP',
        'aufgabe': 'Aufgabe',
        'wahr': 'Wahr oder nicht?',
      },
      'en': <String, String>{
        'sammeln': 'Collect story · +50 coins · +10 XP',
        'aufgabe': 'Your task',
        'wahr': 'True or false?',
      },
    };

/// Der Kartennachweis aus `MapAttribution`, in beiden Sprachen derselbe.
const List<String> storeMapCredits = <String>[
  '©\u00A0OpenStreetMap',
  '©\u00A0OpenMapTiles',
];

/// Der Pfad der erzeugten Datei unter [out].
String storeSymbolFile(String out) => '$out/teile/zeichen.js';

/// Der Nachweis zum Stadtbild von München, Urheber und Lizenz aus der App.
///
/// Als kleines Vorschaubild zeigt die App das Foto ohne Namen, auf einem
/// Store-Bild muss er trotzdem stehen (E-915).
Map<String, List<String>> _photoCredit() {
  final CityPicture picture = cityPicturesById['muenchen_1']!;
  return <String, List<String>>{
    for (final (String language, String word) in <(String, String)>[
      ('de', 'Foto'),
      ('en', 'Photo'),
    ])
      language: <String>[
        '$word: ${picture.author},',
        picture.license.shortName,
      ],
  };
}

/// Der Inhalt von `zeichen.js`.
String storeSymbolScript() {
  final Map<String, Object> data = <String, Object>{
    'imBallon': storeSymbolInBalloon,
    'kategorien': <String, Object>{
      for (final FactCategory category in FactCategory.values)
        category.id: <String, Object>{
          'farbe': _css(category.colorArgb),
          'dunkel': _css(category.darkColorArgb),
          'toene': <String, String>{
            SymbolTone.main.name: _css(category.symbolArgb.main),
            SymbolTone.light.name: _css(category.symbolArgb.light),
            SymbolTone.third.name: _css(category.symbolArgb.light),
          },
          'teile': _parts(category.symbol),
        },
    },
    'muenze': <String, Object>{
      'von': _css(storeCoin.from),
      'bis': _css(storeCoin.to),
      'kante': _css(storeCoin.edge),
      'toene': <String, String>{
        SymbolTone.main.name: _css(storeCoin.stamp),
        SymbolTone.light.name: 'none',
      },
      'teile': _parts(AppSymbols.coin),
    },
    'haken': <String, Object>{
      'toene': <String, String>{SymbolTone.main.name: '#FFFFFF'},
      'teile': _parts(TextSymbols.check),
    },
    'texte': storeTexts,
    'nachweis': storeMapCredits,
    'foto': _photoCredit(),
  };
  return 'const APP = ${jsonEncode(data)};\n';
}

/// Legt `zeichen.js` unter [out] ab.
void writeStoreSymbols(String out) => File(storeSymbolFile(out))
  ..createSync(recursive: true)
  ..writeAsStringSync(storeSymbolScript());

List<Object> _parts(AppSymbol symbol) => <Object>[
  for (final SymbolPart part in symbol.parts)
    <String, Object?>{
      'ton': part.tone.name,
      'pfad': part.path,
      'strich': part.strokeWidth,
    },
];

String _css(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

void main(List<String> arguments) {
  if (arguments.length != 1) {
    stderr.writeln('Aufruf: dart run tool/store_bilder/zeichen.dart <Ordner>');
    exitCode = 64;
    return;
  }
  writeStoreSymbols(arguments.single);
  stdout.writeln(storeSymbolFile(arguments.single));
}
