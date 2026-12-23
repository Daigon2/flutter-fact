import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';

/// Woher ein Damals-Bild kommt (F2).
abstract interface class ThenAndNowRepository {
  /// Das Bild zu [id], `null`, wenn es keines gibt. Wirft, wenn der Server
  /// nicht antwortet.
  Future<ThenAndNow?> of(FactId id);
}

/// Der Stand, solange der Server keine Bilder liefert (D47): keine.
const ThenAndNowRepository noThenAndNow = _NoThenAndNow();

final class _NoThenAndNow implements ThenAndNowRepository {
  const _NoThenAndNow();

  @override
  Future<ThenAndNow?> of(FactId id) async => null;
}
