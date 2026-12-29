/// Wie das Blatt „Entdecken“ und die Karte zusammenleben (P173). Aus der
/// gewünschten Stufe und der Lage der Karte folgt, was zu sehen ist.
library;

/// Die drei Höhen des Blatts.
enum SheetStage {
  /// Nur die Pillenreihe, keine Blattfläche.
  small,

  /// Kopf und erste Karte.
  medium,

  /// Die ganze Seite.
  full,
}

/// Was auf der Karte neben dem Blatt gerade los ist.
enum MapSituation {
  /// Unten steht eine Karte: Ballon angetippt oder Fakt in Sammelweite.
  bottomCard,

  /// Ein Rundgang wird geplant.
  planning,

  /// Ein Rundgang läuft.
  tour,

  /// Eine Jagd läuft.
  hunt,

  /// Ein Weg zum Ziel liegt auf der Karte.
  route,

  /// Der einmalige Hinweis steht an.
  hint,

  /// Eine Runde mit Freunden läuft.
  friendsRound,

  /// Das Tutorial zeigt auf Dinge, die das Blatt verdecken würde.
  tutorial,
}

/// Ob die Einladung zur Stadt neben dem Blatt stehen darf (E24). Nie über dem
/// vollen.
bool allowsCityInvite(SheetStage wanted) => wanted != SheetStage.full;

/// Die Stufe, in der das Blatt zu sehen ist, `null`, wenn es weg ist.
///
/// [wanted] bleibt dabei unberührt: endet die Lage, kommt die alte Stufe
/// wieder.
SheetStage? visibleSheetStage(SheetStage wanted, Set<MapSituation> situations) {
  // Alles außer dem Tutorial braucht den Platz ganz.
  if (situations.any((MapSituation s) => s != MapSituation.tutorial)) {
    return null;
  }
  return situations.contains(MapSituation.tutorial) ? SheetStage.small : wanted;
}
