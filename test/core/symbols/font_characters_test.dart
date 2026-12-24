import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings_corrections.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_sources.dart';
import '../../support/dart_string_literals.dart';
import '../../support/font_characters.dart';

/// Kein Text der App benutzt ein Zeichen, das ihre Schriften nicht haben
/// (E-841).
///
/// Sonst springt eine Schrift des Geräts ein, und das Zeichen sieht überall
/// anders aus. Was fehlt, wird gezeichnet: `text_symbols.dart`.
void main() {
  final Map<String, Set<int>> fonts = appFontCharacters();
  final Set<int> inEveryFont = fonts.values.reduce(
    (Set<int> a, Set<int> b) => a.intersection(b),
  );
  final Map<String, String> sources = appSources();

  String missingIn(String text) => String.fromCharCodes(<int>{
    for (final int c in text.runes)
      if (c >= 0x20 && !inEveryFont.contains(c)) c,
  });

  test('der Leser kennt die Zeichentabellen', () {
    expect(fonts, hasLength(10));
    for (final MapEntry<String, Set<int>> font in fonts.entries) {
      expect(font.value, containsAll('AzÄöüß„“’…·×−'.runes), reason: font.key);
      expect(font.value, isNot(contains('✓'.runes.single)), reason: font.key);
    }
  });

  for (final AppLanguage language in AppLanguage.values) {
    test('${language.code}: feste Texte', () {
      final Map<String, String> texts = <String, String>{
        ...supplementTextsFor(language),
        ...generatedTextsByLanguage[language.code]!,
        for (final MapEntry<String, ({String was, String now})> e
            in correctedTextsByLanguage[language]!.entries)
          e.key: e.value.now,
      };
      final Set<String> used = usedTextKeys(texts.keys.toSet(), sources);
      expect(used.length, greaterThan(1000));
      expect(<String>[
        for (final String key in used)
          if (missingIn(texts[key]!) case final String missing
              when missing.isNotEmpty)
            '$key: $missing',
        for (final MapEntry<String, List<String>> list
            in generatedTextListsByLanguage[language.code]!.entries)
          if (missingIn(list.value.join()) case final String missing
              when missing.isNotEmpty)
            '${list.key}: $missing',
      ], isEmpty);
    });
  }

  test('Texte im Code', () {
    final List<String> found = <String>[];
    final Set<String> allowed = <String>{};
    for (final MapEntry<String, String>(key: path, value: source)
        in sources.entries) {
      // Dort stehen Muster zum Vergleichen, keine Texte.
      if (path.contains('/domain/') || path.contains('/data/')) {
        continue;
      }
      for (final DartStringLiteral literal in dartStringLiterals(source)) {
        if (literal.enclosingCall == 'RegExp') {
          continue;
        }
        final String file = path.split('/').last;
        final String missing = missingIn(literal.value).replaceAllMapped(
          RegExp('.', unicode: true),
          (Match m) {
            final bool isAllowed = _allowed[file]?.contains(m[0]!) ?? false;
            if (isAllowed) {
              allowed.add(file);
            }
            return isAllowed ? '' : m[0]!;
          },
        );
        if (missing.isNotEmpty) {
          found.add('$path:${literal.line} $missing');
        }
      }
    }
    expect(found, isEmpty);
    expect(allowed, _allowed.keys.toSet(), reason: 'Ausnahme ohne Treffer');
  });

  test('das № auf dem Buchrücken hat Nunito SemiBold', () {
    expect(fonts['Nunito-SemiBold.ttf'], contains('№'.runes.single));
  });
}

/// Was bleibt, nach Datei.
const Map<String, String> _allowed = <String, String>{
  // Bleibt Emoji (J189).
  'kiosk_look.dart': '⛪🏟️🌉⛵🪶🧂🎓🗼',
  'leaderboard_section.dart': '🥇🥈🥉',
  'comment_reactions.dart': '❤️🤍',
  'play_parts.dart': '🦁🦊🦉🐻🦔🦦🦅🦡',
  // Eigener Test unten.
  'library_book_spine.dart': '№',
  // Nur im Probebetrieb der Rallye.
  'rally_trial_strip.dart': '▾▸',
  // Der Buchstabe č fehlt in neun von zehn Dateien, das Gerät hilft aus
  // (E-881).
  'city_intros.g.dart': 'č',
  'highlights.g.dart': 'č',
};
