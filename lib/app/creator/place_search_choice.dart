/// Welcher Dienst Adressen sucht (P107).
library;

import 'package:fact_app/features/creator/data/photon_place_search.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Wahl beim Bauen: `--dart-define=PLACE_SEARCH=off` baut ohne Suche, dann
/// fehlt auch das Suchfeld. Ohne Angabe sucht Photon.
///
/// **Vor dem öffentlichen Start wechselt der Anbieter.** Der freie Server von
/// komoot ist für gelegentliche Suchen da; für Entwicklung und Testgruppe reicht
/// das. Mit dem Wechsel ändern sich auch `creator.where.credit` und die
/// Datenschutztexte, die Liste steht in `docs/rebuild/p107-ort-suche.md`.
const String placeSearchChoice = String.fromEnvironment(
  'PLACE_SEARCH',
  defaultValue: 'photon',
);

/// Für `placeSearchProvider`; `null` heißt ohne Suche.
PlaceSearch? placeSearchOf(Ref ref) {
  if (placeSearchChoice != 'photon') {
    return null;
  }
  final PhotonPlaceSearch search = PhotonPlaceSearch();
  ref.onDispose(search.close);
  return search;
}
