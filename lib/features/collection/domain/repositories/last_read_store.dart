import 'package:fact_app/features/collection/domain/entities/last_read.dart';

/// Wo in welchem Konto zuletzt gelesen wurde (P123, E-80), für „Weiterlesen“.
/// `null` als Konto ist der Gast.
abstract interface class LastReadStore {
  /// Der Stand für [account], oder `null`, wenn dort nie gelesen wurde.
  LastRead? read(String? account);

  /// Merkt sich [lastRead].
  Future<void> write(String? account, LastRead lastRead);
}

/// Vergisst beim Beenden alles. Für Tests und als Vorgabe ohne Komposition.
final class InMemoryLastReadStore implements LastReadStore {
  final Map<String?, LastRead> _byAccount = <String?, LastRead>{};

  @override
  LastRead? read(String? account) => _byAccount[account];

  @override
  Future<void> write(String? account, LastRead lastRead) async {
    _byAccount[account] = lastRead;
  }
}
