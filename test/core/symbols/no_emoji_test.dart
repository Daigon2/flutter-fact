import 'dart:io';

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
    'lib/features/identity/presentation/widgets/bubble_pin.dart',
    'lib/features/collection/presentation/library_chapter_look.dart',
    'lib/app/editorial',
    'lib/app/onboarding',
    'lib/app/rally',
    'lib/app/tours',
  ];
  // Die Mannschaften der Rallye bleiben (J189).
  const Set<String> kept = <String>{'play_parts.dart'};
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
                .where((File file) => !kept.any(file.path.endsWith))
                .toList()
          : <File>[File(path)];
      expect(files, isNotEmpty);
      final List<String> found = <String>[
        for (final File file in files)
          for (final DartStringLiteral literal in dartStringLiterals(
            file.readAsStringSync(),
          ))
            if (emoji.hasMatch(literal.value))
              '${file.path}:${literal.line} ${literal.value}',
      ];
      expect(found, isEmpty);
    });
  }
}
