import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag fürs Sammeln. `bootstrap()` ersetzt den Standard durch
/// den Supabase-Adapter; `test/app/bootstrap_test.dart` prüft das.
final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => unavailableCollectionRepository,
);

/// Ob ein Konto angemeldet ist.
///
/// Eigener Provider statt eines Imports aus `identity`: Regel 10 erlaubt
/// keinen Griff in die Präsentation eines anderen Features. Die
/// App-Komposition verbindet ihn mit der Sitzung.
final collectionSignedInProvider = Provider<bool>((ref) => false);

/// Die Uhr für die Vorprüfung, UTC. Tests ersetzen sie.
final collectClockProvider = Provider<DateTime Function()>(
  (ref) =>
      () => DateTime.now().toUtc(),
);

/// Die Pause vor einer Wiederholung. Tests ersetzen sie, damit kein
/// echter Zeitgeber läuft.
final collectWaitProvider = Provider<Future<void> Function(Duration)>(
  (ref) => Future<void>.delayed,
);

/// Eine monotone Uhr: die seit einem festen Punkt vergangene Zeit (P77).
///
/// Monoton heißt: sie springt nicht, wenn jemand die Uhr des Geräts stellt
/// oder ein Zeitabgleich sie korrigiert. [Stopwatch] läuft auf der
/// monotonen Uhr der Plattform. Tests ersetzen sie.
final collectElapsedProvider = Provider<Duration Function()>((ref) {
  final Stopwatch watch = Stopwatch()..start();
  return () => watch.elapsed;
});

/// Eine Ortung, so wie das Sammeln sie braucht.
///
/// Ein Record und kein Typ aus `services/location`: die Anwendungsschicht
/// eines Features kennt den Ortungsdienst nicht, die Präsentation übersetzt.
typedef CollectFix = ({
  double latitude,
  double longitude,
  double accuracyMeters,
  DateTime measuredAtUtc,
});

/// Fragt einmal nach einer **neuen** Ortung (P77).
///
/// Antwortet `null`, wenn innerhalb seiner eigenen Frist keine kommt. Die
/// Frist gehört dem Anbieter, nicht dem Dienst: nur er weiß, ob überhaupt
/// ein Ortungsstrom läuft.
typedef CollectRemeasure = Future<CollectFix?> Function();

/// Der Dienst hinter dem Sammeln auf der Karte.
final collectFactServiceProvider = Provider<CollectFactService>(
  (ref) => CollectFactService(
    repository: ref.watch(collectionRepositoryProvider),
    isSignedIn: () => ref.read(collectionSignedInProvider),
    now: ref.watch(collectClockProvider),
    wait: ref.watch(collectWaitProvider),
    elapsed: ref.watch(collectElapsedProvider),
  ),
);

/// Entscheidet, ob und wie ein Sammeln an den Server geht.
///
/// Abgemeldet: gar nicht (Runde 2, Gäste sammeln lokal). Angemeldet: ein
/// [CollectAttempt] mit neuer Operationskennung, erst durch die
/// Vorprüfung, dann an [CollectionRepository]. Die lokale Liste führt der
/// Aufrufer weiter; sie ist der Zwischenspeicher, der Server die Wahrheit.
///
/// ## Ohne Netz (P08d)
///
/// `collect_fact` nimmt eine Messung nur 30 s lang an. Ein Sammeln, das
/// später nachgereicht würde, lehnte der Server ab; eine Warteschlange über
/// den Neustart hinaus wäre also nutzlos. Deshalb wiederholt der Dienst einen
/// [CollectUnavailable] nach [retryDelays], **solange die Messung im Fenster
/// liegt**, und immer mit derselben Operationskennung: kam ein Aufruf doch
/// an, antwortet der Server aus seinem Journal und bucht nicht doppelt.
///
/// Bleibt das Netz weg, steht der Fakt nur in der lokalen Sammlung. Ihn als
/// `record_offline_collection` nachzutragen (ohne Münzen, so will es das
/// Schema) gehört zum Abgleich der Sammlung mit dem Server in P09.
///
/// ## Alter der Messung und falsche Uhr (P77, D13)
///
/// Der Vertrag bleibt `p_measured_at`, die Zeit des Fix selbst. Ein Alter
/// in Millisekunden ließe sich unter Android nicht belegen:
/// `geolocator_android` reicht nur `Location.getTime()` weiter, die monotone
/// Zeit des Fix nicht (`docs/rebuild/p77-messalter.md`). Daraus folgen zwei
/// Regeln:
///
/// * **Unplausibel heißt: einmal neu messen, nie glauben.** Liegt die
///   Messung nach der Geräteuhr außerhalb des Fensters (zu alt oder aus der
///   Zukunft), kann das ein alter Fix aus dem Zwischenspeicher sein oder eine
///   falsche Uhr; unterscheiden lässt es sich nicht. Der Dienst fragt dann
///   genau einmal über [CollectRemeasure] nach einer neuen Ortung, und die
///   muss dieselbe Vorprüfung bestehen. Ein alter Fix wird so nie gesendet.
/// * **Nach der Prüfung zählt die monotone Uhr.** Ob eine Wiederholung noch
///   im Fenster liegt, rechnet der Dienst aus dem geprüften Alter plus der
///   seitdem monoton vergangenen Zeit. Ein Stellen der Uhr zwischen zwei
///   Versuchen ändert daran nichts.
///
/// ## Zu langsames Netz (E-724)
///
/// Kam der Aufruf zu spät an oder blieb die Antwort aus, war der Fund ohne
/// Coins verloren, obwohl man noch davorsteht. Dann gibt es einmal eine neue
/// Ortung und mit ihr einen zweiten Versuch. Doppelt bucht der Server nicht, er
/// kennt je Konto und Fakt nur einen Fund.
class CollectFactService {
  /// Erzeugt den Dienst.
  CollectFactService({
    required this._repository,
    required this._isSignedIn,
    required this._now,
    required this._wait,
    required this._elapsed,
  });

