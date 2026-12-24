/// Der Planer des Rundgangs: reine Funktionen ohne Uhr, Zufall und Netz.
///
/// Verfahren aus `02_Frontend/app/tour-planner.js`: Es kommt immer der Fakt
/// dazu, der je Zusatzminute am meisten bringt, danach löst ein Glätten die
/// Kreuzungen auf. Wo der Plan vom Prototyp abweicht, steht das mit Messung in
/// `docs/rebuild/nv1-rundgang.md`, Abschnitt 4a:
///
/// * Die Eingabe wird nach Nummer sortiert, bei Gleichstand gewinnt die
///   kleinere. Dieselbe Frage ergibt dieselbe Route (E-375).
/// * Das Glätten hält die Grenzen der Teilstücke ein (E-431) und wechselt mit
///   dem Auffüllen, bis nichts mehr dazukommt.
/// * Zu wenig Zeit und zu wenige Geschichten sind zwei Antworten (E-432).
///
/// Mit gewählten Highlights plant er in zwei Runden: erst nur mit dem, was
/// passt, dann mit anderen Geschichten dazwischen, wenn noch viel Zeit bleibt
/// (`docs/rebuild/p133-einrichten.md`, Abschnitt 5).
///
/// Fertige Routen gibt es nicht (J137).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Längstes Teilstück vom Start und zurück, Luftlinie, die Grenze zählt mit.
const double tourMaxOuterLegInMeters = 900;

/// Längstes Teilstück zwischen zwei Stopps.
const double tourMaxLegInMeters = 650;

/// Näher liegen zwei Stopps nie beieinander.
const double tourMinGapInMeters = 35;

/// Mindestabstand für „+ 1 Stopp“.
const double tourAddGapInMeters = 70;

/// Endet der Ring so nah am Start, wird er umgedreht.
const double tourStopAtStartInMeters = 50;

/// Ab so vielen passenden Fakten bleiben nur sie im Topf.
const int tourMinMatchingFacts = 5;

/// Lockerung in dünner Lage: Faktor der Teilstücke, Faktor des Abstands.
const List<(double, double)> _relaxations = <(double, double)>[
  (1, 1),
  (1.5, 0.7),
  (2, 0.5),
];

/// Was sich jemand wünscht.
final class TourWish {
  /// Erzeugt einen Wunsch.
  const TourWish({
    required this.start,
    required this.minutes,
    this.topics = const <FactTopic>{},
    this.highlights = const <FactId>{},
  });

  /// Wo es losgeht und endet.
  final TourStart start;

  /// Wie lange es dauern darf.
  final int minutes;

  /// Welche Themen, leer heißt alle.
  final Set<FactTopic> topics;

  /// Welche Geschichten Highlights sind, wenn jemand Highlights gewählt hat,
  /// siehe `tourHighlightIdsProvider`. Leer heißt nicht gewählt.
  final Set<FactId> highlights;

  bool _matches(Fact fact) =>
      tourWishMatches(fact, topics: topics, highlights: highlights);
}

/// Die Antwort des Planers.
sealed class TourProposal {
  const TourProposal();
}

/// Es gibt einen Rundgang. Ob er kürzer ist als gewünscht und wie viele
/// Stopps zum Thema passen, sagt [plan] selbst, auch nach einer Änderung.
final class TourPlanned extends TourProposal {
  /// Erzeugt die Antwort.
  const TourPlanned(this.plan);

  /// Der Rundweg.
  final TourPlan plan;
}

/// Es kommen keine drei Stopps zusammen.
final class TooFewStories extends TourProposal {
  /// Erzeugt die Antwort.
  const TooFewStories({required this.found, this.enoughFromMinutes});

  /// So viele Stopps kamen zusammen.
  final int found;

  /// Ab dieser Zeit reicht es hier. `null` heißt in keiner, oder dass niemand
  /// gesucht hat (`triesLonger` in [planTour]).
  final int? enoughFromMinutes;

  @override
  bool operator ==(Object other) =>
      other is TooFewStories &&
      other.found == found &&
      other.enoughFromMinutes == enoughFromMinutes;

  @override
  int get hashCode => Object.hash(found, enoughFromMinutes);

  @override
  String toString() =>
      'TooFewStories(found: $found, enoughFromMinutes: $enoughFromMinutes)';
}

/// Eine Änderung an einem gezeigten Vorschlag.
sealed class TourEdit {
  const TourEdit();
}

/// Diesen Stopp streichen.
final class RemoveTourStop extends TourEdit {
  /// Streicht [id].
  const RemoveTourStop(this.id);

