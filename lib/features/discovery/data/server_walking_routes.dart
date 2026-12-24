/// Fußwege über die Edge Function `walking-route` (P41). Der Schlüssel des
/// Routendienstes liegt nur dort.
library;

import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/services/supabase/edge_function_call.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// So lange wartet die App. Die Function gibt ihrem Dienst acht Sekunden.
const Duration walkingRouteTimeout = Duration(seconds: 10);

/// Die Pause an einer Grenze, wenn der Server keine nennt. So lange zählt
/// seine Minutengrenze höchstens.
const Duration walkingRoutePause = Duration(minutes: 1);

/// Länger pausiert die App nie, egal was der Server sagt. So lange fragt er
/// selbst nicht nach, wenn das Tageskontingent leer ist.
const Duration walkingRouteLongestPause = Duration(minutes: 15);

/// Erfüllt [WalkingRoutes] über den eigenen Server.
///
/// Gibt es die Function nicht, hat sie keinen Schlüssel oder kennt sie den der
/// App nicht, fragt die App bis zum Neustart nicht mehr: eine Antwort käme
/// nicht, der Standort ginge aber jedes Mal hinaus. Alles andere geht vorbei.
class ServerWalkingRoutes implements WalkingRoutes {
  /// Fragt über [_client]; die Uhr stellt der Test.
  ServerWalkingRoutes(this._client, {this._now = DateTime.now});

  final FunctionsClient _client;
  final DateTime Function() _now;

  bool _hasStopped = false;
  DateTime? _pausedUntil;

  @override
  WalkingRouteCall? find(WalkingQuestion question) {
    final DateTime? pausedUntil = _pausedUntil;
    if (_hasStopped || (pausedUntil != null && _now().isBefore(pausedUntil))) {
      return null;
    }
    return _ServerCall(this, question);
  }

  /// Merkt sich, was [failure] für alle Wege heißt, und sagt, was er für
  /// diesen einen heißt.
  NoRouteReason _reasonOf(EdgeFunctionFailure failure) {
    if (failure.status == 404) {
      _hasStopped = true;
      return NoRouteReason.failed;
    }
    switch (failure.code) {
      case 'not_configured' || 'not_allowed':
        _hasStopped = true;
      case 'limit_reached':
        final Duration pause = failure.retryAfter ?? walkingRoutePause;
        _pausedUntil = _now().add(
          pause < walkingRouteLongestPause ? pause : walkingRouteLongestPause,
        );
        return NoRouteReason.busy;
      case 'invalid_request':
        return NoRouteReason.refused;
    }
    return NoRouteReason.failed;
  }
}

class _ServerCall implements WalkingRouteCall {
  _ServerCall(this._routes, WalkingQuestion question)
    : _call = EdgeFunctionCall(
        _routes._client,
        'walking-route',
        question: <String, Object?>{
          'from': _json(question.from),
          if (question.via.isEmpty)
            'to': _json(question.to)
          else
            'stops': <Object>[
              for (final WalkingPoint stop in <WalkingPoint>[
                ...question.via,
                question.to,
              ])
                _json(stop),
            ],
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
      throw NoWalkingRoute(_routes._reasonOf(failure));
    }
  }

  static Map<String, double> _json(WalkingPoint point) => <String, double>{
    'lat': point.latitude,
    'lng': point.longitude,
  };

  static List<WalkingPoint> _pathOf(Object? answer) {
    final Object? path = answer is Map ? answer['path'] : null;
    if (path is! List || path.length < 2) {
      throw const NoWalkingRoute(NoRouteReason.failed);
    }
    return <WalkingPoint>[
      for (final Object? point in path)
        if (point case [
          final num latitude,
          final num longitude,
        ] when latitude.abs() <= 90 && longitude.abs() <= 180)
          (latitude: latitude.toDouble(), longitude: longitude.toDouble())
        else
          throw const NoWalkingRoute(NoRouteReason.failed),
    ];
  }
}
