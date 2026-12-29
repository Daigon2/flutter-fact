/// Der echte Fußweg über einen ganzen Rundgang (P142,
/// `docs/rebuild/p142-rundgang-fussweg.md`).
///
/// Bis er da ist, und wenn er nicht kommt, gilt die Schätzung des Planers.
library;

import 'dart:async';

import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So lange muss ein Vorschlag stehen, bevor eine Anfrage hinausgeht.
const Duration tourWalkPause = Duration(milliseconds: 500);

/// So viele Anfragen gibt es je Einrichten.
const int tourWalkMaxQuestions = 10;

/// So viele Wege merkt sich die App, solange sie läuft.
const int _keptWalks = 10;

/// Eine laufende Anfrage. `path` scheitert nie: Ohne Weg kommt `null`.
typedef TourWalkCall = ({
  Future<List<MapPosition>?> path,
  void Function() cancel,
});

/// Fragt nach dem Weg über [TourPlan.ring]. `null`, wenn gerade keine Frage
/// hinausgeht.
typedef AskTourWalk = TourWalkCall? Function(List<MapPosition> ring);

/// Wer solche Wege kennt, `null` für niemanden. `lib/app/tours/` verbindet ihn
/// mit dem Dienst hinter „Weg zeigen“.
final Provider<AskTourWalk?> askTourWalkProvider = Provider<AskTourWalk?>(
  (ref) => null,
);

/// Der echte Weg zu einem Rundgang.
final class TourWalk {
  /// Der Weg [path] des Dienstes zu [plan]. Er beginnt und endet auf einer
  /// Straße, das Stück vom Start dorthin kommt dazu.
  TourWalk(TourPlan plan, List<MapPosition> path)
    : start = plan.start,
      goal = plan.goal,
      stopIds = _idsOf(plan),
      path = List<MapPosition>.unmodifiable(<MapPosition>[
        plan.start.position,
        ...path,
        plan.goal ?? plan.start.position,
      ]);

  /// Wo er beginnt und, ohne [goal], endet.
  final TourStart start;

  /// Das Ziel einer fertigen Tour, `null` beim Rundweg.
  final MapPosition? goal;

  /// Die Nummern der Stopps in Gehreihenfolge.
  final List<int> stopIds;

  /// Die Linie für die Karte.
  final List<MapPosition> path;

  /// Wie lang er ist.
  late final double meters = <double>[
    for (int i = 1; i < path.length; i++)
      path[i - 1].distanceInMetersTo(path[i]),
  ].fold(0, (double sum, double leg) => sum + leg);

  /// Gehen und Verweilen zusammen, gerechnet wie [TourPlan.totalMinutes].
  double get minutes =>
      meters / tourWalkMetersPerMinute + stopIds.length * tourMinutesPerStop;

  /// Ob er deutlich länger dauert als die gewünschten [wished] Minuten.
  bool isMuchLongerThan(int wished) =>
      minutes > wished * 1.15 && minutes > wished + 10;

  /// Ohne Koordinaten (`docs/engineering/security.md` §6).
  @override
  String toString() => 'TourWalk(${stopIds.length})';
}

List<int> _idsOf(TourPlan plan) => <int>[
  for (final Fact stop in plan.stops) stop.id.value,
];

/// Findet den Weg zu einem Rundgang.
extension FindTourWalk on List<TourWalk> {
  /// Der zu [plan].
  TourWalk? of(TourPlan plan) =>
      between(plan.start, _idsOf(plan), goal: plan.goal);

  /// Der von [start] über [stopIds].
  TourWalk? between(TourStart start, List<int> stopIds, {MapPosition? goal}) =>
      where(
        (TourWalk walk) => _isSameRing(
          (walk.start, walk.stopIds, walk.goal),
          (start, stopIds, goal),
        ),
      ).firstOrNull;
}

typedef _Ring = (TourStart, List<int>, MapPosition?);

bool _isSameRing(_Ring a, _Ring b) =>
    a.$1 == b.$1 &&
    a.$3 == b.$3 &&
    a.$2.length == b.$2.length &&
    Iterable<int>.generate(a.$2.length).every((int i) => a.$2[i] == b.$2[i]);

/// Holt die Wege und merkt sie sich, der neueste zuerst.
///
/// Nur im Arbeitsspeicher: Der Start kann die eigene Haustür sein.
class TourWalks extends Notifier<List<TourWalk>> {
  /// Zu welchem Ring die Uhr oder die Anfrage läuft, oder zuletzt lief.
  _Ring? _wanted;
  Timer? _timer;
  TourWalkCall? _call;
  int _questions = 0;

  /// Wozu es bei diesem Einrichten schon keinen Weg gab.
  final List<_Ring> _failed = <_Ring>[];

  @override
  List<TourWalk> build() {
    // Beim Abmelden sind die Wege weg.
    ref
      ..watch(tourAccountProvider)
      ..onDispose(_drop);
    return const <TourWalk>[];
  }

  /// Jemand beginnt mit dem Einrichten.
  void begin() {
    _questions = 0;
    _failed.clear();
    if (_call == null) {
      _wanted = null;
    }
  }

  /// In der Übersicht steht [plan], oder mit `null` etwas anderes.
  ///
  /// Eine laufende Anfrage läuft dann weiter, vielleicht geht es gleich zurück.
  /// Erst ein anderer Ring bricht sie ab.
  void follow(TourPlan? plan) {
    if (ref.read(askTourWalkProvider) == null) {
      return;
    }
    if (plan == null) {
      if (_timer != null) {
        _drop();
      }
      return;
    }
    final _Ring ring = (plan.start, _idsOf(plan), plan.goal);
    if (_wanted case final _Ring wanted when _isSameRing(wanted, ring)) {
      return;
    }
    _drop();
    _wanted = ring;
    if (state.of(plan) == null &&
        !_failed.any((_Ring failed) => _isSameRing(failed, ring))) {
      _timer = Timer(tourWalkPause, () {
        _timer = null;
        unawaited(_ask(plan, ring));
      });
    }
  }

  Future<void> _ask(TourPlan plan, _Ring ring) async {
    if (_questions >= tourWalkMaxQuestions) {
      return;
    }
    final TourWalkCall? call = ref.read(askTourWalkProvider)?.call(plan.ring);
    if (call == null) {
      return;
    }
    _questions++;
    _call = call;
    final List<MapPosition>? path = await call.path;
    if (!ref.mounted || !identical(_call, call)) {
      return;
    }
    _call = null;
    if (path == null) {
      _failed.add(ring);
    } else {
      state = <TourWalk>[TourWalk(plan, path), ...state.take(_keptWalks - 1)];
    }
  }

  void _drop() {
    _timer?.cancel();
    _timer = null;
    _call?.cancel();
    _call = null;
    _wanted = null;
  }
}

/// Siehe [TourWalks].
final NotifierProvider<TourWalks, List<TourWalk>> tourWalksProvider =
    NotifierProvider<TourWalks, List<TourWalk>>(TourWalks.new);
