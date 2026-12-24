import 'dart:io';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings_corrections.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_type_look.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/dart_string_literals.dart';

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// Der Text ohne eingesetzte Platzhalter, `null` bei anderen Literalen.
String? _rawText(String key, AppLanguage language) =>
    correctedTextsByLanguage[language]?[key]?.now ??
    generatedTextsByLanguage[language.code]?[key] ??
    supplementTextsByLanguage[language]?[key];

/// Die Farben der Zeichen aus Rätsel, Jagd und Geschichte, aus Rundgang und
/// Rallye und alles in Gold und Bernstein (P140, Teil 2 und 4, E-839).
void main() {
  final Set<AppSymbol> used = <AppSymbol>{
    for (final PuzzleTypeLook look in puzzleTypeLooks) look.symbol,
    AppSymbols.headphones,
    AppSymbols.puzzlePiece,
    AppSymbols.lightBulb,
    AppSymbols.route,
    PlaySymbols.hill,
    PlaySymbols.mountains,
    PlaySymbols.summit,
    PlaySymbols.dice,
    PlaySymbols.partyPopper,
    PlaySymbols.thenAndNow,
    ...OutingSymbols.all,
    AppSymbols.pin,
    AppSymbols.target,
    AppSymbols.shoe,
    AppSymbols.team,
    AppSymbols.compass,
    AppSymbols.eye,
    AppSymbols.backpack,
    AppSymbols.foldedMap,
    AppSymbols.trophy,
    AppSymbols.medal,
    AppSymbols.sunrise,
    BookSymbols.star,
    BookSymbols.sparkle,
    BookSymbols.calendar,
    BookSymbols.pencil,
    BookSymbols.magnifier,
  };

  for (final (bool isDark, FactColors colors) in <(bool, FactColors)>[
    (false, FactColors.light),
    (true, FactColors.dark),
  ]) {
    test('auf jedem Grund gut zu erkennen, ${isDark ? 'dunkel' : 'hell'}', () {
      final List<String> weak = <String>[
        for (final AppSymbol symbol in used)
          for (final Color ground in <Color>[
            colors.bg,
            colors.surface,
            colors.surface2,
          ])
            if (_contrast(symbolTones(symbol, isDark: isDark).main, ground)
                case final double contrast when contrast < 3)
              '${symbol.name} ${contrast.toStringAsFixed(2)}',
      ];
      expect(weak, isEmpty);
    });
  }

  test('wer einen dritten Ton malt, hat auch eine Farbe dafür', () {
    for (final AppSymbol symbol in used) {
      final SymbolColors colors = symbolTones(symbol, isDark: false);
      expect(
        colors.third != colors.light,
        symbol.parts.any((SymbolPart part) => part.tone == SymbolTone.third),
        reason: symbol.name,
      );
    }
  });

  test('auch die Texte dieser Seiten tragen kein Emoji', () {
    // „✓“ ist Schrift und kein Bild, es bleibt.
    final RegExp emoji = RegExp(
      '[\u{1F000}-\u{1FAFF}\u{2300}-\u{23FF}\u{2600}-\u{2712}\u{2714}-\u{27BF}]',
      unicode: true,
    );
    final Set<String> found = <String>{
      for (final String folder in <String>[
        'lib/features/facts',
        'lib/features/puzzles',
        'lib/features/challenges',
        'lib/features/tours',
        'lib/features/rally',
        'lib/app/rally',
      ])
        for (final FileSystemEntity file in Directory(
          folder,
        ).listSync(recursive: true))
          if (file is File && file.path.endsWith('.dart'))
            for (final DartStringLiteral literal in dartStringLiterals(
              file.readAsStringSync(),
            ))
              for (final AppLanguage language in AppLanguage.values)
                if (_rawText(literal.value, language) case final String text
                    when emoji.hasMatch(text))
                  '${literal.value}: $text',
    };
    expect(found, isEmpty);
  });
}
