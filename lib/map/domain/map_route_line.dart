/// Eine Linie auf der Karte: ein Weg aus mindestens zwei Punkten. P27d.
///
/// ## Zustand und nicht Ereignis, wie `MapOverlay`
///
/// Eine Linie liegt, bis jemand sie ersetzt oder entfernt. Kommt sie, bevor
/// eine Karte steht, hält der Host sie fest und zeichnet sie beim Binden,
/// genau wie eine Überlagerung. Wer sie mit jeder Ortung neu setzt, ersetzt
/// nur die Daten; Quelle und Ebenen entstehen einmal.
///
/// ## Warum hier kein Aussehen steht
///
/// Die Verhaltensquelle zeichnet beide Wege, den Rundgang und „Weg zeigen“,
/// mit **demselben** Aussehen (`screen-map.jsx:771-774`: „Wege auf der Karte
/// einheitlich in FACT-Orange“, Janek 23.10.2026). Ein Aussehen, das es nur
/// einmal gibt, gehört nicht in den Vertrag; es liegt beim Host, wie das der
/// Gruppen (`map_overlay_host.dart`, „Warum das Aussehen der Gruppen hier
/// liegt“). Der Auslöser, ab dem das nicht mehr trägt, ist dieselbe Sorte:
/// eine zweite Linie, die anders aussehen soll.
///
/// ## Was die Linie nicht weiß
///
/// Wohin sie führt. Ein Fakt, eine Tour oder ein Stopp sind Begriffe der
/// Features (Regel 18); der Host bekommt nur Koordinaten und eine Kennung.
library;

import 'package:fact_app/map/domain/map_position.dart';

/// Eine Linie aus [path], unter der Kennung [id].
final class MapRouteLine {
  /// Erzeugt eine Linie.
  ///
  /// **Wirft bei weniger als zwei Punkten.** Ein GeoJSON-`LineString` braucht
  /// mindestens zwei Positionen (RFC 7946 §3.1.4), und MapLibre zeichnet eine
  /// kürzere Linie gar nicht, ohne Fehlermeldung. Die Ausnahme macht aus dem
  /// lautlosen Fehler am Gerät einen lauten im Test. Zwei gleiche Punkte sind
  /// erlaubt: das ist eine Linie der Länge null, und die zeichnet nichts
  /// Sichtbares, aber auch nichts Falsches.
  MapRouteLine({required this.id, required List<MapPosition> path})
    : path = List<MapPosition>.unmodifiable(path) {
    if (path.length < 2) {
      throw ArgumentError.value(
        path.length,
        'path',
        'Eine Linie braucht mindestens zwei Punkte',
      );
    }
  }

  /// Die Kennung, eindeutig unter den Linien einer Karte.
  final String id;

  /// Die Punkte in Zeichenreihenfolge, unveränderlich.
  final List<MapPosition> path;

  @override
  bool operator ==(Object other) {
    if (other is! MapRouteLine || other.id != id) {
      return false;
    }
    if (other.path.length != path.length) {
      return false;
    }
    for (int i = 0; i < path.length; i++) {
      if (other.path[i] != path[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(id, Object.hashAll(path));

  /// Ohne Koordinaten: der erste Punkt ist regelmäßig die Position des
  /// Nutzers, und die gehört nicht ins Log (`docs/engineering/security.md`
  /// §6).
  @override
  String toString() => 'MapRouteLine($id, ${path.length} Punkte)';
}
