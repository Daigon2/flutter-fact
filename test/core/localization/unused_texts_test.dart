import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings_corrections.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_sources.dart';

/// Handgepflegte Texte, die niemand mehr zeigt, fliegen raus (E-853).
///
/// Die erzeugten Dateien prüft das nicht: Sie kommen aus der PWA, und der
/// Generator schriebe einen gelöschten Schlüssel beim nächsten Lauf zurück.
void main() {
  final Map<String, String> sources = <String, String>{
    ...appSources(),
    // Auch diese Datei nennt Schlüssel, die sie selbst zeigt.
    'failed_text.dart': File(
      'lib/core/localization/failed_text.dart',
    ).readAsStringSync(),
  };

  Set<String> unused(Set<String> keys) =>
      keys.difference(usedTextKeys(keys, sources));

  test('die Ergänzung', () {
    expect(
      unused(supplementTextsFor(AppLanguage.de).keys.toSet())
        // Gehört der Rallye, an der gerade gebaut wird (E-882).
        ..remove('rally.meet.failed'),
      isEmpty,
    );
  });

  test('die Korrekturen', () {
    expect(
      unused(<String>{
        for (final AppLanguage language in AppLanguage.values)
          ...correctedTextsByLanguage[language]!.keys,
      }),
      isEmpty,
    );
  });
}
