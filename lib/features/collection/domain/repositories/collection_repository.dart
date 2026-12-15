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
}
