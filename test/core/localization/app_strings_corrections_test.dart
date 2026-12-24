import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/app_strings_corrections.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
import 'package:flutter_test/flutter_test.dart';

/// Texte, die hier anders lauten als im Prototyp (P121, E-567).
void main() {
  final RegExp placeholder = RegExp(r'\{[A-Za-z_][A-Za-z0-9_]*\}');
  Set<String> placeholders(String text) =>
      placeholder.allMatches(text).map((Match m) => m.group(0)!).toSet();

  for (final AppLanguage language in AppLanguage.values) {
    final Map<String, ({String was, String now})> corrections =
        correctedTextsByLanguage[language] ??
        const <String, ({String was, String now})>{};

    test('${language.code}: jede Änderung ersetzt genau den Text, der im '
        'Prototyp steht', () {
      for (final MapEntry<String, ({String was, String now})> entry
          in corrections.entries) {
        expect(
          entry.value.was,
          generatedTextsByLanguage[language.code]![entry.key],
          reason: '${entry.key}: der Prototyp sagt inzwischen etwas anderes',
        );
        expect(entry.value.now, isNot(entry.value.was), reason: entry.key);
        expect(
          placeholders(entry.value.now),
          placeholders(entry.value.was),
          reason: entry.key,
        );
      }
    });
  }

  test('die Änderung gilt vor der erzeugten Tabelle', () {
    final MapEntry<String, ({String was, String now})> any =
        correctedTextsByLanguage[AppLanguage.en]!.entries.firstWhere(
          (MapEntry<String, ({String was, String now})> e) =>
              placeholders(e.value.now).isEmpty,
        );
    expect(AppStrings.of(AppLanguage.en).text(any.key), any.value.now);
  });

  group('auf Englisch ein Wort je Sache', () {
    // Nur was die App zeigt: die erzeugte Tabelle trägt auch Texte, die
    // niemand mehr benutzt.
    final Map<String, String> shown = <String, String>{
      for (final MapEntry<String, ({String was, String now})> e
          in correctedTextsByLanguage[AppLanguage.en]!.entries)
        e.key: e.value.now,
      ...supplementTextsFor(AppLanguage.en),
    };
    for (final (String word, RegExp old) in <(String, RegExp)>[
      ('puzzle', RegExp('riddle', caseSensitive: false)),
      ('story', RegExp(r'\bfacts?\b')),
      ('hint', RegExp(r'\b(tips?|clue)\b', caseSensitive: false)),
      ('shop', RegExp('kiosk', caseSensitive: false)),
      ('stop', RegExp(r'\bstations?\b', caseSensitive: false)),
      ('avatar', RegExp(r'\b(character|figure)\b', caseSensitive: false)),
      ('leaderboard', RegExp(r'\branking\b', caseSensitive: false)),
      ('email', RegExp('e-mail', caseSensitive: false)),
    ]) {
      test('„$word“', () {
        final List<String> wrong = <String>[
          for (final MapEntry<String, String> e in shown.entries)
            if (!_otherMeaning.contains(e.key) &&
                old.hasMatch(e.value.replaceAll(placeholder, '')))
              '${e.key}: ${e.value}',
        ];
        expect(wrong, isEmpty);
      });
    }
  });

  test('die Auslassungspunkte kleben am Wort, wie im Englischen üblich', () {
    final List<String> wrong = <String>[
      for (final MapEntry<String, String> e in supplementTextsFor(
        AppLanguage.en,
      ).entries)
        if (e.value.contains(' …')) e.key,
    ];
    expect(wrong, isEmpty);
  });
}

/// Hier heißt das Wort etwas anderes.
const Set<String> _otherMeaning = <String>{
  // Ein Ratschlag, kein Hinweis zu einem Rätsel.
  'audio.dialog.bodyTrue',
  // „There’s a character in there“: ein Schriftzeichen.
  'round.name.hidden',
  'round.join.wrongCharacter',
};