  /// Die Nummer des Stopps.
  final FactId id;
}

/// „+ 1 Stopp“. Darf die gewünschte Zeit überschreiten.
final class AddTourStop extends TourEdit {
  /// Erzeugt die Änderung.
  const AddTourStop();
}

/// Welche Fakten Stopp werden dürfen: freigegeben, nicht archiviert, mit Ort,
/// noch nicht gesammelt. [collected] enthält auch, was noch auf den Server
/// wartet. Eigene veröffentlichte Geschichten dürfen, eigene in Prüfung sind
/// nicht freigegeben und fallen damit heraus.
List<Fact> tourCandidates(
  Iterable<Fact> facts, {
  required Set<FactId> collected,
}) => <Fact>[
  for (final Fact fact in facts)
    if (fact.isApproved &&
        !fact.isArchived &&
        fact.hasLocation &&
        !collected.contains(fact.id))
      fact,
];

/// Plant einen Rundweg für [wish] aus [facts], siehe [tourCandidates].
///
/// Reicht die Zeit nicht, sucht er in Zehnern bis [tourLongestMinutes] die
/// erste, die reicht. Das sind bis zu zwanzig Rechnungen mehr, deshalb lässt
/// der Regler es beim Ziehen mit [triesLonger] aus.
TourProposal planTour(
  TourWish wish,
  Iterable<Fact> facts, {
  bool triesLonger = true,
}) {
  final List<_Candidate> all = _candidates(wish.start, facts);
  final List<Fact> stops = _plan(all, wish, wish.minutes);
  if (stops.length >= tourMinStops) {
    return TourPlanned(
      TourPlan(
        start: wish.start,
        minutes: wish.minutes,
        topics: wish.topics,
        highlights: wish.highlights,
        stops: stops,
      ),
    );
  }
  return TooFewStories(
    found: stops.length,
    enoughFromMinutes: triesLonger ? _enoughFrom(all, wish) : null,
  );
}

int? _enoughFrom(List<_Candidate> all, TourWish wish) {
  final int next = (wish.minutes ~/ tourMinutesStep + 1) * tourMinutesStep;
  for (
    int minutes = next;
    minutes <= tourLongestMinutes;
    minutes += tourMinutesStep
  ) {
    if (_plan(all, wish, minutes).length >= tourMinStops) {
      return minutes;
    }
  }
  return null;
}

/// Ändert einen gezeigten Plan, ohne ihn neu zu planen.
///
/// Gibt **denselben** Plan zurück, wenn nichts zu ändern ist: [tourMinStops]
/// bleiben, bei 20 Stopps oder ohne passenden Fakt kommt keiner dazu.
TourPlan editTour(TourPlan plan, TourEdit edit, Iterable<Fact> facts) {
  switch (edit) {
    case RemoveTourStop(:final FactId id):
      if (plan.stops.length <= tourMinStops) {
        return plan;
      }
      final List<Fact> left = <Fact>[
        for (final Fact stop in plan.stops)
          if (stop.id != id) stop,
      ];
      if (left.length == plan.stops.length) {
        return plan;
      }
      final _Ring ring = _Ring.of(_candidates(plan.start, left), left);
      return _edited(plan, ring, removed: <FactId>{...plan.removed, id});
    case AddTourStop():
      if (plan.stops.length >= tourMaxStops) {
        return plan;
      }
      final _Ring ring = _Ring.of(
        _candidates(plan.start, <Fact>[
          ...plan.stops,
          for (final Fact fact in facts)
            if (!plan.removed.contains(fact.id) && !plan.stops.contains(fact))
              fact,
        ]),
        plan.stops,
      );
      for (final (double legs, _) in _relaxations) {
        if (ring.addBest(
          matches: (Fact fact) => tourWishMatches(
            fact,
            topics: plan.topics,
            highlights: plan.highlights,
          ),
          minutes: double.infinity,
          gap: tourAddGapInMeters,
          legs: legs,
        )) {
          return _edited(plan, ring);
        }
      }
      return plan;
  }
}

TourPlan _edited(TourPlan plan, _Ring ring, {Set<FactId>? removed}) {
  // Nach einer Handänderung gilt die weiteste Grenze: ein entfernter Stopp
  // darf ein langes Teilstück hinterlassen.
  ring
    ..smooth(_relaxations.last.$1)
    ..turnIfEndingAtStart();
  return TourPlan(
    start: plan.start,
    minutes: plan.minutes,
    topics: plan.topics,
    highlights: plan.highlights,
    stops: ring.stops,
    removed: removed ?? plan.removed,
  );
}

