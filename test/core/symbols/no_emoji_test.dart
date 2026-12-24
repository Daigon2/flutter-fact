import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/dart_string_literals.dart';

/// Wo die eigenen Zeichen schon stehen, kommt kein Emoji zurück (P140).
///
/// Teil 2 bis 4 tragen ihre Ordner hier ein, sobald sie umgestellt sind.
void main() {
  const List<String> done = <String>[
    'lib/core/symbols',
    'lib/core/widgets',
    'lib/features/discovery',
    'lib/features/creator',
    'lib/features/editorial',
    'lib/features/tours',
    'lib/features/rally',
    'lib/features/facts/application/fact_category.dart',
    'lib/features/facts/presentation/widgets/fact_sheet_parts.dart',
    'lib/features/facts/presentation/widgets/fact_story_head.dart',
    'lib/features/collection/presentation',
    'lib/features/progression/domain',
    'lib/features/progression/presentation',
    'lib/features/profile',
    'lib/features/identity',
    'lib/features/city',
    'lib/features/comments',
    'lib/features/settings',
    'lib/app/broken_screen.dart',
    'lib/app/kiosk',
    'lib/app/profile',
    'lib/app/routing/app_routes.dart',
    'lib/app/editorial',
    'lib/app/onboarding',
    'lib/app/rally',
    'lib/app/tours',
  ];
  // Was selbst Inhalt ist und Emoji bleibt (J189).
  const Map<String, List<String>> kept = <String, List<String>>{
    // Die Sticker.
    'kiosk_look.dart': <String>['⛪', '🏟️', '🌉', '⛵', '🪶', '🧂', '🎓', '🗼'],
    // Die Plätze 1 bis 3.
    'leaderboard_section.dart': <String>['🥇', '🥈', '🥉'],
    // Das Herz.
    'comment_reactions.dart': <String>['❤️', '🤍'],
    // Die Mannschaften der Rallye.
    'play_parts.dart': <String>['🦁', '🦊', '🦉', '🐻', '🦔', '🦦', '🦅', '🦡'],
  };
  // Haken und Kreuz in einfacher Form sind Schriftzeichen.
  final RegExp letterlike = RegExp('[✓✗]');
  final RegExp emoji = RegExp(
    '[\u{1F000}-\u{1FAFF}\u{2300}-\u{23FF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]',
    unicode: true,
  );

  for (final String path in done) {
    test('$path malt kein Emoji', () {
      final List<File> files = FileSystemEntity.isDirectorySync(path)
          ? Directory(path)
                .listSync(recursive: true)
                .whereType<File>()
                .where((File file) => file.path.endsWith('.dart'))
                .toList()
          : <File>[File(path)];
      expect(files, isNotEmpty);
      final List<String> found = <String>[
        for (final File file in files)
          for (final DartStringLiteral literal in dartStringLiterals(
            file.readAsStringSync(),
          ))
            if (emoji.hasMatch(literal.value.replaceAll(letterlike, '')) &&
                !(kept[file.uri.pathSegments.last]?.contains(literal.value) ??
                    false))
              '${file.path}:${literal.line} ${literal.value}',
      ];
      expect(found, isEmpty);
    });
  }

  test('diese Texte tragen ihr Zeichen nicht mehr selbst', () {
    for (final AppLanguage language in AppLanguage.values) {
      final AppStrings strings = AppStrings.of(language);
      for (final String key in <String>[
        'audio.dialog.title',
        'wallet.savedEmpty',
        'tour.start.here',
        'tour.start.other',
      ]) {
        expect(strings.text(key), isNot(contains(emoji)), reason: key);
      }
    }
  });
}
