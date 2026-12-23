import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/repositories/then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/services/supabase/stored_picture_address.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [ThenAndNowRepository] über `public.get_fact_media` (P128).
class SupabaseThenAndNowRepository implements ThenAndNowRepository {
  /// Erzeugt den Adapter.
  SupabaseThenAndNowRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Titelbild und Damals-Bild eines Fakts, mit den Texten aller Sprachen.
  static const String function = 'get_fact_media';

  final SupabaseClient _client;
  final Duration _timeout;

  @override
  Future<ThenAndNow?> of(FactId id) async {
    final List<Object?> pictures = await _client
        .rpc<List<Object?>>(
          function,
          params: <String, dynamic>{'p_fact_id': id.value},
        )
        .timeout(_timeout);
    for (final Object? row in pictures) {
      if (row case {'role': 'historical'}) {
        final PlacePicture? then = _picture(row);
        return then == null
            ? null
            : ThenAndNow(
                then: then,
                now: _picture(row['today']),
                standpoint: _standpoint(row),
              );
      }
    }
    return null;
  }

  /// `null` für ein Bild, das sich nicht zeigen lässt.
  PlacePicture? _picture(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final Uri? small = storedPictureAddress(_client, raw['small']);
    final Uri? large = storedPictureAddress(_client, raw['large']);
    if ((small, large, raw['width'], raw['height']) case (
      final Uri small,
      final Uri large,
      final int width,
      final int height,
    ) when width > 0 && height > 0) {
      return PlacePicture(
        small: small,
        large: large,
        width: width,
        height: height,
        texts: <String, PlacePictureText>{
          if (raw['texts'] case final Map<Object?, Object?> texts)
            for (final MapEntry<Object?, Object?>(:key, :value)
                in texts.entries)
              if ((key, value) case (
                final String language,
                final Map<Object?, Object?> text,
              ))
                language: PlacePictureText(
                  year: text['year_label'] as String?,
                  altText: text['alt_text'] as String?,
                  caption: text['caption'] as String?,
                  changes: text['changes_note'] as String?,
                ),
        },
        title: raw['title'] as String?,
        author: raw['author'] as String?,
        license: raw['license'] as String?,
        licenseUrl: _webAddress(raw['license_url']),
        sourceUrl: _webAddress(raw['source_url']),
      );
    }
    return null;
  }

  static Standpoint? _standpoint(Map<Object?, Object?> row) {
    final Object? bearing = row['view_bearing'];
    final FactCoordinates? at = FactCoordinates.tryFrom(
      latitude: (row['view_lat'] as num?)?.toDouble(),
      longitude: (row['view_lng'] as num?)?.toDouble(),
    );
    return at == null || bearing is! num
        ? null
        : Standpoint(at: at, bearing: bearing.toDouble());
  }

  static Uri? _webAddress(Object? value) {
    final Uri? address = value is String ? Uri.tryParse(value) : null;
    return address != null && address.isScheme('https') ? address : null;
  }
}
