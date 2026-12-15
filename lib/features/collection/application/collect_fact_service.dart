import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Server-Vertrag fürs Sammeln. `bootstrap()` ersetzt den Standard durch
/// den Supabase-Adapter; `test/app/bootstrap_test.dart` prüft das.
final collectionRepositoryProvider = Provider<CollectionRepository>(
  (ref) => const _UnconfiguredCollectionRepository(),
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

/// Der Dienst hinter dem Sammeln auf der Karte.
final collectFactServiceProvider = Provider<CollectFactService>(
  (ref) => CollectFactService(
    repository: ref.watch(collectionRepositoryProvider),
    isSignedIn: () => ref.read(collectionSignedInProvider),
    now: ref.watch(collectClockProvider),
  ),
);

/// Entscheidet, ob und wie ein Sammeln an den Server geht.
///
/// Abgemeldet: gar nicht (Runde 2, Gäste sammeln lokal). Angemeldet: ein
/// [CollectAttempt] mit neuer Operationskennung, erst durch die
/// Vorprüfung, dann an [CollectionRepository]. Die lokale Liste führt der
/// Aufrufer weiter; sie ist der Zwischenspeicher, der Server die Wahrheit.
class CollectFactService {
  /// Erzeugt den Dienst.
  CollectFactService({
    required this._repository,
    required this._isSignedIn,
    required this._now,
  });

  final CollectionRepository _repository;
  final bool Function() _isSignedIn;
  final DateTime Function() _now;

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
    return _repository.collect(attempt);
  }
}

class _UnconfiguredCollectionRepository implements CollectionRepository {
  const _UnconfiguredCollectionRepository();

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    throw const CollectUnavailable(
      code: 'collection_repository_not_configured',
    );
  }
}
