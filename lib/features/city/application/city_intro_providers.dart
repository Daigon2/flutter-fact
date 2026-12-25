/// Das Stadt-Intro (P43): Inhalt, „schon gesehen“ und das Ziel am Schluss.
///
/// Spezifikation: `docs/rebuild/p42-p43-staedte.md`.
library;

import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/city_intro_rule.dart';
import 'package:fact_app/features/city/domain/city_intro_seen_store.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_catalog_stats.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Intro zur Stadt [slug], oder `null`.
///
/// Heute aus dem Bundle. Trägt die Datenbank die Karten einmal selbst, ändert
/// sich nur diese Funktion.
CityIntro? cityIntroOf(String slug) => cityIntrosBySlug[slug];

/// Speicher der schon gezeigten Städte. `bootstrap()` setzt den dauerhaften.
final Provider<CityIntroSeenStore> cityIntroSeenStoreProvider =
    Provider<CityIntroSeenStore>((ref) => InMemoryCityIntroSeenStore());

/// Die Slugs der Städte, deren Einladung hier schon erschien.
final NotifierProvider<CityIntroSeenNotifier, Set<String>>
cityIntroSeenProvider = NotifierProvider<CityIntroSeenNotifier, Set<String>>(
  CityIntroSeenNotifier.new,
);

/// Besitzer von [cityIntroSeenProvider].
class CityIntroSeenNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(cityIntroSeenStoreProvider).readSeen();

  /// Merkt [slug]. Die Oberfläche folgt sofort, das Schreiben danach.
  Future<void> markSeen(String slug) async {
    if (state.contains(slug)) {
      return;
    }
    state = <String>{...state, slug};
    await ref.read(cityIntroSeenStoreProvider).writeSeen(state);
  }
}

/// Der Fakt, zu dem die letzte Karte führt.
typedef CityIntroTarget = ({
  FactId factId,
  double latitude,
  double longitude,
  double distanceInMeters,
});

/// Der nächste noch offene Fakt der Stadt unter [cityIntroNearestLimitMeters],
/// `cityIntroNearestFact` (`screen-city-intro.jsx:152-166`), oder `null`.
///
/// Die Quelle sucht den nächsten Fakt überhaupt und prüft danach die Stadt.
/// Hier zählt nur die Stadt von Anfang an; nahe einer Stadtgrenze fände die
/// Quelle sonst nichts, obwohl es einen gibt.
// Der Typ einer Familie ist in Riverpod nicht öffentlich benennbar.
// ignore: specify_nonobvious_property_types
final cityIntroTargetProvider = Provider.autoDispose
    .family<CityIntroTarget?, City>((ref, City city) {
      final CityPoint? here = ref.watch(cityPositionProvider);
      if (here == null) {
        return null;
      }
      final Set<FactId> collected = ref.watch(collectedFactsProvider).toSet();
      CityIntroTarget? nearest;
      for (final Fact fact
          in ref.watch(allFactsProvider).value ?? const <Fact>[]) {
        final FactCoordinates? at = fact.coordinates;
        if (at == null ||
            !FactCatalogStats.counts(fact) ||
            fact.isUserCreated ||
            collected.contains(fact.id) ||
            !(fact.city?.isIn(city.id, slug: city.slug) ?? false)) {
          continue;
        }
        final double distance = here.distanceInMetersTo(
          CityPoint(latitude: at.latitude, longitude: at.longitude),
        );
        if (distance < cityIntroNearestLimitMeters &&
            distance < (nearest?.distanceInMeters ?? double.infinity)) {
          nearest = (
            factId: fact.id,
            latitude: at.latitude,
            longitude: at.longitude,
            distanceInMeters: distance,
          );
        }
      }
      return nearest;
    });
