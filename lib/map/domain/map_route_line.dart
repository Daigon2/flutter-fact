/// Eine Linie auf der Karte: ein Weg aus mindestens zwei Punkten. P27d.
///
/// ## Zustand und nicht Ereignis, wie `MapOverlay`
///
/// Eine Linie liegt, bis jemand sie ersetzt oder entfernt. Kommt sie, bevor
/// eine Karte steht, hält der Host sie fest und zeichnet sie beim Binden,
/// genau wie eine Überlagerung. Wer sie mit jeder Ortung neu setzt, ersetzt
/// nur die Daten; Quelle und Ebenen entstehen einmal.
///
/// ## Aussehen: der Weg hat keins im Vertrag, die Spur schon (P44d)
///
/// Die Verhaltensquelle zeichnet beide Wege, den Rundgang und „Weg zeigen“,
/// mit **demselben** Aussehen (`screen-map.jsx:771-774`: „Wege auf der Karte
/// einheitlich in FACT-Orange“). Dieses Aussehen liegt beim Host, eine
/// Linie aus [MapRouteLine.new] bekommt es.
///
/// Mit P44d kam der Auslöser, den dieser Kopf seit P27d nannte: eine zweite
/// Linie, die anders aussieht. Die gekaufte Spur (`trail_dots`,
/// `trail_gold`, `screen-map.jsx:2802-2843`) hat zwei oder drei Striche, je
/// Theme andere Farben, und ihre Breite wächst mit dem Zoom. Sie kommt über
/// [MapRouteLine.styled] mit eigenen [MapLineStroke]s. Farben stehen hier als
/// ARGB-Zahl, weil `map/domain` kein Flutter kennt; woher sie kommen
/// (`lib/core/theme`), entscheidet der Aufrufer.
///
/// ## Was die Linie nicht weiß
///
/// Wohin sie führt und wem sie gehört. Ein Fakt, eine Tour, ein Stopp oder
/// ein Kiosk-Teil sind Begriffe der Features (Regel 18); der Host bekommt
/// nur Koordinaten, Striche und eine Kennung.
library;

import 'package:fact_app/map/domain/map_position.dart';

/// Ein Strich einer Linie mit eigenem Aussehen, eine Ebene im Karten-SDK.
final class MapLineStroke {
  /// Erzeugt einen Strich.
  const MapLineStroke({
    required this.name,
    required this.color,
    required this.width,
    this.opacity = 1,
    this.blur = 0,
    this.dash,
  });

  /// Teil der Ebenen-Kennung, eindeutig unter den Strichen einer Linie.
  final String name;

  /// Farbe als `0xAARRGGBB`; der Alphakanal wird nicht gezeichnet, die
  /// Deckkraft steht in [opacity] (`line-opacity`).
  final int color;

  /// Breite bei Zoom 17. Bei 13 sind es 60 Prozent, bei 20 160 Prozent,
  /// wie `width(base)` in `screen-map.jsx:2817`.
  final double width;

  /// Deckkraft von 0 bis 1.
  final double opacity;

  /// Unschärfe in Pixeln (`line-blur`), 0 heißt scharf.
  final double blur;

  /// Strich und Lücke in Linienbreiten (`line-dasharray`), `null` heißt
  /// durchgezogen.
  final List<double>? dash;

  @override
  bool operator ==(Object other) =>
      other is MapLineStroke &&
      other.name == name &&
      other.color == color &&
      other.width == width &&
      other.opacity == opacity &&
      other.blur == blur &&
      _sameList(other.dash, dash);

  @override
  int get hashCode => Object.hash(
    name,
    color,
    width,
    opacity,
    blur,
    dash == null ? null : Object.hashAll(dash!),
  );

