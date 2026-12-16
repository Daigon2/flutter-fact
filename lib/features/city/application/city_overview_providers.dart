/// Die Liste des Städte-Blatts (P42).
///
/// Verbindet die Städte aus `public.cities` mit den geladenen Fakten. Die
/// Regel selbst steht in `city/domain/city_overview.dart`.
library;

import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/fact_catalog_stats.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Geschichten je Stadt, Schlüssel ist der Slug. Städte ohne Geschichte
/// fehlen.
///
/// Dieselbe Auswahl wie beim Startbildschirm ([FactCatalogStats.counts]).
/// Fehler heißt: weder Städte noch Fakten lassen sich gerade zählen.
final Provider<AsyncValue<Map<String, int>>> cityStoryCountsProvider =
    Provider<AsyncValue<Map<String, int>>>((ref) {
      final AsyncValue<List<City>> cities = ref.watch(citiesProvider);
      final AsyncValue<List<Fact>> facts = ref.watch(allFactsProvider);
      final List<City>? knownCities = cities.value;
      final List<Fact>? knownFacts = facts.value;
      if (knownCities == null || knownFacts == null) {
        return _missing(knownCities == null ? cities : facts);
      }
      final Map<String, int> counts = <String, int>{};
      for (final Fact fact in knownFacts) {
        if (!FactCatalogStats.counts(fact)) {
          continue;
        }
        for (final City city in knownCities) {
          if (fact.city?.isIn(city.id, slug: city.slug) ?? false) {
            counts[city.slug] = (counts[city.slug] ?? 0) + 1;
            break;
          }
        }
      }
      return AsyncValue<Map<String, int>>.data(counts);
    });

/// Die Zeilen des Blatts.
///
/// Fehler nur, wenn die Städte selbst fehlen. Scheitern bloß die Fakten,
/// stehen die Städte ohne Anzahl da.
final Provider<AsyncValue<List<CityOverviewEntry>>> cityOverviewProvider =
    Provider<AsyncValue<List<CityOverviewEntry>>>((ref) {
      final AsyncValue<List<City>> cities = ref.watch(citiesProvider);
      final List<City>? known = cities.value;
      if (known == null) {
        return _missing(cities);
      }
      final AsyncValue<Map<String, int>> counts = ref.watch(
        cityStoryCountsProvider,
      );
      if (!counts.hasValue && !counts.hasError) {
        return const AsyncValue<List<CityOverviewEntry>>.loading();
      }
      return AsyncValue<List<CityOverviewEntry>>.data(
        cityOverviewOf(known, storyCounts: counts.value),
      );
    });

/// Ein Wert, der fehlt: Fehler, sobald einer da ist, sonst Laden.
///
/// `hasError` und nicht der Typ: während Riverpod von selbst wiederholt,
/// trägt auch `AsyncLoading` den letzten Fehler, und ein Nutzer ohne Netz
/// sähe sonst eine Minute lang nur den Ladekreis.
AsyncValue<T> _missing<T>(AsyncValue<Object?> source) => source.hasError
    ? AsyncValue<T>.error(source.error!, source.stackTrace ?? StackTrace.empty)
    : AsyncValue<T>.loading();
