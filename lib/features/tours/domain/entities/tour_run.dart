/// Der laufende Rundgang und seine Übergänge, `nv1-rundgang.md` 4b.
///
/// Unveränderlich, ohne Uhr und ohne Koordinaten außer Start und Ziel: Wie weit
/// jemand gelaufen ist und ob er am Ende steht, rechnet
/// `ActiveTourNotifier` aus der Ortung.
library;

import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';

/// Mehr Stopps hat kein Rundgang.
const int tourMaxStops = 20;

/// Der Stand eines Stopps.
enum TourStopState {
  /// Noch nicht eingesammelt.
  open('open'),

  /// Eingesammelt. Das bleibt so, auch wenn der Server es später ablehnt.
  reached('reached'),

  /// Ausgelassen, lässt sich zurückholen.
  skipped('skipped');

  const TourStopState(this.code);

  /// So steht der Stand im Gerätespeicher. Umbenennen heißt neue Version.
  final String code;
}

/// Ein Stopp der Route.
typedef TourRunStop = ({int factId, TourStopState state});

/// Wo der Rundgang steht. Abgeleitet, nie gespeichert.
enum TourPhase {
  /// Mindestens ein Stopp ist offen und da.
  underway,

  /// Kein Stopp mehr offen, noch nicht am Start.
  returning,

  /// Wieder am Start.
  arrived,

  /// Beendet, das Ergebnis steht fest.
  ended,
}

/// Was einem Rundgang passieren kann.
sealed class TourEvent {
  const TourEvent();
}

/// Der Fakt [factId] wurde an diesem Gerät eingesammelt.
final class TourFactCollected extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourFactCollected(this.factId);

  /// Der Fakt, ein Stopp oder ein Abstecher.
  final int factId;
}

/// Die Sammlung enthält jetzt [factIds], egal von welchem Gerät.
///
/// Der Zeiger bleibt stehen, sonst liefe die Route dort weiter, wo das andere
/// Gerät ist (E-433).
final class TourCollectionSynced extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourCollectionSynced(this.factIds);

  /// Alle gesammelten Fakten.
  final Set<int> factIds;
}

/// Jemand steht am Stopp [factId], der schon gesammelt ist. Zählt nur bei
/// einer fertigen Tour: Dort hakt die Sammlung nichts von selbst ab (P170).
final class TourStopVisited extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourStopVisited(this.factId);

  /// Der Fakt des Stopps.
  final int factId;
}

/// Der Stopp [factId] wird ausgelassen.
final class TourStopSkipped extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourStopSkipped(this.factId);

  /// Der Fakt des Stopps.
  final int factId;
}

/// Der ausgelassene Stopp [factId] kommt zurück.
final class TourStopRestored extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourStopRestored(this.factId);

  /// Der Fakt des Stopps.
  final int factId;
}

/// Es gibt die Fakten [factIds]. Leer heißt gescheitert und ändert nichts.
final class TourFactsLoaded extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourFactsLoaded(this.factIds);

  /// Alle Fakten, die ein Stopp sein können.
  final Set<int> factIds;
}

/// Eine brauchbare Ortung.
final class TourLocated extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourLocated({required this.isAtStart, this.walkedInMeters = 0});

  /// Was seit der letzten gezählten Ortung dazukam.
  final double walkedInMeters;

  /// Ob das dort ist, wo der Weg endet: am Ziel, ohne Ziel am Start.
  final bool isAtStart;
}

/// „Weitergehen“ nach langer Pause.
final class TourContinued extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourContinued();
}

/// „Beenden“ oder „Ergebnis ansehen“.
final class TourEnded extends TourEvent {
  /// Erzeugt das Ereignis.
  const TourEnded();
}

/// Ein laufender oder gerade beendeter Rundgang.
final class TourRun {
  const TourRun._({
    required this.start,
    required this.plannedMinutes,
    required this.plannedMeters,
    required this.stops,
    required this.lastReachedIndex,
    required this.detours,
    required this.walkedInMeters,
    required this.startedAt,
    required this.lastSeenAt,
    required this.arrivedAt,
    required this.endedAt,
    this.goal,
    this.curatedId,
    this._gone = const <int>{},
    this._isAtStart = false,
  });

