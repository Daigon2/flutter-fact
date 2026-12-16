/// Die Stadt-Aufnäher auf dem Rucksack der Spielfigur (P31),
/// `02_Frontend/app/kiosk.jsx:141-147` am Stand `e24d67d`.
///
/// ## Die Regel der Quelle
///
/// ```js
/// out.patches = Object.keys(per).filter(k => per[k].have >= 10)
///   .sort((a, b) => per[b].have - per[a].have).slice(0, 4)
///   .map(k => walletCity(k, 'de').color)
/// ```
///
/// **Jede** Stadt mit mindestens zehn gesammelten Geschichten bekommt einen
/// Aufnäher, nicht nur die, in der man gerade steht. Das ist dieselbe Zählung
/// wie die Medaille „Globetrotter“ (`medals.jsx:73`): der Aufnäher zeigt, wo
/// man schon war. Die Begründung und alle Fundstellen stehen in
/// `docs/rebuild/p31-figur.md`.
///
/// ## Warum über das Regal und nicht eigens gezählt
///
/// [libraryShelfOf] zählt schon je Stadt, wie viele Fakten gesammelt sind,
/// mit derselben Zuordnung Fakt zu Stadt wie der Reiseführer und mit der
/// Palette je Stadt. Eine zweite Zählung daneben könnte nur auseinanderlaufen:
/// der Buchrücken sagte dann zehn und der Rucksack hätte keinen Aufnäher.
///
/// Reine Funktion ohne Riverpod und ohne Flutter, wie das Regal.
library;

import 'package:fact_app/features/collection/application/library_shelf.dart';

/// Ab wie vielen gesammelten Geschichten eine Stadt einen Aufnäher bekommt,
/// `per[k].have >= 10` (`kiosk.jsx:145`). Einschließlich.
const int avatarPatchMinimumStories = 10;

/// Wie viele Aufnäher der Rucksack trägt, `.slice(0, 4)` (`kiosk.jsx:146`).
///
/// Vier, weil das Modell genau vier Plätze hat (`patchSlots`,
/// `tourist-character.js`).
const int avatarPatchMaximum = 4;

/// Die Farben der Aufnäher für [shelf], als `0xRRGGBB` ohne Deckkraft.
///
/// **Reihenfolge:** absteigend nach gesammelten Geschichten. Bei Gleichstand
/// gilt die Regalfolge, weil die Sortierung stabil ist; die Quelle nimmt dort
/// die Reihenfolge, in der die Städte in den Faktdaten zuerst vorkommen. Das
/// unterscheidet sich nur, wenn mehr als vier Städte die Schwelle erreichen
/// und zwei davon gleichauf liegen.
///
/// **Farbe:** `palette.color`, die Hauptfarbe des Bandes. Eine Stadt ohne
/// eigene Palette bekommt die Vorgabe, genau wie `walletCity` in der Quelle
/// (`wallet-colors.jsx:187-195`).
///
/// **Zahlen statt Zeichenketten**, weil die Farben über die Brücke in den
/// WebView gehen. Eine Zahl kann dort nichts einschleusen; siehe
/// `avatar_bridge.dart`, „Kein Wert kommt von außen“.
List<int> avatarPatchColorsOf(Iterable<LibraryVolume> shelf) {
  final List<LibraryVolume> earned =
      shelf
          .where(
            (LibraryVolume volume) =>
                volume.collected >= avatarPatchMinimumStories,
          )
          .toList()
        // `List.sort` ist in Dart nicht garantiert stabil, deshalb die
        // Regalfolge ausdrücklich als zweiter Schlüssel.
        ..sort(_byCollectedThenShelf(shelf.toList()));
  return <int>[
    for (final LibraryVolume volume in earned.take(avatarPatchMaximum))
      _rgbOf(volume.palette.color),
  ];
}

Comparator<LibraryVolume> _byCollectedThenShelf(List<LibraryVolume> shelf) =>
    (LibraryVolume a, LibraryVolume b) {
      final int byCount = b.collected.compareTo(a.collected);
      return byCount != 0 ? byCount : shelf.indexOf(a) - shelf.indexOf(b);
    };

/// `#1E5FAD` als `0x1E5FAD`.
///
/// Die Paletten sind erzeugt und tragen immer sechs Hexziffern mit `#`; ein
/// Test über alle Paletten hält das fest. Was trotzdem nicht passt, wird
/// schwarz statt zu werfen: ein falscher Aufnäher ist kleiner als eine Karte,
/// die nicht baut.
int _rgbOf(String hex) {
  final String digits = hex.startsWith('#') ? hex.substring(1) : hex;
  if (digits.length != 6) {
    return 0;
  }
  return int.tryParse(digits, radix: 16) ?? 0;
}