List<Fact> _plan(List<_Candidate> all, TourWish wish, int minutes) {
  // So weit kommt man hin und zurück, mit etwas Luft.
  final double reach =
      (minutes * tourWalkMetersPerMinute / tourDetourFactor / 2.4).clamp(
        450,
        3000,
      );
  final List<_Candidate> pool = <_Candidate>[
    for (final _Candidate candidate in all)
      if (candidate.toStart <= reach) candidate,
  ];
  final List<_Candidate> matching = <_Candidate>[
    for (final _Candidate candidate in pool)
      if (wish._matches(candidate.fact)) candidate,
  ];
  if (wish.highlights.isEmpty) {
    final _Ring ring = _filled(
      matching.length >= tourMinMatchingFacts ? matching : pool,
      wish,
      minutes,
    )..turnIfEndingAtStart();
    return ring.stops;
  }
  _Ring ring = _filled(matching, wish, minutes);
  if (ring.length < tourMinStops ||
      ring.totalMinutes < minutes * tourShortfallShare) {
    ring = _filled(pool, wish, minutes, kept: ring.stops);
  }
  ring.turnIfEndingAtStart();
  return ring.stops;
}

/// Ein Ring aus [pool], der [kept] enthält und dazu, was passt. In dünner Lage
/// gelten die [_relaxations].
_Ring _filled(
  List<_Candidate> pool,
  TourWish wish,
  int minutes, {
  List<Fact> kept = const <Fact>[],
}) {
  final _Ring ring = _Ring.of(pool, kept);
  final List<int> first = ring._stops;
  final double gap = math.max(tourMinGapInMeters, 60 + 0.6 * minutes);
  for (final (double legs, double gaps) in _relaxations) {
    ring
      .._stops = List<int>.of(first)
      ..fill(
        matches: wish._matches,
        minutes: minutes.toDouble(),
        gap: math.max(tourMinGapInMeters, gap * gaps),
        legs: legs,
      );
    if (ring.length >= tourMinStops) {
      break;
    }
  }
  return ring;
}

/// Alle [facts] mit Ort, nach Nummer sortiert und ohne Doppelte.
List<_Candidate> _candidates(TourStart start, Iterable<Fact> facts) {
  final Map<FactId, Fact> byId = <FactId, Fact>{
    for (final Fact fact in facts)
      if (fact.hasLocation) fact.id: fact,
  };
  final List<Fact> sorted = byId.values.toList()
    ..sort((Fact a, Fact b) => a.id.value.compareTo(b.id.value));
  final MapPosition from = start.position;
  return <_Candidate>[for (final Fact fact in sorted) _Candidate(fact, from)];
}

final class _Candidate {
  _Candidate(this.fact, MapPosition start)
    : position = tourStopPosition(fact),
      toStart = start.distanceInMetersTo(tourStopPosition(fact));

  final Fact fact;
  final MapPosition position;
  final double toStart;
}

/// Der entstehende Ring über einem festen Topf.
///
/// Stopps sind Stellen im Topf, [_start] ist der Startpunkt. Entfernungen von
/// einem Stopp zu allen anderen entstehen einmal je Stopp: bei 5.000 Fakten
/// macht das den Unterschied zwischen Sekunden und Millisekunden.
final class _Ring {
  _Ring(this._pool) : _fromStop = List<Float64List?>.filled(_pool.length, null);

  factory _Ring.of(List<_Candidate> pool, List<Fact> stops) {
    final Map<FactId, int> places = <FactId, int>{
      for (int i = 0; i < pool.length; i++) pool[i].fact.id: i,
    };
    return _Ring(pool)
      .._stops = <int>[for (final Fact stop in stops) places[stop.id]!];
  }

  static const int _start = -1;

  final List<_Candidate> _pool;
  final List<Float64List?> _fromStop;
  List<int> _stops = <int>[];

  int get length => _stops.length;

  List<Fact> get stops => <Fact>[for (final int i in _stops) _pool[i].fact];

  /// Füllt auf und glättet im Wechsel, bis nichts mehr dazukommt.
  void fill({
    required bool Function(Fact fact) matches,
    required double minutes,
    required double gap,
    required double legs,
  }) {
    bool grew = true;
    while (grew) {
      grew = false;
      while (_stops.length < tourMaxStops &&
          addBest(matches: matches, minutes: minutes, gap: gap, legs: legs)) {
        grew = true;
      }
      smooth(legs);
    }
  }