  /// Geht los. [factIds] sind die Stopps in Gehreihenfolge, ein bis
  /// [tourMaxStops], jeder einmal.
  factory TourRun.start({
    required TourStart start,
    required int plannedMinutes,
    required double plannedMeters,
    required List<int> factIds,
    required DateTime at,
    TourGoal? goal,
    String? curatedId,
  }) => TourRun._(
    start: start,
    goal: goal,
    curatedId: curatedId,
    plannedMinutes: plannedMinutes,
    plannedMeters: plannedMeters,
    stops: List<TourRunStop>.unmodifiable(<TourRunStop>[
      for (final int id in factIds) (factId: id, state: TourStopState.open),
    ]),
    lastReachedIndex: null,
    detours: const <int>{},
    walkedInMeters: 0,
    startedAt: at.toUtc(),
    lastSeenAt: at.toUtc(),
    arrivedAt: null,
    endedAt: null,
  );

  /// Ab dann fragt die App, ob es weitergeht, und so lange zeigt das Ergebnis
  /// eine Zeit und bleibt liegen.
  static const Duration _day = Duration(hours: 24);

  /// So lange bleibt ein laufender Rundgang ohne Bewegung liegen. Er enthält
  /// einen Ort.
  static const Duration _keptWhileRunning = Duration(days: 7);

  /// Feiner wird [lastSeenAt] im Stehen nicht nachgeführt. Jede Ortung zu
  /// speichern hieße, jede Sekunde zu schreiben.
  static const Duration _seenEvery = Duration(minutes: 1);

  /// Wo es losging und, ohne [goal], endet.
  final TourStart start;

  /// Das eigene Ziel einer fertigen Tour, `null` beim Rundgang.
  final TourGoal? goal;

  /// Die Kennung der fertigen Tour, `null` beim Rundgang (P170).
  final String? curatedId;

  /// Ob das eine fertige Tour ist.
  bool get isCurated => curatedId != null;

  /// Die geplante Zeit.
  final int plannedMinutes;

  /// Der geplante Weg.
  final double plannedMeters;

  /// Die Stopps in Gehreihenfolge. Ihre Nummer ist die Stelle hier plus eins.
  final List<TourRunStop> stops;

  /// Der Zeiger: der zuletzt an diesem Gerät eingesammelte Stopp.
  final int? lastReachedIndex;

  /// Eingesammelte Fakten, die kein Stopp sind.
  final Set<int> detours;

  /// Gelaufene Meter, angezeigt mit „ca.“.
  final double walkedInMeters;

  /// Beginn, alle Zeiten in UTC.
  final DateTime startedAt;

  /// Wann hier zuletzt etwas geschah, auf eine Minute genau.
  final DateTime lastSeenAt;

  /// Wann der Start wieder erreicht war.
  final DateTime? arrivedAt;

  /// Wann der Rundgang beendet wurde.
  final DateTime? endedAt;

  /// Stopps, deren Fakt es gerade nicht gibt. Nicht gespeichert.
  final Set<int> _gone;

  /// Ob die letzte brauchbare Ortung am Start lag. Nicht gespeichert.
  final bool _isAtStart;

  /// Siehe [TourPhase].
  TourPhase get phase => endedAt != null
      ? TourPhase.ended
      : nextStopIndex != null
      ? TourPhase.underway
      : arrivedAt != null
      ? TourPhase.arrived
      : TourPhase.returning;

  /// Die Stelle des Stopps, der dran ist: der erste offene hinter dem Zeiger,
  /// dann von vorn. `null`, wenn keiner mehr offen und da ist oder der
  /// Rundgang beendet wurde.
  int? get nextStopIndex {
    if (endedAt != null) {
      return null;
    }
    final int from = (lastReachedIndex ?? -1) + 1;
    for (int i = 0; i < stops.length; i++) {
      final int index = (from + i) % stops.length;
      final TourRunStop stop = stops[index];
      if (stop.state == TourStopState.open && !_gone.contains(stop.factId)) {
        return index;
      }
    }
    return null;
  }

