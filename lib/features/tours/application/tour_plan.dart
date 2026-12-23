/// Ein geplanter Rundweg und das Zeitmodell dahinter.
///
/// Die Zahlen stehen in `docs/rebuild/nv1-rundgang.md`, Abschnitt 4 und 4a.
library;

import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Wegmeter je Minute: 4,2 km/h.
const double tourWalkMetersPerMinute = 70;

/// Wegmeter je Meter Luftlinie. Gemessen waren es im Mittel 1,43, der
/// Prototyp rechnete mit 1,3 (E-381).
const double tourDetourFactor = 1.35;

/// Minuten je Stopp zum Lesen, Umschauen und Sammeln.
const double tourMinutesPerStop = 6;

/// Mehr Stopps hat kein Rundgang.
const int tourMaxStops = 20;

/// Ab so vielen Stopps ist es ein Rundgang.
const int tourMinStops = 3;

/// Unter diesem Anteil der gewünschten Zeit sagt das Blatt, dass die
/// Geschichten nicht mehr hergeben.
const double tourShortfallShare = 0.85;

/// Gehminuten für [meters] Luftlinie.
double tourWalkMinutes(double meters) =>
    meters * tourDetourFactor / tourWalkMetersPerMinute;

/// Wo der Stopp [fact] liegt. Nur für Fakten mit Ort.
MapPosition tourStopPosition(Fact fact) => MapPosition(
  latitude: fact.coordinates!.latitude,
  longitude: fact.coordinates!.longitude,
);

/// Ob [fact] zu einem der [topics] gehört.
bool tourTopicsMatch(Fact fact, Set<FactTopic> topics) => topics.any(
  (FactTopic topic) =>
      topic.categories.contains(FactCategory.ofId(fact.categoryId)),
);

/// Der Startpunkt als Punkt der Karte.
extension TourStartOnMap on TourStart {
  /// Derselbe Ort für Karte und Entfernungen.
  MapPosition get position =>
      MapPosition(latitude: latitude, longitude: longitude);
}

/// Ein Rundweg über [stops], vom Start und zurück.
///
/// Trägt alles, was eine Änderung braucht: Zeit, Themen und die entfernten
/// Stopps. „+ 1 Stopp“ holt nichts Entferntes zurück.
final class TourPlan {
  /// Erzeugt einen Plan. Normalerweise baut ihn der Planer; der gespeicherte
  /// Vorschlag wird hiermit wiederhergestellt.
  TourPlan({
    required this.start,
    required this.minutes,
    required List<Fact> stops,
    Set<FactTopic> topics = const <FactTopic>{},
    Set<FactId> removed = const <FactId>{},
  }) : stops = List<Fact>.unmodifiable(stops),
       topics = Set<FactTopic>.unmodifiable(topics),
       removed = Set<FactId>.unmodifiable(removed);

  /// Wo der Weg beginnt und endet.
  final TourStart start;

  /// Die gewünschte Zeit.
  final int minutes;

  /// Die gewünschten Themen, leer heißt alle.
  final Set<FactTopic> topics;

  /// Die Stopps in Gehreihenfolge. Jeder hat einen Ort.
  final List<Fact> stops;

  /// Was jemand aus dieser Route entfernt hat.
  final Set<FactId> removed;

  /// Alle Teilstücke in Metern Luftlinie, auch hin und zurück.
  late final List<double> legsInMeters = _legs();

  /// Der Weg in Metern, mit Umwegfaktor.
  double get walkInMeters =>
      legsInMeters.fold(0.0, (double sum, double leg) => sum + leg) *
      tourDetourFactor;

  /// Gehen und Verweilen zusammen, ohne Runden.
  double get totalMinutes =>
      walkInMeters / tourWalkMetersPerMinute +
      stops.length * tourMinutesPerStop;

  /// Ob die Route deutlich kürzer ist als gewünscht. Genau 85 Prozent zählen
  /// noch als erfüllt.
  bool get fallsShort => totalMinutes < minutes * tourShortfallShare;

  /// Wie viele Stopps zu einem Thema passen, `null` ohne Themenwahl.
  int? get matchingStops => topics.isEmpty
      ? null
      : stops.where((Fact stop) => tourTopicsMatch(stop, topics)).length;

  List<double> _legs() {
    if (stops.isEmpty) {
      return const <double>[];
    }
    final List<MapPosition> ring = <MapPosition>[
      start.position,
      for (final Fact stop in stops) tourStopPosition(stop),
      start.position,
    ];
    return <double>[
      for (int i = 1; i < ring.length; i++)
        ring[i - 1].distanceInMetersTo(ring[i]),
    ];
  }
}
