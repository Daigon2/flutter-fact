import 'dart:io';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings_corrections.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/play_symbol_colors.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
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

/// Die Farben der Zeichen aus Rätsel, Jagd und Geschichte (P140, Teil 2).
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
    PlaySymbols.star,
    PlaySymbols.partyPopper,
    PlaySymbols.thenAndNow,
  };

  for (final (Brightness brightness, FactColors colors)
      in <(Brightness, FactColors)>[
        (Brightness.light, FactColors.light),
        (Brightness.dark, FactColors.dark),
      ]) {
    test('auf jedem Grund gut zu erkennen, ${brightness.name}', () {
      final List<String> weak = <String>[
        for (final AppSymbol symbol in used)
          for (final Color ground in <Color>[
            colors.bg,
            colors.surface,
            colors.surface2,
          ])
            if (_contrast(playSymbolColors(symbol, brightness).main, ground)
                case final double contrast when contrast < 3)
              '${symbol.name} ${contrast.toStringAsFixed(2)}',
      ];
      expect(weak, isEmpty);
    });
  }

  test('wer einen dritten Ton malt, hat auch eine Farbe dafür', () {
    for (final AppSymbol symbol in used) {
      final SymbolColors colors = playSymbolColors(symbol, Brightness.light);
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
      for (final String feature in <String>['facts', 'puzzles', 'challenges'])
        for (final FileSystemEntity file in Directory(
          'lib/features/$feature',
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