  static bool _sameList(List<double>? a, List<double>? b) {
    if (a == null || b == null) {
      return a == b;
    }
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

/// Eine Linie aus einem oder mehreren Teilstücken, unter der Kennung [id].
final class MapRouteLine {
  /// Erzeugt eine Linie im Aussehen des Wegs.
  ///
  /// **Wirft bei weniger als zwei Punkten.** Ein GeoJSON-`LineString` braucht
  /// mindestens zwei Positionen (RFC 7946 §3.1.4), und MapLibre zeichnet eine
  /// kürzere Linie gar nicht, ohne Fehlermeldung. Die Ausnahme macht aus dem
  /// lautlosen Fehler am Gerät einen lauten im Test. Zwei gleiche Punkte sind
  /// erlaubt: das ist eine Linie der Länge null, und die zeichnet nichts
  /// Sichtbares, aber auch nichts Falsches.
  MapRouteLine({required String id, required List<MapPosition> path})
    : this._(id, <List<MapPosition>>[path], null);

  /// Erzeugt eine Linie mit eigenem Aussehen aus [segments], P44d.
  ///
  /// Ein Sprung zwischen zwei Teilstücken wird nicht verbunden
  /// (`MultiLineString`). Wirft wie [MapRouteLine.new] bei einem Teilstück
  /// unter zwei Punkten, außerdem ohne Teilstück und ohne Strich.
  MapRouteLine.styled({
    required String id,
    required List<List<MapPosition>> segments,
    required List<MapLineStroke> strokes,
  }) : this._(id, segments, strokes);

  MapRouteLine._(
    this.id,
    List<List<MapPosition>> segments,
    List<MapLineStroke>? strokes,
  ) : segments = List<List<MapPosition>>.unmodifiable(<List<MapPosition>>[
        for (final List<MapPosition> segment in segments)
          List<MapPosition>.unmodifiable(segment),
      ]),
      strokes = strokes == null
          ? null
          : List<MapLineStroke>.unmodifiable(strokes) {
    if (segments.isEmpty) {
      throw ArgumentError.value(0, 'segments', 'Mindestens ein Teilstück');
    }
    for (final List<MapPosition> segment in segments) {
      if (segment.length < 2) {
        throw ArgumentError.value(
          segment.length,
          'path',
          'Eine Linie braucht mindestens zwei Punkte',
        );
      }
    }
    if (strokes != null && strokes.isEmpty) {
      throw ArgumentError.value(0, 'strokes', 'Mindestens ein Strich');
    }
  }

  /// Die Kennung, eindeutig unter den Linien einer Karte.
  final String id;

  /// Die Teilstücke in Zeichenreihenfolge, unveränderlich.
  final List<List<MapPosition>> segments;

  /// Die Striche, oder `null` für das Aussehen des Wegs.
  final List<MapLineStroke>? strokes;

  /// Das erste Teilstück, bei einem Weg die ganze Linie.
  List<MapPosition> get path => segments.first;

  /// Ob [other] gleich aussieht, also ohne neue Ebenen auskommt.
  bool looksLike(MapRouteLine other) {
    final List<MapLineStroke>? mine = strokes;
    final List<MapLineStroke>? theirs = other.strokes;
    if (mine == null || theirs == null) {
      return mine == theirs;
    }
    if (mine.length != theirs.length) {
      return false;
    }
    for (int i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (other is! MapRouteLine || other.id != id || !looksLike(other)) {
      return false;
    }
    if (other.segments.length != segments.length) {
      return false;
    }
    for (int s = 0; s < segments.length; s++) {
      final List<MapPosition> a = segments[s];
      final List<MapPosition> b = other.segments[s];
      if (a.length != b.length) {
        return false;
      }
      for (int i = 0; i < a.length; i++) {
        if (a[i] != b[i]) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    Object.hashAll(<Object>[for (final List<MapPosition> s in segments) ...s]),
    strokes == null ? null : Object.hashAll(strokes!),
  );

  /// Ohne Koordinaten: der erste Punkt ist regelmäßig die Position des
  /// Nutzers, und die gehört nicht ins Log (`docs/engineering/security.md`
  /// §6).
  @override
  String toString() =>
      'MapRouteLine($id, ${segments.fold<int>(0, (int n, List<MapPosition> s) => n + s.length)} Punkte)';
}