  /// Die Pausen vor der ersten, zweiten und dritten Wiederholung.
  static const List<Duration> retryDelays = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  final CollectionRepository _repository;
  final bool Function() _isSignedIn;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;
  final Duration Function() _elapsed;

  /// `null` für Gäste. Wirft [CollectFailure], wenn die Vorprüfung oder der
  /// Server ablehnt.
  ///
  /// [remeasure] holt eine neue Ortung, wenn die übergebene nicht im
  /// Messfenster liegt; ohne ihn bleibt es bei der Ablehnung.
  Future<CollectOutcome?> collect({
    required int factId,
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required DateTime measuredAtUtc,
    CollectRemeasure? remeasure,
  }) async {
    if (!_isSignedIn()) {
      return null;
    }
    final String operationId = newOperationId();
    CollectAttempt attemptOf(CollectFix fix, {String? newId}) => CollectAttempt(
      factId: factId,
      latitude: fix.latitude,
      longitude: fix.longitude,
      accuracyMeters: fix.accuracyMeters,
      measuredAtUtc: fix.measuredAtUtc,
      operationId: newId ?? operationId,
    );
    CollectAttempt attempt = attemptOf((
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracyMeters,
      measuredAtUtc: measuredAtUtc,
    ));
    DateTime checkedAt = _now();
    CollectFailure? rejected = attempt.precheck(nowUtc: checkedAt);
    if (rejected is CollectMeasurementStale && remeasure != null) {
      final CollectFix? fresh = await _remeasureOnce(remeasure);
      if (fresh == null) {
        throw rejected;
      }
      attempt = attemptOf(fresh);
      checkedAt = _now();
      rejected = attempt.precheck(nowUtc: checkedAt);
    }
    if (rejected != null) {
      throw rejected;
    }
    final Duration sentAt = _elapsed();
    try {
      return await _send(attempt, checkedAt);
    } on CollectFailure catch (failure) {
      final bool isLate = switch (failure) {
        // Lehnt der Server sofort ab, geht die Uhr falsch. Das soll man gleich
        // lesen, eine neue Ortung hülfe nicht.
        CollectMeasurementStale() =>
          checkedAt.difference(attempt.measuredAtUtc) + (_elapsed() - sentAt) >
              CollectAttempt.maxMeasurementAge,
        CollectUnavailable(:final bool reachedServer) => reachedServer,
        _ => false,
      };
      final CollectFix? fresh = isLate && remeasure != null
          ? await _remeasureOnce(remeasure)
          : null;
      if (fresh == null) {
        rethrow;
      }
      final CollectAttempt second = attemptOf(fresh, newId: newOperationId());
      if (second.precheck(nowUtc: _now()) != null) {
        rethrow;
      }
      return await _secondChance(attempt, second) ?? (throw failure);
    }
  }

  /// `null`, wenn auch [second] scheitert.
  Future<CollectOutcome?> _secondChance(
    CollectAttempt first,
    CollectAttempt second,
  ) async {
    final CollectOutcome outcome;
    try {
      outcome = await _repository.collect(second);
    } on CollectFailure {
      return null;
    }
    if (!outcome.alreadyClaimed) {
      return outcome;
    }
    // Dann kam [first] wohl doch noch an. Mit seiner Kennung antwortet der
    // Server aus dem Journal und nennt die echte Buchung.
    try {
      return await _repository.collect(first);
    } on CollectFailure {
      return outcome;
    }
  }

  /// Schickt [attempt] und wiederholt ihn ohne Netz nach [retryDelays].
  Future<CollectOutcome> _send(
    CollectAttempt attempt,
    DateTime checkedAt,
  ) async {
    // Ab hier die monotone Uhr: das geprüfte Alter plus die seitdem
    // vergangene Zeit, unabhängig davon, ob jemand die Geräteuhr stellt.
    final Duration ageWhenChecked = checkedAt.difference(attempt.measuredAtUtc);
    final Duration elapsedWhenChecked = _elapsed();
    for (int retry = 0; ; retry++) {
      try {
        return await _repository.collect(attempt);
      } on CollectUnavailable {
        if (retry == retryDelays.length) {
          rethrow;
        }
        await _wait(retryDelays[retry]);
        // Außerhalb des Fensters nähme der Server die Messung nicht mehr.
        // Gemeldet wird trotzdem der Netzfehler, er ist der eigentliche Grund.
        final Duration age = ageWhenChecked + (_elapsed() - elapsedWhenChecked);
        if (age > CollectAttempt.maxMeasurementAge) {
          rethrow;
        }
      }
    }
  }

  /// Fragt genau einmal nach einer neuen Ortung. Ein Fehler zählt wie
  /// keine Antwort: die Ablehnung der alten Messung bleibt dann stehen.
  Future<CollectFix?> _remeasureOnce(CollectRemeasure remeasure) async {
    try {
      return await remeasure();
    } on Object {
      return null;
    }
  }
}
