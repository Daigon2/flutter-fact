import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';

/// Die gemerkten Fakten eines Kontos auf dem Server. Wirft nur
/// [SaveFactFailure].
abstract interface class SavedFactsRepository {
  /// Was [userId] gemerkt hat, das Älteste zuerst.
  Future<List<int>> savedFactIds(String userId);

  /// Merkt [factId] für das angemeldete Konto oder nimmt die Merkung zurück.
  ///
  /// Zweimal dasselbe zu verlangen ändert nichts. [operationId] gehört zu genau
  /// einer Absicht.
  Future<void> setSaved({
    required int factId,
    required bool saved,
    required String operationId,
  });
}

/// Der Standard ohne Server: jedes Merken mit Konto scheitert sichtbar.
const SavedFactsRepository unavailableSavedFactsRepository =
    _UnavailableSavedFactsRepository();

class _UnavailableSavedFactsRepository implements SavedFactsRepository {
  const _UnavailableSavedFactsRepository();

  static const SaveFactUnavailable _failure = SaveFactUnavailable(
    code: 'saved_facts_repository_not_configured',
  );

  @override
  Future<List<int>> savedFactIds(String userId) async => throw _failure;

  @override
  Future<void> setSaved({
    required int factId,
    required bool saved,
    required String operationId,
  }) async => throw _failure;
}
