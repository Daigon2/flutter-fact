/// Welche Reihen die Seite zeigt und wann nach Dauer gewählt werden kann.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// Ab so vielen Touren lohnt die Wahl nach Dauer (E20, Annahme „ab sechs“).
const int minToursForLengthChoice = 6;

/// Ob die Wahl nach Dauer über den Touren erscheint.
bool offersLengthChoice(int tourCount) => tourCount >= minToursForLengthChoice;

/// Die Stufen der Wahl nach Dauer. Die Grenzen sind eine Annahme.
enum TourLength {
  /// Bis eine Stunde.
  short,

  /// Bis zwei Stunden.
  medium,

  /// Darüber.
  long;

  /// Die Stufe zu einer Dauer.
  static TourLength ofMinutes(int minutes) => minutes <= 60
      ? short
      : minutes <= 120
      ? medium
      : long;
}

/// Die Reihen mit Inhalt in der Reihenfolge der Seite. „Rätsel und Spiele“ nur
/// mit [hasGames].
List<DiscoverRowKind> visibleRows(
  DiscoverContent content, {
  required bool hasGames,
}) => <DiscoverRowKind>[
  for (final DiscoverRowKind kind in DiscoverRowKind.values)
    if ((hasGames || kind != DiscoverRowKind.games) &&
        content.itemsOf(kind).isNotEmpty)
      kind,
];
