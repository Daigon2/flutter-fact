/// Die Städteliste für alle Features.
///
/// In `application/` und nicht in `presentation/`, weil mehrere Features sie
/// lesen (Regel 8 und 10 der `dependency-rules.md`), derselbe Fall wie
/// `fact_providers.dart`.
library;

import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Woher die Städte kommen. Den echten Adapter setzt `lib/app/bootstrap.dart`
/// ein.
final Provider<CityRepository> cityRepositoryProvider =
    Provider<CityRepository>((ref) => noCityRepository);

/// Alle freigeschalteten Städte, einmal geladen und geteilt.
///
/// Riverpod wiederholt einen Fehlschlag von selbst, wie bei den Fakten.
final FutureProvider<List<City>> citiesProvider = FutureProvider<List<City>>(
  (ref) => ref.watch(cityRepositoryProvider).fetchCities(),
);
