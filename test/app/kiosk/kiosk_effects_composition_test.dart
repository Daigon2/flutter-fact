import 'package:fact_app/app/kiosk/kiosk_effects_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/collection/kiosk_covers.dart';

void main() {
  test('Spur: Gold ist Gold, die Fußspur Punkte, ohne Spur nichts', () {
    expect(
      mapWalkTrailStyleOfItems(<String, String>{'trail': 'trail_gold'}),
      MapWalkTrailStyle.gold,
    );
    expect(
      mapWalkTrailStyleOfItems(<String, String>{'trail': 'trail_dots'}),
      MapWalkTrailStyle.footprints,
    );
    expect(mapWalkTrailStyleOfItems(const <String, String>{}), isNull);
    // Ein Teil, das die App nicht kennt, zeichnet nichts Erfundenes.
    expect(
      mapWalkTrailStyleOfItems(<String, String>{'trail': 'trail_neu'}),
      isNull,
    );
  });

  test('Funkeln nur mit angezogenem, bekanntem Teil', () {
    expect(
      collectSparkleOfItems(<String, String>{'sparkle': 'sparkle_collect'}),
      isTrue,
    );
    expect(collectSparkleOfItems(const <String, String>{}), isFalse);
    expect(
      collectSparkleOfItems(<String, String>{'trail': 'trail_dots'}),
      isFalse,
    );
  });

  test('Einband aus dem Verlauf des Teils', () {
    expect(
      libraryCoverOfItems(<String, String>{'cover': 'cover_ink'}),
      const LibraryCover(from: '#1F2A44', to: '#0E1424'),
    );
    expect(libraryCoverOfItems(const <String, String>{}), isNull);
    // Ein Rahmen hat auch einen Verlauf, ist aber kein Einband.
    expect(
      libraryCoverOfItems(<String, String>{'cover': 'frame_simple'}),
      isNull,
    );
  });

  test('die Kontrastproben im Reisebuch kennen jeden Einband', () {
    final List<String> keys = kioskLooks.keys
        .where((String k) => k.startsWith('cover_'))
        .toList();
    expect(keys, <String>[for (final (String k, _) in kioskCovers) k]);
    for (final (String key, LibraryCover cover) in kioskCovers) {
      expect(libraryCoverOfItems(<String, String>{'cover': key}), cover);
    }
  });

  test('Sticker kleben nach Besitz auf dem Band ihrer Stadt', () {
    final AppStrings strings = AppStrings.of(AppLanguage.en);
    final Map<String, List<LibrarySticker>> stickers = libraryStickersOf(
      <String>{'sticker_goe', 'sticker_muc', 'cover_ink'},
      strings,
    );
    expect(stickers.keys.toSet(), <String>{'goettingen', 'muenchen'});
    expect(stickers['goettingen'], const <LibrarySticker>[
      LibrarySticker(glyph: '🎓', label: 'Goose Girl sticker'),
    ]);
    expect(libraryStickersOf(const <String>{}, strings), isEmpty);
  });

  test('jeder Sticker im Bundle hat eine Stadt mit Band', () {
    for (final MapEntry<String, KioskLook> e in kioskLooks.entries) {
      if (e.key.startsWith('sticker_')) {
        expect(e.value.city, isNotNull, reason: e.key);
      }
    }
  });
}
