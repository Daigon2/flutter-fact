import 'package:fact_app/features/city/domain/entities/city.dart';

/// Die öffentliche Städteliste.
abstract interface class CityRepository {
  /// Alle freigeschalteten Städte. Leer heißt: es gibt noch keine.
  ///
  /// Wirft [CityListUnavailable], wenn der Server nicht brauchbar antwortet.
  Future<List<City>> fetchCities();
}

/// Die Städteliste war nicht zu bekommen.
final class CityListUnavailable implements Exception {
  /// Erzeugt den Fehler mit einem kurzen Code für die Diagnose.
  const CityListUnavailable(this.code);

  /// Was schiefging: ein PostgREST-Code oder die Art der Ausnahme.
  final String code;

  @override
  String toString() => 'CityListUnavailable($code)';
}

/// Der Standard ohne App-Komposition: keine Städte, kein Fehler.
///
/// **Anders als `unavailableFactRepository` wirft er nicht.** Ohne Stadt hat
/// jede Anzeige ihren eigenen Text, und das ist in jedem Widget-Test der
/// richtige Anfangszustand. Dass der echte Adapter eingesetzt ist, prüft
/// `test/app/bootstrap_test.dart`.
const CityRepository noCityRepository = _NoCityRepository();

final class _NoCityRepository implements CityRepository {
  const _NoCityRepository();

  @override
  Future<List<City>> fetchCities() async => const <City>[];
}
