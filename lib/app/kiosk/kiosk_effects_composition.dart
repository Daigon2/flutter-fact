/// Übersetzt Kiosk-Teile in das, was Karte und Reisebuch zeigen, P44d.
///
/// Derselbe Grund wie `avatar_outfit_composition.dart`: die Teile und ihr
/// Aussehen gehören `progression`, Spur und Funkeln `discovery`, Einband und
/// Sticker `collection`, und nur `lib/app/` sieht alle (Regel 8 und 10).
/// `bootstrap.dart` setzt damit `mapWalkTrailStyleProvider`,
/// `mapCollectSparkleProvider`, `libraryCoverProvider` und
/// `libraryStickersProvider`.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter/painting.dart';

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Die Spur zu dem, was auf `trail` angezogen ist (`screen-map.jsx:2813`:
/// `trail_gold` ist golden, jede andere Spur Punkte). Ein Teil ohne Aussehen
/// im Bundle ergibt keine Spur.
MapWalkTrailStyle? mapWalkTrailStyleOfItems(Map<String, String> itemsBySlot) {
  final String? key = itemsBySlot['trail'];
  if (key == null || !key.startsWith('trail_') || kioskLookOf(key) == null) {
    return null;
  }
  return key == 'trail_gold'
      ? MapWalkTrailStyle.gold
      : MapWalkTrailStyle.footprints;
}

/// Ob ein bekanntes Funkeln angezogen ist (`mapSparkleOn`, `:2771-2777`).
bool collectSparkleOfItems(Map<String, String> itemsBySlot) {
  final String? key = itemsBySlot['sparkle'];
  return key != null && key.startsWith('sparkle_') && kioskLookOf(key) != null;
}

/// Der Einband auf `cover` (`wltCoverItem`, `screen-wallet.jsx:190-196`),
/// `null` ohne oder für ein Teil ohne Verlauf.
LibraryCover? libraryCoverOfItems(Map<String, String> itemsBySlot) {
  final String? key = itemsBySlot['cover'];
  final KioskLook? look = key == null ? null : kioskLookOf(key);
  final Color? from = look?.from;
  final Color? to = look?.to;
  if (!(key?.startsWith('cover_') ?? false) || from == null || to == null) {
    return null;
  }
  return LibraryCover(from: _hex(from), to: _hex(to));
}

/// Die Sticker aus [ownedKeys] je Bandschlüssel, in Katalogfolge, mit ihrem
/// Namen in [strings] (`wltStickersFor`, `:217-222`).
Map<String, List<LibrarySticker>> libraryStickersOf(
  Set<String> ownedKeys,
  AppStrings strings,
) {
  final Map<String, List<LibrarySticker>> out =
      <String, List<LibrarySticker>>{};
  for (final MapEntry<String, KioskLook> entry in kioskLooks.entries) {
    final String? city = entry.value.city;
    final String? glyph = entry.value.glyph;
    if (city == null || glyph == null || !ownedKeys.contains(entry.key)) {
      continue;
    }
    out
        .putIfAbsent(libraryCityKeyOfName(city), () => <LibrarySticker>[])
        .add(
          LibrarySticker(
            glyph: glyph,
            label: kioskItemName(strings, entry.key),
          ),
        );
  }
  return out;
}
