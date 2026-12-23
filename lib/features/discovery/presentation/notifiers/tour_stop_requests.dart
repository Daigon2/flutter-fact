/// Was die Karte des Rundgangs von der übrigen Karte will (RG8).
///
/// Weg, Übersicht und Sammeln gehören `FactCollectOverlay`. Der Rundgang
/// bittet nur darum, sonst gäbe es für beides zwei Regeln. Muster ist
/// `map_flight_requests.dart`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Bitte zu einem Stopp. Zweimal dieselbe ist zweimal gewünscht, darum
/// ohne `==`.
sealed class TourStopRequest {
  TourStopRequest(this.factId);

  /// Welcher Fakt.
  final int factId;
}

/// Den Weg zeigen, oder ausblenden, wenn er schon da ist.
final class TourStopWay extends TourStopRequest {
  /// Erzeugt die Bitte.
  TourStopWay(super.factId);
}

/// Einsammeln, als hätte jemand den Ballon angetippt.
final class TourStopCollect extends TourStopRequest {
  /// Erzeugt die Bitte.
  TourStopCollect(super.factId);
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

  /// Bittet ums Einsammeln.
  void collect(int factId) => state = TourStopCollect(factId);
}
