import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Liest `public.cities` (`20261216100000_public_cities.sql`).
///
/// Keine Seitenbildung wie bei den Fakten: PostgREST liefert bis zu 1000
/// Zeilen, und das Ziel sind einige Dutzend Städte.
class SupabaseCityRepository implements CityRepository {
  /// Liest über den Client, meldet an die Diagnosesenke.
  SupabaseCityRepository(
    this._client, {
    this._diagnostics = const SilentDiagnosticSink(),
  });

  /// Name der View.
  static const String view = 'cities';

  /// Die gelesenen Spalten. Ein Test vergleicht sie mit der Migration.
  static const String columns = 'id,slug,name,country_code,lat,lng,_i18n';

  /// Gemeldet, wenn die Liste nicht zu bekommen war. Die Oberfläche zeigt dann
  /// nur „Unterwegs“, der Grund steht allein hier.
  static const String unavailableEvent = 'city.list_unavailable';

  /// Gemeldet, wenn Zeilen unbrauchbar waren.
  static const String defectEvent = 'city.mapping_defects';

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;

  @override
  Future<List<City>> fetchCities() async {
    final List<Map<String, Object?>> rows;
    try {
      // Sortiert, damit bei gleichem Abstand immer dieselbe Stadt gewinnt.
      rows = await _client
          .from(view)
          .select(columns)
          .order('slug', ascending: true);
    } on PostgrestException catch (error, stackTrace) {
      throw _unavailable(error.code ?? 'unknown', stackTrace);
    } catch (error, stackTrace) {
      throw _unavailable(error.runtimeType.toString(), stackTrace);
    }

    final List<City> cities = rows.map(_city).nonNulls.toList();
    final int discarded = rows.length - cities.length;
    if (discarded > 0) {
      _diagnostics.report(
        DiagnosticEvent(defectEvent, <String, String>{
          'discarded': '$discarded',
        }),
      );
    }
    return List<City>.unmodifiable(cities);
  }

  CityListUnavailable _unavailable(String code, StackTrace stackTrace) {
    _diagnostics.report(
      DiagnosticEvent(unavailableEvent, <String, String>{
        'code': code,
      }, stackTrace),
    );
    return CityListUnavailable(code);
  }

  /// Eine Zeile, oder `null`, wenn Kennung, Slug oder Name fehlen. Ein
  /// kaputter Wert kostet höchstens seine Zeile, nie die Liste.
  static City? _city(Map<String, Object?> row) {
    final String? id = _text(row['id']);
    final String? slug = _text(row['slug']);
    final String? name = _text(row['name']);
    if (id == null || slug == null || name == null) {
      return null;
    }
    return City(
      id: CityId(id),
      slug: slug,
      name: name,
      names: _names(row['_i18n']),
      countryCode: _text(row['country_code']),
      center: CityPoint.tryFrom(
        latitude: _number(row['lat']),
        longitude: _number(row['lng']),
      ),
    );
  }

  /// `{"en": {"name": "Munich"}}`, dieselbe Form wie `public.facts._i18n`.
  static Map<String, String> _names(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return const <String, String>{};
    }
    final Map<String, String> names = <String, String>{};
    for (final MapEntry<String, Object?> entry in raw.entries) {
      final Object? texts = entry.value;
      final String? name = texts is Map<String, Object?>
          ? _text(texts['name'])
          : null;
      if (name != null) {
        names[entry.key] = name;
      }
    }
    return Map<String, String>.unmodifiable(names);
  }

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static double? _number(Object? value) =>
      value is num ? value.toDouble() : null;
}
