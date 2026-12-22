import 'dart:io';

import 'package:fact_app/app/licenses/bundled_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Schriften und three.js auf der Lizenzseite (P95, E-267).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String textOf(LicenseEntry entry) =>
      entry.paragraphs.map((LicenseParagraph p) => p.text).join('\n');

  test('jede mitgelieferte Schrift und three.js haben ihren Text', () async {
    final Map<String, String> texts = <String, String>{
      await for (final LicenseEntry entry in bundledLicenses())
        entry.packages.single: textOf(entry),
    };
    expect(texts.keys, <String>[
      'DM Sans',
      'JetBrains Mono',
      'Nunito',
      'three.js',
    ]);
    for (final String font in <String>['DM Sans', 'JetBrains Mono', 'Nunito']) {
      expect(texts[font], contains('$font Project Authors'));
      expect(texts[font], contains('SIL OPEN FONT LICENSE Version 1.1'));
    }
    expect(texts['three.js'], contains('three.js authors'));
    expect(texts['three.js'], contains('Permission is hereby granted'));
    // Nur die Lizenz, nicht die Notizen für Entwickler drumherum.
    expect(texts['three.js'], isNot(contains('Schritt 18')));
    expect(texts['three.js'], isNot(contains('tourist-character')));
  });

  test('zu jeder Schriftfamilie in pubspec.yaml gibt es eine Lizenz', () {
    final Set<String> families = RegExp(r'- family: (\w+)')
        .allMatches(File('pubspec.yaml').readAsStringSync())
        .map((RegExpMatch m) => m.group(1)!)
        .toSet();
    expect(families, isNotEmpty);
    expect(families, <String>{
      for (final String name in bundledLicenseAssets.keys)
        if (name != 'three.js') name.replaceAll(' ', ''),
    });
  });

  test('nach der Anmeldung kennt die Lizenzseite sie', () async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    registerBundledLicenses();
    final Set<String> packages = <String>{
      await for (final LicenseEntry entry in LicenseRegistry.licenses)
        ...entry.packages,
    };
    expect(packages, containsAll(bundledLicenseAssets.keys));
  });

  test('der Start meldet sie an', () {
    // `bootstrap()` läuft in keinem Test ganz durch, und ein fehlender Aufruf
    // fiele niemandem auf.
    expect(
      File('lib/app/bootstrap.dart').readAsStringSync(),
      contains('\n  registerBundledLicenses();'),
    );
  });
}
