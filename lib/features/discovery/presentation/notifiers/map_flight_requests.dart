/// Flugwünsche an die Karte (P42, P43, J40).
///
/// Das Städte-Blatt und das Stadt-Intro gehören `city` und kennen die Kamera
/// nicht. Was jemand dort gewählt hat, landet über `app_routes.dart` hier, und
/// `FactCollectOverlay` führt es aus: nur dort liegt der Weg zum Fakt, und
/// jeder dieser Flüge löscht ihn (`mapClearOverview`).
library;

import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein Flugwunsch.
///
/// Ohne Wertgleichheit, mit Absicht: wer dieselbe Stadt zweimal antippt, will
/// zweimal hin, und ein gleicher Wert löste keinen zweiten Aufruf aus.
sealed class MapFlightRequest {
  MapFlightRequest(this.position);

  /// Das Ziel.
  final MapPosition position;
}

/// In eine Stadt, `mapFlyToCity` (`screen-map.jsx:4706-4714`).
final class MapFlightToPlace extends MapFlightRequest {
  /// Zum Punkt [position].
  MapFlightToPlace(super.position);
}

/// Zu einem Fakt, `fact-focus` (`screen-map.jsx:4193-4211`). Unten erscheint
/// danach dessen Karte.
final class MapFlightToFact extends MapFlightRequest {
  /// Zum Fakt [factId] bei [position].
  MapFlightToFact(super.position, {required this.factId});

  /// Kennung des Fakts, wie in der Überlagerung der Karte.
  final String factId;
}

/// Der letzte Flugwunsch, oder `null`.
final NotifierProvider<MapFlightRequestNotifier, MapFlightRequest?>
mapFlightRequestProvider =
    NotifierProvider<MapFlightRequestNotifier, MapFlightRequest?>(
      MapFlightRequestNotifier.new,
    );

/// Besitzer von [mapFlightRequestProvider].
class MapFlightRequestNotifier extends Notifier<MapFlightRequest?> {
  MapFlightRequest? _flown;

  @override
  MapFlightRequest? build() => null;

  /// Ob [request] noch nicht geflogen ist.
  bool isOpen(MapFlightRequest request) => !identical(request, _flown);

  /// [request] ist geflogen oder verfallen. Ohne Zustandswechsel, weil das
  /// auch während eines Aufbaus gerufen wird.
  void done(MapFlightRequest request) => _flown = request;

  /// Fliegt zu [position], etwa zum Mittelpunkt einer Stadt.
  void toPlace(MapPosition position) => state = MapFlightToPlace(position);

  /// Fliegt zum Fakt [factId] und öffnet seine Karte.
  void toFact({required String factId, required MapPosition position}) =>
      state = MapFlightToFact(position, factId: factId);
}
