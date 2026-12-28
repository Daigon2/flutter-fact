import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/localization/apostrophe.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Liest `public.tour_starts` und `public.tour_routes`
/// (`20261223170000_tour_content.sql`, Vorschlag D40).
///
/// Keine Seitenbildung: je Stadt sind es höchstens ein paar Dutzend Zeilen.
class SupabaseTourContentRepository implements TourContentRepository {
  /// Liest über den Client, meldet an die Diagnosesenke.
  SupabaseTourContentRepository(
    this._client, {
    this._diagnostics = const SilentDiagnosticSink(),
  });

  /// Gemeldet, wenn eine der beiden Listen nicht zu bekommen war.
  static const String failedEvent = 'tours.content_unavailable';

  /// Gemeldet, wenn Zeilen unbrauchbar waren.
  static const String defectEvent = 'tours.content_defects';

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;

  @override
  Future<List<TourStartSpot>> startSpots(String citySlug) =>
      _read('tour_starts', 'slug,lat,lng,_i18n', citySlug, _spot);

  @override
  Future<List<ThemedTourRoute>> themedRoutes(String citySlug) =>
      _read('tour_routes', 'slug,start_slug,fact_ids,_i18n', citySlug, _route);

  Future<List<T>> _read<T extends Object>(
    String view,
    String columns,
    String citySlug,
    T? Function(Map<String, Object?> row) convert,
  ) async {
    final List<Map<String, Object?>> rows;
    try {
      rows = await _client
          .from(view)
          .select(columns)
          .eq('city_slug', citySlug)
          .order('sort_order', ascending: true)
          .order('slug', ascending: true);
    } catch (error, stackTrace) {
      final String code = error is PostgrestException
          ? error.code ?? 'unknown'
          : error.runtimeType.toString();
      _diagnostics.report(
        DiagnosticEvent(failedEvent, <String, String>{
          'view': view,
          'code': code,
        }, stackTrace),
      );
      throw TourContentUnavailable(code);
    }
    final List<T> found = rows.map(convert).nonNulls.toList();
    if (found.length < rows.length) {
      _diagnostics.report(
        DiagnosticEvent(defectEvent, <String, String>{
          'view': view,
          'discarded': '${rows.length - found.length}',
        }),
      );
    }
    return List<T>.unmodifiable(found);
  }

  static TourStartSpot? _spot(Map<String, Object?> row) {
    final String? id = _text(row['slug']);
    final Object? latitude = row['lat'];
    final Object? longitude = row['lng'];
    final Map<String, String> names = _texts(row['_i18n'], 'name');
    if (id == null ||
        latitude is! num ||
        longitude is! num ||
        latitude.abs() > 90 ||
        longitude.abs() > 180 ||
        !_isReadable(names)) {
      return null;
    }
    return TourStartSpot(
      id: id,
      names: names,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
    );
  }

  static ThemedTourRoute? _route(Map<String, Object?> row) {
    final String? id = _text(row['slug']);
    final String? startId = _text(row['start_slug']);
    final Object? facts = row['fact_ids'];
    final Map<String, String> names = _texts(row['_i18n'], 'name');
    final Map<String, String> descriptions = _texts(
      row['_i18n'],
      'description',
    );
    if (id == null ||
        startId == null ||
        facts is! List<Object?> ||
        facts.length < 3 ||
        facts.length > tourMaxStops ||
        facts.any((Object? fact) => fact is! int) ||
        facts.toSet().length != facts.length ||
        !_isReadable(names) ||
        !_isReadable(descriptions)) {
      return null;
    }
    return ThemedTourRoute(
      id: id,
      startId: startId,
      factIds: List<int>.unmodifiable(facts.cast<int>()),
      names: names,
      descriptions: descriptions,
    );
  }

  /// Ob sich in jeder Sprache etwas zeigen lässt.
  static bool _isReadable(Map<String, String> texts) =>
      texts.containsKey('de') || texts.containsKey('en');

  /// `{"de": {"name": "Marienplatz"}}` wird zu `{"de": "Marienplatz"}`, ein
  /// gerader Apostroph dabei zu ’ (E-738).
  static Map<String, String> _texts(Object? raw, String field) =>
      <String, String>{
        if (raw is Map<String, Object?>)
          for (final MapEntry<String, Object?> entry in raw.entries)
            if (entry.value case final Map<String, Object?> texts)
              if (_text(texts[field]) case final String text)
                entry.key: withCurlyApostrophes(text),
      };

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
}
