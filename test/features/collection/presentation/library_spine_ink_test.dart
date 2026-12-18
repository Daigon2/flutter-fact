import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/presentation/library_spine_ink.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/text_contrast.dart';

/// Schrift auf den Buchrücken, J47 (P58).
void main() {
  Color body(WalletCityRecord city) =>
      Color(0xFF000000 | int.parse(city.color.substring(1), radix: 16));

  const white = Color(0xFFFFFFFF);

  test('es gibt zwölf Städte mit eigener Farbe', () {
    expect(walletCityRecords, hasLength(12));
  });

  for (final WalletCityRecord city in <WalletCityRecord>[
    ...walletCityRecords,
    walletCityDefault,
  ]) {
    final String name = city.key.isEmpty ? 'Vorgabe' : city.key;

    test('$name ${city.color}: die Schrift mit dem höheren Kontrast', () {
      final LibrarySpineInk ink = librarySpineInkOn(body(city));
      final double light = contrastRatioOf(white, body(city));
      final double dark = contrastRatioOf(libraryBookDarkInk, body(city));

      expect(ink.text, light >= dark ? white : libraryBookDarkInk);
      // Titel 12 px und Zähler 9 px sind beide kleine Schrift: 4,5 : 1.
      expect(contrastRatioOf(ink.text, body(city)), greaterThanOrEqualTo(4.5));
    });

    test('$name ${city.color}: der Zähler auf seiner Platte', () {
      final LibrarySpineInk ink = librarySpineInkOn(body(city));
      final Color plate = Color.alphaBlend(ink.plate, body(city));

      expect(ink.text.a, 1, reason: 'deckend, nicht halbtransparent');
      expect(contrastRatioOf(ink.text, plate), greaterThanOrEqualTo(4.5));
    });
  }

  test('nur Weimar (Ocker) bekommt dunkle Schrift', () {
    final List<String> dark = <String>[
      for (final WalletCityRecord city in walletCityRecords)
        if (librarySpineInkOn(body(city)).text == libraryBookDarkInk) city.key,
    ];

    expect(dark, <String>['weimar']);
  });

  test('dunkle Schrift trägt eine helle Platte und keinen Schatten', () {
    final LibrarySpineInk ink = librarySpineInkOn(const Color(0xFF9A7C10));

    expect(ink.plate.computeLuminance(), greaterThan(0.5));
    expect(ink.shadows, isEmpty);
  });

  test('ein heller Grund wählt dunkel, ein dunkler weiß', () {
    expect(librarySpineInkOn(const Color(0xFFF5C518)).text, libraryBookDarkInk);
    expect(librarySpineInkOn(const Color(0xFF0D3A6B)).text, white);
  });
}
