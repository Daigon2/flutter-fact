import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';

/// Sammeln auf dem Server.
abstract interface class CollectionRepository {
  /// Schickt [attempt] an den Server.
  ///
  /// Wirft [CollectFailure], nie etwas anderes. Bei [CollectUnavailable] darf
  /// der Aufrufer denselben [attempt] später erneut schicken; der Server
  /// bucht dank der Operationskennung höchstens einmal.
  Future<CollectOutcome> collect(CollectAttempt attempt);

  /// Die Fakten, die [userId] auf dem Server gesammelt hat, in der
  /// Reihenfolge des ersten Eintrags (`first_recorded_at`).
  ///
  /// Wirft [CollectUnavailable], wenn der Server nicht antwortet.
  Future<List<int>> collectedFactIds(String userId);

  /// Trägt [factId] als offline gesammelt nach (`record_offline_collection`),
  /// ohne Münzen, so will es das Schema. Idempotent: ein schon bekannter
  /// Fakt bleibt, wie er ist.
  ///
  /// Wirft [CollectFactUnavailable], wenn der Fakt nicht mehr veröffentlicht
  /// ist, und [CollectUnavailable] ohne Netz.
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  });
}

/// Der Standard, solange `bootstrap()` keinen Adapter einsetzt: jedes
/// Sammeln endet sichtbar in [CollectUnavailable], nie still.
const CollectionRepository unavailableCollectionRepository =
    _UnavailableCollectionRepository();

class _UnavailableCollectionRepository implements CollectionRepository {
  const _UnavailableCollectionRepository();

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    throw const CollectUnavailable(
      code: 'collection_repository_not_configured',
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async {
    throw const CollectUnavailable(
      code: 'collection_repository_not_configured',
    );
  }

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {
    throw const CollectUnavailable(
      code: 'collection_repository_not_configured',
    );
  }
}