  /// Ob es den Fakt [factId] nach dem letzten Laden nicht mehr gibt.
  bool isGone(int factId) => _gone.contains(factId);

  /// Ob nichts mehr zu tun ist, weil es die Geschichten nicht mehr gibt, und
  /// kein Stopp je erreicht wurde. Dann wäre „Zum Startpunkt“ ein Hohn.
  bool get hasOnlyLostStops =>
      endedAt == null &&
      nextStopIndex == null &&
      reachedCount == 0 &&
      stops.any(
        (TourRunStop stop) =>
            stop.state == TourStopState.open && _gone.contains(stop.factId),
      );

  /// So viele Stopps sind eingesammelt.
  int get reachedCount => stops
      .where((TourRunStop stop) => stop.state == TourStopState.reached)
      .length;

  /// Wie lange es gedauert hat, `null` vor dem Ende und über 24 Stunden.
  Duration? get duration {
    final DateTime? until = arrivedAt ?? endedAt;
    if (until == null) {
      return null;
    }
    final Duration taken = until.difference(startedAt);
    return taken > _day ? null : (taken.isNegative ? Duration.zero : taken);
  }

  /// Ob die App beim Öffnen fragen soll, ob es weitergeht.
  bool needsConfirmationAt(DateTime now) =>
      endedAt == null && now.difference(lastSeenAt) > _day;

  /// Ob der Eintrag beim Öffnen still verschwindet.
  bool isExpiredAt(DateTime now) {
    final DateTime? ended = endedAt;
    return ended == null
        ? now.difference(lastSeenAt) > _keptWhileRunning
        : now.difference(ended) > _day;
  }

  /// Der Rundgang nach [event], derselbe, wenn sich nichts geändert hat.
  TourRun apply(TourEvent event, DateTime at) {
    if (endedAt != null) {
      return this;
    }
    final DateTime now = at.toUtc();
    final TourRun next = switch (event) {
      TourFactCollected(:final int factId) => _collected(factId),
      // Die Halte einer fertigen Tour stehen fest: Gesammelt heißt dort nicht
      // gewesen.
      TourCollectionSynced() when isCurated => this,
      TourCollectionSynced(:final Set<int> factIds) => _withStops(
        (TourRunStop stop) => factIds.contains(stop.factId),
        TourStopState.reached,
      ),
      TourStopVisited(:final int factId) => isCurated ? _visited(factId) : this,
      TourStopSkipped(:final int factId) => _withStops(
        (TourRunStop stop) =>
            stop.factId == factId && stop.state == TourStopState.open,
        TourStopState.skipped,
      ),
      TourStopRestored(:final int factId) => _withStops(
        (TourRunStop stop) =>
            stop.factId == factId && stop.state == TourStopState.skipped,
        TourStopState.open,
      ),
      TourFactsLoaded(:final Set<int> factIds) => _loaded(factIds),
      TourLocated() => _located(event, now),
      TourContinued() => _copy(lastSeenAt: now),
      TourEnded() => _copy(endedAt: _notBeforeStart(now)),
    };
    return identical(next, this) ? this : next._settled(now);
  }

  TourRun _collected(int factId) {
    final int index = stops.indexWhere(
      (TourRunStop stop) => stop.factId == factId,
    );
    if (index < 0) {
      return detours.contains(factId)
          ? this
          : _copy(detours: Set<int>.unmodifiable(<int>{...detours, factId}));
    }
    final TourRun reached = _withStops(
      (TourRunStop stop) => stop.factId == factId,
      TourStopState.reached,
    );
    return index == lastReachedIndex
        ? reached
        : reached._copy(lastReachedIndex: index);
  }

  TourRun _visited(int factId) =>
      stops.any(
        (TourRunStop stop) =>
            stop.factId == factId && stop.state != TourStopState.reached,
      )
      ? _collected(factId)
      : this;

