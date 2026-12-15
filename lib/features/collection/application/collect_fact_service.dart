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

/// Der Dienst hinter dem Sammeln auf der Karte.
final collectFactServiceProvider = Provider<CollectFactService>(
  (ref) => CollectFactService(
    repository: ref.watch(collectionRepositoryProvider),
    isSignedIn: () => ref.read(collectionSignedInProvider),
    now: ref.watch(collectClockProvider),
    wait: ref.watch(collectWaitProvider),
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
class CollectFactService {
  /// Erzeugt den Dienst.
  CollectFactService({
    required this._repository,
    required this._isSignedIn,
    required this._now,
    required this._wait,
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

  /// `null` für Gäste. Wirft [CollectFailure], wenn die Vorprüfung oder der
  /// Server ablehnt.
  Future<CollectOutcome?> collect({
    required int factId,
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required DateTime measuredAtUtc,
  }) async {
    if (!_isSignedIn()) {
      return null;
    }
    final CollectAttempt attempt = CollectAttempt(
      factId: factId,
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracyMeters,
      measuredAtUtc: measuredAtUtc,
      operationId: newOperationId(),
    );
    final CollectFailure? rejected = attempt.precheck(nowUtc: _now());
    if (rejected != null) {
      throw rejected;
    }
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
        if (attempt.precheck(nowUtc: _now()) != null) {
          rethrow;
        }
      }
    }
  }
}
