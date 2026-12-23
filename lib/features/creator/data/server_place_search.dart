/// Die Ortssuche über die Edge Function `place-search` (P109), dahinter
/// openrouteservice von HeiGIT. Der Schlüssel liegt nur auf dem Server, und der
/// Dienst erfährt die IP-Adresse des Geräts nicht.
library;

import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/services/supabase/edge_function_call.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// So lange darf eine Suche dauern. Die Function gibt ihrem Dienst fünf
/// Sekunden.
const Duration serverPlaceSearchTimeout = Duration(seconds: 6);

/// Erfüllt [PlaceSearch] über den eigenen Server.
class ServerPlaceSearch implements PlaceSearch {
  /// Sucht über [_client].
  const ServerPlaceSearch(this._client);

  final FunctionsClient _client;

  @override
  PlaceSearchCall find(PlaceQuery query) {
    final ({double latitude, double longitude})? near = query.near;
    return _ServerCall(
      EdgeFunctionCall(
        _client,
        'place-search',
        question: <String, Object?>{
          'text': query.text,
          'lang': query.languageCode,
          if (near != null)
            'near': <String, double>{
              'lat': near.latitude,
              'lng': near.longitude,
            },
        },
        timeout: serverPlaceSearchTimeout,
      ),
    );
  }
}

class _ServerCall implements PlaceSearchCall {
  _ServerCall(this._call) {
    places.ignore();
  }

  final EdgeFunctionCall _call;

  @override
  late final Future<List<FoundPlace>> places = _read();

  @override
  void cancel() => _call.cancel();

  Future<List<FoundPlace>> _read() async {
    try {
      return _placesOf(await _call.answer);
    } on EdgeFunctionFailure catch (failure) {
      throw PlaceSearchFailure(switch (failure.trouble) {
        EdgeFunctionTrouble.offline => PlaceSearchFailureKind.offline,
        EdgeFunctionTrouble.cancelled => PlaceSearchFailureKind.cancelled,
        EdgeFunctionTrouble.unanswered ||
        EdgeFunctionTrouble.refused => PlaceSearchFailureKind.unavailable,
      });
    }
  }

  static List<FoundPlace> _placesOf(Object? answer) {
    final Object? places = answer is Map ? answer['places'] : null;
    if (places is! List) {
      throw const PlaceSearchFailure(PlaceSearchFailureKind.unavailable);
    }
    return <FoundPlace>[
      for (final Object? place in places)
        // Eine unlesbare Zeile fehlt, die übrigen helfen trotzdem.
        if (place case {
          'name': final String name,
          'detail': final String detail,
          'kind': final String kind,
          'lat': final num latitude,
          'lng': final num longitude,
        } when latitude.abs() <= 90 && longitude.abs() <= 180)
          FoundPlace(
            name: name,
            detail: detail,
            kind:
                FoundPlaceKind.values.asNameMap()[kind] ?? FoundPlaceKind.spot,
            latitude: latitude.toDouble(),
            longitude: longitude.toDouble(),
          ),
    ];
  }
}