  /// Setzt alle Stopps, auf die [applies] zutrifft, auf [state].
  TourRun _withStops(
    bool Function(TourRunStop stop) applies,
    TourStopState state,
  ) {
    bool changes(TourRunStop stop) => stop.state != state && applies(stop);
    return !stops.any(changes)
        ? this
        : _copy(
            stops: List<TourRunStop>.unmodifiable(<TourRunStop>[
              for (final TourRunStop stop in stops)
                changes(stop) ? (factId: stop.factId, state: state) : stop,
            ]),
          );
  }

  TourRun _loaded(Set<int> factIds) {
    if (factIds.isEmpty) {
      return this;
    }
    final Set<int> gone = <int>{
      for (final TourRunStop stop in stops)
        if (!factIds.contains(stop.factId)) stop.factId,
    };
    return gone.length == _gone.length && _gone.containsAll(gone)
        ? this
        : _copy(gone: gone);
  }

  TourRun _located(TourLocated event, DateTime now) {
    // Wieder da heißt fertig: Der Heimweg gehört nicht mehr dazu.
    final double walked = phase == TourPhase.arrived ? 0 : event.walkedInMeters;
    final bool isSeenAnew = now.difference(lastSeenAt).abs() >= _seenEvery;
    return walked == 0 && event.isAtStart == _isAtStart && !isSeenAnew
        ? this
        : _copy(
            walkedInMeters: walkedInMeters + walked,
            isAtStart: event.isAtStart,
            lastSeenAt: isSeenAnew ? now : lastSeenAt,
          );
  }

  /// Zieht die Ankunft nach. Das passiert bei jedem Ereignis, denn wer beim
  /// letzten Stopp schon am Start steht, bekommt vielleicht keine Ortung mehr.
  TourRun _settled(DateTime now) => switch (phase) {
    TourPhase.underway when arrivedAt != null => _copy(clearArrival: true),
    TourPhase.returning when _isAtStart => _copy(
      arrivedAt: _notBeforeStart(now),
    ),
    _ => this,
  };

  /// Eine verstellte Uhr darf keinen Stand erzeugen, den [tryFromPayload]
  /// beim nächsten Start verwirft.
  DateTime _notBeforeStart(DateTime now) =>
      now.isBefore(startedAt) ? startedAt : now;

  TourRun _copy({
    List<TourRunStop>? stops,
    int? lastReachedIndex,
    Set<int>? detours,
    double? walkedInMeters,
    DateTime? lastSeenAt,
    DateTime? arrivedAt,
    bool clearArrival = false,
    DateTime? endedAt,
    Set<int>? gone,
    bool? isAtStart,
  }) => TourRun._(
    start: start,
    goal: goal,
    curatedId: curatedId,
    plannedMinutes: plannedMinutes,
    plannedMeters: plannedMeters,
    stops: stops ?? this.stops,
    lastReachedIndex: lastReachedIndex ?? this.lastReachedIndex,
    detours: detours ?? this.detours,
    walkedInMeters: walkedInMeters ?? this.walkedInMeters,
    startedAt: startedAt,
    lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    arrivedAt: clearArrival ? null : arrivedAt ?? this.arrivedAt,
    endedAt: endedAt ?? this.endedAt,
    gone: gone ?? _gone,
    isAtStart: isAtStart ?? _isAtStart,
  );

