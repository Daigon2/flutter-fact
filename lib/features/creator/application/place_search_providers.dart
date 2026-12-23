/// Suchen, während jemand tippt (P107).
///
/// Hier stehen Warten, Abbrechen und die Reihenfolge der Antworten. Was gesucht
/// wird, steht in [PlaceQuery], wer antwortet, hinter [placeSearchProvider].
library;

import 'dart:async';

import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wer Orte sucht. `null` heißt: diese Fassung der App hat keinen Anbieter,
/// das Suchfeld erscheint nicht, und es geht keine Anfrage hinaus. Eingesetzt
/// wird er in `bootstrap.dart`.
final placeSearchProvider = Provider<PlaceSearch?>((ref) => null);

/// Der Satz unter dem Suchfeld, solange Photon sucht.
const String photonCreditKey = 'creator.where.credit';

/// Der Textschlüssel des Satzes, der sagt, an wen der getippte Text geht. Er
/// gehört zum Anbieter und wechselt mit ihm.
final placeSearchCreditProvider = Provider<String>((ref) => photonCreditKey);

/// So viele Antworten merkt sich die App, bis sie endet.
const int placeSearchMemory = 40;

/// Antworten dieser Sitzung. Wer ein Zeichen löscht und wieder tippt oder die
/// Seite noch einmal öffnet, fragt den Dienst nicht erneut. Nur im Speicher,
/// nie am Gerät.
final placeSearchMemoryProvider = Provider<Map<PlaceQuery, List<FoundPlace>>>(
  (ref) => <PlaceQuery, List<FoundPlace>>{},
);

/// So lange nach dem letzten Zeichen beginnt die Suche. Kurz genug, dass es
/// sofort wirkt, lang genug, dass ein Wort eine Anfrage ist und nicht sieben.
const Duration placeSearchDebounce = Duration(milliseconds: 400);

/// Wo die Suche steht.
enum PlaceSearchStatus {
  /// Nichts oder zu wenig getippt.
  idle,

  /// Gleich oder gerade unterwegs. [PlaceSearchState.places] zeigt solange die
  /// letzten Treffer, damit die Liste beim Tippen nicht flackert.
  searching,

  /// Treffer da.
  found,

  /// Der Dienst hat geantwortet und kennt nichts.
  nothing,

  /// Kein Netz.
  offline,

  /// Der Dienst antwortet nicht.
  unavailable,
}

/// Was die Vorschlagsliste zeigt.
final class PlaceSearchState {
  /// Erzeugt den Zustand.
  const PlaceSearchState(this.status, [this.places = const <FoundPlace>[]]);

  /// Wo die Suche steht.
  final PlaceSearchStatus status;

  /// Die Vorschläge.
  final List<FoundPlace> places;
}

/// Die Suche der Kartenseite. Sie endet mit der Seite.
final placeSuggestionsProvider =
    NotifierProvider.autoDispose<PlaceSuggestions, PlaceSearchState>(
      PlaceSuggestions.new,
    );

/// Besitzer von [placeSuggestionsProvider].
class PlaceSuggestions extends Notifier<PlaceSearchState> {
  Timer? _wait;
  PlaceSearchCall? _call;
  PlaceQuery? _query;

  @override
  PlaceSearchState build() {
    ref.onDispose(_stop);
    return const PlaceSearchState(PlaceSearchStatus.idle);
  }

  /// Nach jedem Zeichen. [mapCenter] ist die Mitte der sichtbaren Karte, nie
  /// der eigene Standort.
  void type(
    String text, {
    required String languageCode,
    ({double latitude, double longitude})? mapCenter,
  }) {
    final PlaceQuery? query = PlaceQuery.of(
      text,
      languageCode: languageCode,
      mapCenter: mapCenter,
    );
    if (query == null || ref.read(placeSearchProvider) == null) {
      clear();
      return;
    }
    if (query == _query && state.status != PlaceSearchStatus.idle) {
      // Nur ein Leerzeichen mehr, oder die Tastatur meldet denselben Text.
      return;
    }
    _stop();
    _query = query;
    final List<FoundPlace>? known = ref.read(placeSearchMemoryProvider)[query];
    if (known != null) {
      _show(known);
      return;
    }
    state = PlaceSearchState(PlaceSearchStatus.searching, state.places);
    _wait = Timer(placeSearchDebounce, () => unawaited(_find(query)));
  }

  /// „Erneut versuchen“, ohne zu warten.
  void retry() {
    final PlaceQuery? query = _query;
    if (query == null) {
      return;
    }
    _stop();
    state = PlaceSearchState(PlaceSearchStatus.searching, state.places);
    unawaited(_find(query));
  }

  /// Feld leer, Treffer gewählt oder Seite verlassen.
  void clear() {
    _stop();
    _query = null;
    state = const PlaceSearchState(PlaceSearchStatus.idle);
  }

  Future<void> _find(PlaceQuery query) async {
    final PlaceSearchCall? call = ref.read(placeSearchProvider)?.find(query);
    if (call == null) {
      return;
    }
    _call = call;
    // Eine Antwort zählt nur, solange ihre Anfrage die letzte ist. Der Abbruch
    // allein reicht nicht: er kann zu spät kommen.
    bool outdated() => !ref.mounted || !identical(_call, call);
    try {
      final List<FoundPlace> places = await call.places;
      if (outdated()) {
        return;
      }
      final Map<PlaceQuery, List<FoundPlace>> known = ref.read(
        placeSearchMemoryProvider,
      );
      known[query] = places;
      if (known.length > placeSearchMemory) {
        known.remove(known.keys.first);
      }
      _show(places);
    } on PlaceSearchFailure catch (failure) {
      if (outdated() || failure.kind == PlaceSearchFailureKind.cancelled) {
        return;
      }
      state = PlaceSearchState(
        failure.kind == PlaceSearchFailureKind.offline
            ? PlaceSearchStatus.offline
            : PlaceSearchStatus.unavailable,
      );
    }
  }

  void _show(List<FoundPlace> places) => state = PlaceSearchState(
    places.isEmpty ? PlaceSearchStatus.nothing : PlaceSearchStatus.found,
    places,
  );

  void _stop() {
    _wait?.cancel();
    _wait = null;
    _call?.cancel();
    _call = null;
  }
}
