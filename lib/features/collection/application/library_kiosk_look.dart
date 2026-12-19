/// Einband und Sticker aus dem Kiosk im Reisebuch (P44d).
///
/// Nähte wie bei der Kleidung der Figur (P44c): Kiosk-Teile gehören
/// `progression`, ihr Aussehen dort der Darstellung, und `collection` sieht
/// keins von beiden (Regel 8). `bootstrap.dart` setzt [libraryCoverProvider]
/// und [libraryStickersProvider] aus `lib/app/kiosk/kiosk_effects_composition.dart`.
/// Ohne Override (Tests, Gäste) gibt es weder Einband noch Sticker.
///
/// Quelle: `wltCoverItem`, `wltCity` und `wltStickersFor` in
/// `screen-wallet.jsx:188-222`.
library;

import 'dart:math' as math;

import 'package:fact_app/features/collection/application/generated/wallet_cities.g.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein gekaufter Einband: Verlauf von [from] nach [to], `#RRGGBB`.
final class LibraryCover {
  /// Erzeugt den Einband.
  const LibraryCover({required this.from, required this.to});

  /// Helle Seite des Verlaufs.
  final String from;

  /// Dunkle Seite des Verlaufs.
  final String to;

  @override
  bool operator ==(Object other) =>
      other is LibraryCover && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

/// Ein Sticker auf dem Band seiner Stadt: Zeichen und vorgelesener Name.
final class LibrarySticker {
  /// Erzeugt den Sticker.
  const LibrarySticker({required this.glyph, required this.label});

  /// Das Bild, ein Emoji wie in der Quelle.
  final String glyph;

  /// Der Name des Teils in der App-Sprache (`aria-label`, `:470`).
  final String label;

  @override
  bool operator ==(Object other) =>
      other is LibrarySticker && other.glyph == glyph && other.label == label;

  @override
  int get hashCode => Object.hash(glyph, label);
}

/// Der angezogene Einband, `null` heißt Stadtfarben.
final libraryCoverProvider = Provider<LibraryCover?>((ref) => null);

/// Die gekauften Sticker je Bandschlüssel. Besitz und nicht Auswahl: wer
/// einen Sticker hat, auf dessen Band klebt er (`wltStickersFor`, `:217-222`).
final libraryStickersProvider = Provider<Map<String, List<LibrarySticker>>>(
  (ref) => const <String, List<LibrarySticker>>{},
);

/// Das Regal, wie es aussieht: mit Einband. Für Regal, Deckel, Kapitel und
/// Leser.
///
/// Getrennt von [libraryShelfProvider], weil die Aufnäher der Figur
/// (`avatarPatchColorsProvider`) weiter die Stadtfarbe tragen, wie in der
/// Quelle (`window.walletCity(k).color`, `kiosk.jsx:147`).
final libraryShownShelfProvider = Provider<AsyncValue<List<LibraryVolume>>>((
  ref,
) {
  final LibraryCover? cover = ref.watch(libraryCoverProvider);
  return ref
      .watch(libraryShelfProvider)
      .whenData(
        (List<LibraryVolume> volumes) => <LibraryVolume>[
          for (final LibraryVolume volume in volumes)
            libraryVolumeWithCover(volume, cover),
        ],
      );
});

/// [volume] im Einband [cover], unverändert ohne.
LibraryVolume libraryVolumeWithCover(
  LibraryVolume volume,
  LibraryCover? cover,
) {
  if (cover == null) {
    return volume;
  }
  return LibraryVolume(
    cityKey: volume.cityKey,
    name: volume.name,
    palette: libraryPaletteWithCover(volume.palette, cover),
    hasOwnPalette: volume.hasOwnPalette,
    collected: volume.collected,
    total: volume.total,
  );
}

/// Die Farben von [base] im Einband [cover], `wltCity` (`:197-209`).
///
/// Ein heller Einband (`wltLuma(to) > 0.3`, Leinen und Goldschnitt) wird
/// für weiße Schrift abgedunkelt: die Mitte um 35, die dunkle Seite um 45
/// Prozent. Name, Region und Bandnummer bleiben die der Stadt.
WalletCityRecord libraryPaletteWithCover(
  WalletCityRecord base,
  LibraryCover cover,
) {
  final bool light = _luma(cover.to) > 0.3;
  return (
    key: base.key,
    name: base.name,
    initial: base.initial,
    bandNo: base.bandNo,
    region: base.region,
    color: light ? _darkenForWhite(cover.from, 0.35) : cover.from,
    colorDk: light ? _darken(cover.to, 0.45) : cover.to,
    colorLt: cover.from,
    accent: base.accent,
  );
}

List<int> _channels(String hex) {
  final String h = hex.replaceFirst('#', '');
  return <int>[
    for (int i = 0; i < 6; i += 2) int.parse(h.substring(i, i + 2), radix: 16),
  ];
}

/// `wltLuma`: Gewichte nach Rec. 709 auf den Kanälen ohne Linearisierung.
double _luma(String hex) {
  final List<int> c = _channels(hex);
  return 0.2126 * c[0] / 255 + 0.7152 * c[1] / 255 + 0.0722 * c[2] / 255;
}

/// Dunkelt [hex] um mindestens [f] ab und so lange in Schritten von 5
/// Prozent weiter, bis weiße Schrift darauf 6 zu 1 erreicht (E-189).
///
/// Die Quelle nimmt fest 35 Prozent. Beim Leinen ergibt das `#8C8472`, Weiß
/// darauf 3,7 zu 1: genau die weiße Schrift, für die sie abdunkelt, ist dort
/// zu blass. 6 und nicht 4,5, weil die Chips der Kapitel-Kopfkarte einen
/// weißen Schleier über die Farbe legen; gemessen mit `expectMeetsGuidelines`
/// reichten 4,5 und 5,5 nicht (4,28 zu 1 im Chip), 6 schon. Leinen wird damit
/// `#615B4F`. Goldschnitt erreicht mit 35 Prozent schon 6,6 und bleibt, wie
/// in der Quelle.
String _darkenForWhite(String hex, double f) {
  double factor = f;
  String out = _darken(hex, factor);
  while (_contrastWithWhite(out) < 6 && factor < 1) {
    factor += 0.05;
    out = _darken(hex, factor);
  }
  return out;
}

/// Kontrast von Weiß auf [hex] nach WCAG 2.1.
double _contrastWithWhite(String hex) {
  double linear(int c) {
    final double s = c / 255;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4) as double;
  }

  final List<int> c = _channels(hex);
  final double l =
      0.2126 * linear(c[0]) + 0.7152 * linear(c[1]) + 0.0722 * linear(c[2]);
  return 1.05 / (l + 0.05);
}

/// `wltDarken`: jeder Kanal um den Anteil [f] Richtung Schwarz.
String _darken(String hex, double f) {
  final String out = _channels(hex)
      .map((int c) => (c * (1 - f)).round().toRadixString(16).padLeft(2, '0'))
      .join();
  return '#${out.toUpperCase()}';
}