  /// Fügt den Fakt ein, der je Zusatzminute am meisten bringt. `false`, wenn
  /// keiner passt.
  bool addBest({
    required bool Function(Fact fact) matches,
    required double minutes,
    required double gap,
    required double legs,
  }) {
    final double left = minutes - totalMinutes;
    int? best;
    int bestPlace = 0;
    double bestScore = 0;
    for (int i = 0; i < _pool.length; i++) {
      if (_stops.any((int stop) => stop == i || _between(stop, i) < gap)) {
        continue;
      }
      final (int, double)? insertion = _cheapestPlace(i, legs);
      if (insertion == null) {
        continue;
      }
      final double extra = tourWalkMinutes(insertion.$2) + tourMinutesPerStop;
      if (extra > left) {
        continue;
      }
      final Fact fact = _pool[i].fact;
      final double value =
          (matches(fact) ? 1.6 : 1) * (1 + 0.15 * (fact.qualityScore ?? 0));
      final double score = value / (extra + 1);
      // Streng größer: bei Gleichstand bleibt die kleinere Nummer.
      if (score > bestScore) {
        best = i;
        bestPlace = insertion.$1;
        bestScore = score;
      }
    }
    if (best == null) {
      return false;
    }
    _stops.insert(bestPlace, best);
    return true;
  }

  /// Die Stelle mit der kleinsten Zusatzstrecke, `null` wenn jedes Teilstück
  /// zu lang würde.
  (int, double)? _cheapestPlace(int candidate, double legs) {
    (int, double)? cheapest;
    for (int place = 0; place <= _stops.length; place++) {
      final int before = _at(place - 1);
      final int after = _at(place);
      final double there = _between(before, candidate);
      final double onward = _between(after, candidate);
      if (there > _limit(before, candidate, legs) ||
          onward > _limit(candidate, after, legs)) {
        continue;
      }
      final double extra = there + onward - _between(before, after);
      if (cheapest == null || extra < cheapest.$2) {
        cheapest = (place, extra);
      }
    }
    return cheapest;
  }

  /// Löst Kreuzungen auf (2-opt). Der Start bleibt, wo er ist.
  void smooth(double legs) {
    bool improved = true;
    for (int round = 0; improved && round < 40; round++) {
      improved = false;
      for (int i = 0; i < _stops.length - 1; i++) {
        for (int k = i + 1; k < _stops.length; k++) {
          final int before = _at(i - 1);
          final int after = _at(k + 1);
          final int first = _stops[i];
          final int last = _stops[k];
          final double there = _between(before, last);
          final double onward = _between(first, after);
          if (there + onward + 0.5 >=
                  _between(before, first) + _between(last, after) ||
              there > _limit(before, last, legs) ||
              onward > _limit(first, after, legs)) {
            continue;
          }
          _stops.setRange(i, k + 1, _stops.sublist(i, k + 1).reversed.toList());
          improved = true;
        }
      }
    }
  }

  /// Der letzte Stopp liegt am Start: dann beginnt der Weg dort. Umdrehen
  /// kostet keinen Meter.
  void turnIfEndingAtStart() {
    if (_stops.length < 2 ||
        _pool[_stops.last].toStart > tourStopAtStartInMeters ||
        _stops
            .take(_stops.length - 1)
            .any(
              (int stop) => _pool[stop].toStart <= _pool[_stops.last].toStart,
            )) {
      return;
    }
    _stops = _stops.reversed.toList();
  }

  /// Gehen und Verweilen zusammen, ohne Runden.
  double get totalMinutes {
    double meters = 0;
    for (int i = 0; i <= _stops.length; i++) {
      meters += _between(_at(i - 1), _at(i));
    }
    return tourWalkMinutes(meters) + _stops.length * tourMinutesPerStop;
  }

  int _at(int place) =>
      place < 0 || place >= _stops.length ? _start : _stops[place];

  static double _limit(int from, int to, double legs) =>
      (from == _start || to == _start
          ? tourMaxOuterLegInMeters
          : tourMaxLegInMeters) *
      legs;

  double _between(int a, int b) {
    if (a == _start) {
      return b == _start ? 0 : _pool[b].toStart;
    }
    if (b == _start) {
      return _pool[a].toStart;
    }
    return _distancesFrom(a)[b];
  }

  Float64List _distancesFrom(int stop) {
    final Float64List? known = _fromStop[stop];
    if (known != null) {
      return known;
    }
    final MapPosition from = _pool[stop].position;
    return _fromStop[stop] = Float64List.fromList(<double>[
      for (final _Candidate candidate in _pool)
        from.distanceInMetersTo(candidate.position),
    ]);
  }
}
