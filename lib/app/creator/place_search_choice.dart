/// Welcher Dienst Adressen sucht (P107, P109).
library;

import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/data/photon_place_search.dart';
import 'package:fact_app/features/creator/data/server_place_search.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Wahl beim Bauen, `--dart-define=PLACE_SEARCH=…`:
///
/// * ohne Angabe oder `photon`: der freie Server von komoot, für Entwicklung
///   und Testgruppe;
/// * `ors`: die eigene Edge Function mit openrouteservice dahinter, für den
///   öffentlichen Start. Erst sinnvoll, wenn der Schlüssel auf dem Server liegt;
/// * alles andere, etwa `off`: ohne Suche, dann fehlt auch das Suchfeld.
///
/// **Beim Bauen und nicht nach Erreichbarkeit.** Unter dem Suchfeld steht, wohin
/// der Text geht, bevor jemand tippt. Wiche die App unterwegs auf den anderen
/// Dienst aus, stimmte der Satz nicht.
const String placeSearchChoice = String.fromEnvironment(
  'PLACE_SEARCH',
  defaultValue: 'photon',
);

/// Für `placeSearchProvider`; `null` heißt ohne Suche.
PlaceSearch? placeSearchOf(Ref ref, {String choice = placeSearchChoice}) {
  switch (choice) {
    case 'photon':
      final PhotonPlaceSearch search = PhotonPlaceSearch();
      ref.onDispose(search.close);
      return search;
    case 'ors':
      return ServerPlaceSearch(ref.watch(supabaseClientProvider));
    default:
      return null;
  }
}

/// Für `placeSearchCreditProvider`: der Satz zu dem Dienst aus [placeSearchOf].
String placeSearchCreditOf(Ref ref, {String choice = placeSearchChoice}) =>
    choice == 'ors' ? 'creator.where.creditOrs' : photonCreditKey;
