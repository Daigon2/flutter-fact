import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';

/// Vitrine je Konto, ohne Netz (P62). Hält sich an den Server: höchstens
/// drei Plätze, ein Stand zählt bei jeder Änderung hoch, und ein veralteter
/// wird abgelehnt.
class FakeShowcaseRepository implements ShowcaseRepository {
  /// Stand je Konto.
  final Map<String, MedalShowcase> byAccount = <String, MedalShowcase>{};

  /// Alle Änderungen als (Schlüssel, gewählt, erwarteter Stand).
  final List<(String, bool, int)> writes = <(String, bool, int)>[];

  /// Lässt jedes Lesen scheitern.
  Object? failRead;

  /// Lässt jedes Schreiben scheitern.
  Object? failWrite;

  @override
  Future<MedalShowcase> mine(String account) async {
    final Object? failure = failRead;
    if (failure != null) {
      throw failure;
    }
    return byAccount[account] ?? MedalShowcase.empty;
  }

  @override
  Future<MedalShowcase> select(
    String account, {
    required String key,
    required bool selected,
    required int expectedVersion,
  }) async {
    writes.add((key, selected, expectedVersion));
    final Object? failure = failWrite;
    if (failure != null) {
      throw failure;
    }
    final MedalShowcase now = byAccount[account] ?? MedalShowcase.empty;
    if (expectedVersion != now.version) {
      throw const ShowcaseUnavailable('conflict');
    }
    final List<String> keys = <String>[
      ...now.keys.where((String k) => k != key),
      if (selected) key,
    ];
    return byAccount[account] = MedalShowcase(
      keys: keys,
      version: now.version + 1,
    );
  }
}
