/// Was die Karte des Rundgangs von der übrigen Karte will (RG8).
///
/// Weg, Übersicht und Sammeln gehören `FactCollectOverlay`. Der Rundgang
/// bittet nur darum, sonst gäbe es für beides zwei Regeln. Muster ist
/// `map_flight_requests.dart`.
library;

import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Unter dieser Kennung läuft der Weg zurück zum Start. Er führt zu keinem
/// Fakt.
const String tourHomeWayId = 'tour-start';

/// Eine Bitte des Rundgangs. Zweimal dieselbe ist zweimal gewünscht, darum
/// ohne `==`.
sealed class TourStopRequest {}

/// Den Weg zeigen, oder ausblenden, wenn er schon da ist.
final class TourStopWay extends TourStopRequest {
  /// Erzeugt die Bitte.
  TourStopWay(this.factId);

  /// Welcher Fakt.
  final int factId;
}

/// Einsammeln, als hätte jemand den Ballon angetippt.
final class TourStopCollect extends TourStopRequest {
  /// Erzeugt die Bitte.
  TourStopCollect(this.factId);

  /// Welcher Fakt.
  final int factId;
}

/// Die Geschichte öffnen, ohne zu sammeln („Trotzdem lesen“, P170).
final class TourStopRead extends TourStopRequest {
  /// Erzeugt die Bitte.
  TourStopRead(this.factId);

  /// Welcher Fakt.
  final int factId;
}

/// Den Weg zurück zum Start zeigen oder ausblenden (P142).
final class TourHomeWay extends TourStopRequest {
  /// Erzeugt die Bitte.
  TourHomeWay(this.start);

  /// Wohin. Der Ort geht an den Server, der Aufrufer hat ihn schon gerundet.
  final MapPosition start;
}

/// Die letzte Bitte.
final NotifierProvider<TourStopRequestNotifier, TourStopRequest?>
tourStopRequestProvider =
    NotifierProvider<TourStopRequestNotifier, TourStopRequest?>(
      TourStopRequestNotifier.new,
    );

/// Siehe [tourStopRequestProvider].
class TourStopRequestNotifier extends Notifier<TourStopRequest?> {
  @override
  TourStopRequest? build() => null;

  /// Bittet um den Weg.
  void toggleWay(int factId) => state = TourStopWay(factId);

  /// Bittet um den Weg zurück nach [start].
  void toggleHomeWay(MapPosition start) => state = TourHomeWay(start);

  /// Bittet, die Geschichte zu öffnen.
  void read(int factId) => state = TourStopRead(factId);

  /// Bittet ums Einsammeln.
  void collect(int factId) => state = TourStopCollect(factId);
}