  /// Liest einen gespeicherten Rundgang, `null` bei jeder kaputten Form.
  static TourRun? tryFromPayload(Object? payload) {
    if (payload is! Map<Object?, Object?>) {
      return null;
    }
    final TourStart? start = TourStart.tryFromPayload(payload['start']);
    // Beide dürfen fehlen: Der Rundgang hat sie nicht.
    final TourGoal? goal = TourGoal.tryFromPayload(payload['goal']);
    final Object? curatedId = payload['curated'];
    final Object? minutes = payload['minutes'];
    final double? meters = _tryMeters(payload['meters']);
    final double? walked = _tryMeters(payload['walked']);
    final List<TourRunStop>? stops = _tryStops(payload['stops']);
    final Object? last = payload['last'];
    final Set<int>? detours = tryTourFactIds(payload['detours'])?.toSet();
    final DateTime? startedAt = tryTourTime(payload['startedAt']);
    final DateTime? lastSeenAt = tryTourTime(payload['lastSeenAt']);
    final DateTime? arrivedAt = tryTourTime(payload['arrivedAt']);
    final DateTime? endedAt = tryTourTime(payload['endedAt']);
    if (start == null ||
        goal == null && payload['goal'] != null ||
        curatedId is! String? ||
        minutes is! int ||
        meters == null ||
        walked == null ||
        stops == null ||
        last is! int? ||
        last != null && (last < 0 || last >= stops.length) ||
        detours == null ||
        startedAt == null ||
        lastSeenAt == null ||
        arrivedAt == null && payload['arrivedAt'] != null ||
        endedAt == null && payload['endedAt'] != null ||
        endedAt != null && endedAt.isBefore(startedAt)) {
      return null;
    }
    return TourRun._(
      start: start,
      goal: goal,
      curatedId: curatedId,
      plannedMinutes: minutes,
      plannedMeters: meters,
      stops: stops,
      lastReachedIndex: last,
      detours: Set<int>.unmodifiable(detours),
      walkedInMeters: walked,
      startedAt: startedAt,
      lastSeenAt: lastSeenAt,
      arrivedAt: arrivedAt,
      endedAt: endedAt,
    );
  }

  static double? _tryMeters(Object? value) =>
      value is num && value.isFinite && value >= 0 ? value.toDouble() : null;

  static List<TourRunStop>? _tryStops(Object? payload) {
    if (payload is! List<Object?>) {
      return null;
    }
    final List<TourRunStop> stops = <TourRunStop>[];
    for (final Object? entry in payload) {
      if (entry case <Object?, Object?>{
        'id': final int id,
        'state': final Object? code,
      }) {
        final TourStopState? state = TourStopState.values
            .where((TourStopState state) => state.code == code)
            .firstOrNull;
        if (state == null) {
          return null;
        }
        stops.add((factId: id, state: state));
      } else {
        return null;
      }
    }
    return isTourStopList(<int>[for (final TourRunStop s in stops) s.factId])
        ? List<TourRunStop>.unmodifiable(stops)
        : null;
  }

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'start': start.toPayload(),
    if (goal case final TourGoal goal) 'goal': goal.toPayload(),
    if (curatedId case final String id) 'curated': id,
    'minutes': plannedMinutes,
    'meters': plannedMeters,
    'stops': <Object?>[
      for (final TourRunStop stop in stops)
        <String, Object?>{'id': stop.factId, 'state': stop.state.code},
    ],
    'last': lastReachedIndex,
    'detours': detours.toList(),
    'walked': walkedInMeters,
    'startedAt': startedAt.toIso8601String(),
    'lastSeenAt': lastSeenAt.toIso8601String(),
    'arrivedAt': arrivedAt?.toIso8601String(),
    'endedAt': endedAt?.toIso8601String(),
  };

  /// Ohne Ort und ohne Nummern, `docs/engineering/security.md` §6.
  @override
  String toString() => 'TourRun(${phase.name})';
}

/// Ob [factIds] eine Route sein kann: ein bis [tourMaxStops] Stopps, keiner
/// doppelt.
bool isTourStopList(List<int> factIds) =>
    factIds.isNotEmpty &&
    factIds.length <= tourMaxStops &&
    factIds.toSet().length == factIds.length;

/// Eine gespeicherte Liste von Fakt-Nummern, `null` bei anderer Form.
List<int>? tryTourFactIds(Object? payload) =>
    payload is List<Object?> && payload.every((Object? id) => id is int)
    ? payload.cast<int>()
    : null;

/// Ein gespeicherter Zeitpunkt in UTC, `null` bei anderer Form.
DateTime? tryTourTime(Object? payload) {
  final DateTime? time = payload is String ? DateTime.tryParse(payload) : null;
  return time != null && time.isUtc ? time : null;
}
