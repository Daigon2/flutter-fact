/// Fußwege über die Edge Function `walking-route` (P41). Der Schlüssel des
/// Routendienstes liegt nur dort.
library;

import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/services/supabase/edge_function_call.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// So lange wartet die App. Die Function gibt ihrem Dienst acht Sekunden.
const Duration walkingRouteTimeout = Duration(seconds: 10);

/// So lange fragt die App nicht mehr, wenn das Kontingent erschöpft ist.
const Duration walkingRoutePause = Duration(minutes: 10);

/// Erfüllt [WalkingRoutes] über den eigenen Server.
///
/// Kennt der Server die Function oder den Schlüssel noch nicht, fragt die App
/// bis zum Neustart nicht mehr: eine Antwort käme nicht, der Standort ginge
/// aber jedes Mal hinaus.
class ServerWalkingRoutes implements WalkingRoutes {
  /// Fragt über [_client]; die Uhr stellt der Test.
  ServerWalkingRoutes(this._client, {this._now = DateTime.now});

  final SupabaseClient _client;
  final DateTime Function() _now;

  bool _hasStopped = false;
  DateTime? _pausedUntil;

  @override
  WalkingRouteCall find(WalkingQuestion question) {
    final DateTime? pausedUntil = _pausedUntil;
    if (_hasStopped || (pausedUntil != null && _now().isBefore(pausedUntil))) {
      return const _UnaskedCall();
    }
    return _ServerCall(this, question);
  }

  void _note(EdgeFunctionFailure failure) {
    if (failure.trouble != EdgeFunctionTrouble.refused) {
      return;
    }
    switch (failure.code) {
      case 'limit_reached':
        _pausedUntil = _now().add(walkingRoutePause);
      case 'no_route' || 'too_far' || 'upstream_down':
        break;
      default:
        _hasStopped = true;
    }
  }
}

class _UnaskedCall implements WalkingRouteCall {
  const _UnaskedCall();

  @override
  Future<List<WalkingPoint>> get path =>
      Future<List<WalkingPoint>>.error(const NoWalkingRoute());

  @override
  void cancel() {}
}

class _ServerCall implements WalkingRouteCall {
  _ServerCall(this._routes, WalkingQuestion question)
    : _call = EdgeFunctionCall(
        _routes._client,
        'walking-route',
        question: <String, Object?>{
          'from': _json(question.from),
          'to': _json(question.to),
        },
        timeout: walkingRouteTimeout,
      ) {
    path.ignore();
  }

  final ServerWalkingRoutes _routes;
  final EdgeFunctionCall _call;

  @override
  late final Future<List<WalkingPoint>> path = _read();

  @override
  void cancel() => _call.cancel();

  Future<List<WalkingPoint>> _read() async {
    try {
      return _pathOf(await _call.answer);
    } on EdgeFunctionFailure catch (failure) {
      _routes._note(failure);
      throw const NoWalkingRoute();
    }
  }

  static Map<String, double> _json(WalkingPoint point) => <String, double>{
    'lat': point.latitude,
    'lng': point.longitude,
  };

  static List<WalkingPoint> _pathOf(Object? answer) {
    final Object? path = answer is Map ? answer['path'] : null;
    if (path is! List || path.length < 2) {
      throw const NoWalkingRoute();
    }
    return <WalkingPoint>[
      for (final Object? point in path)
        if (point case [
          final num latitude,
          final num longitude,
        ] when latitude.abs() <= 90 && longitude.abs() <= 180)
          (latitude: latitude.toDouble(), longitude: longitude.toDouble())
        else
          throw const NoWalkingRoute(),
    ];
  }
}
