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

/// Länger plant niemand, fünf Stunden füllt der Planer nicht mehr.
const int tourLongestMinutes = 240;

/// Zeiten gibt es in Zehnern.
const int tourMinutesStep = 10;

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

/// Ob [fact] zum Wunsch passt: Er ist ein gewünschtes Highlight oder gehört zu
/// einem der [topics]. Wer nichts wählt, dem passt alles.
bool tourWishMatches(
  Fact fact, {
  required Set<FactTopic> topics,
  required Set<FactId> highlights,
}) =>
    (topics.isEmpty && highlights.isEmpty) ||
    highlights.contains(fact.id) ||
    tourTopicsMatch(fact, topics);

/// Der Startpunkt als Punkt der Karte.
extension TourStartOnMap on TourStart {
  /// Derselbe Ort für Karte und Entfernungen.
  MapPosition get position =>
      MapPosition(latitude: latitude, longitude: longitude);
}

/// Ein Rundweg über [stops], vom Start und zurück.
///
/// Trägt den Wunsch, aus dem er entstand, und die entfernten Stopps.
final class TourPlan {
  /// Erzeugt einen Plan. Normalerweise baut ihn der Planer; der gespeicherte
  /// Vorschlag wird hiermit wiederhergestellt.
  TourPlan({
    required this.start,
    required this.minutes,
    required List<Fact> stops,
    Set<FactTopic> topics = const <FactTopic>{},
    Set<FactId> highlights = const <FactId>{},
    Set<FactId> removed = const <FactId>{},
    this.goal,
  }) : stops = List<Fact>.unmodifiable(stops),
       topics = Set<FactTopic>.unmodifiable(topics),
       highlights = Set<FactId>.unmodifiable(highlights),
       removed = Set<FactId>.unmodifiable(removed);

  /// Wo der Weg beginnt und, ohne [goal], endet.
  final TourStart start;

  /// Das Ziel einer fertigen Tour, `null` beim Rundweg. Vorschläge haben keines.
  final MapPosition? goal;

  /// Die gewünschte Zeit.
  final int minutes;

  /// Die gewünschten Themen, leer heißt alle.
  final Set<FactTopic> topics;

  /// Die Geschichten, die beim Planen als Highlight gewünscht waren, auch die
  /// außerhalb der Route. Leer heißt: Highlights waren nicht gewählt.
  final Set<FactId> highlights;

  /// Die Stopps in Gehreihenfolge. Jeder hat einen Ort.
  final List<Fact> stops;

  /// Was jemand aus dieser Route entfernt hat.
  final Set<FactId> removed;

  /// Der Weg als Folge gerader Stücke: Start, alle Stopps, Ziel oder Start.
  late final List<MapPosition> ring =
      List<MapPosition>.unmodifiable(<MapPosition>[
        start.position,
        for (final Fact stop in stops) tourStopPosition(stop),
        goal ?? start.position,
      ]);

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

  /// Wie viele Stopps zur Wahl passen, Highlights und Themen zusammen. `null`,
  /// wenn nichts gewählt war.
  int? get matchingStops => topics.isEmpty && highlights.isEmpty
      ? null
      : stops
            .where(
              (Fact stop) =>
                  tourWishMatches(stop, topics: topics, highlights: highlights),
            )
            .length;

  List<double> _legs() {
    if (stops.isEmpty) {
      return const <double>[];
    }
    return <double>[
      for (int i = 1; i < ring.length; i++)
        ring[i - 1].distanceInMetersTo(ring[i]),
    ];
  }
}
