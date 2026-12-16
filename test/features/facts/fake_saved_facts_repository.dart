import 'package:fact_app/features/facts/domain/repositories/saved_facts_repository.dart';

typedef SentSave = ({int factId, bool saved, String operationId});

/// Ein Server im Speicher. Merkt sich, was ankam.
class FakeSavedFactsRepository implements SavedFactsRepository {
  final Map<String, List<int>> saved = <String, List<int>>{};
  final List<SentSave> sent = <SentSave>[];
  Object? readError;
  Future<List<int>> Function()? onRead;
  Future<void> Function(SentSave sent)? onSet;

  @override
  Future<List<int>> savedFactIds(String userId) async {
    if (readError case final Object error) {
      throw error;
    }
    return onRead == null
        ? List<int>.of(saved[userId] ?? const <int>[])
        : onRead!();
  }

  @override
  Future<void> setSaved({
    required int factId,
    required bool saved,
    required String operationId,
  }) async {
    final SentSave call = (
      factId: factId,
      saved: saved,
      operationId: operationId,
    );
    sent.add(call);
    await onSet?.call(call);
  }
}
