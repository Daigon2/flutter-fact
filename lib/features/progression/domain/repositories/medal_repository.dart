import 'package:fact_app/features/progression/domain/entities/medal_board.dart';

/// Liest die Medaillen des eigenen Kontos (P23).
abstract interface class MedalRepository {
  /// Der Stand von [account]. Wirft [MedalsUnavailable], wenn die Sitzung
  /// inzwischen einem anderen Konto gehört oder die Antwort unlesbar ist.
  Future<MedalBoard> mine(String account);
}

/// Die Medaillen sind gerade nicht zu haben.
final class MedalsUnavailable implements Exception {
  /// Erzeugt den Fehler.
  const MedalsUnavailable(this.code);

  /// Maschinenlesbarer Grund.
  final String code;

  @override
  String toString() => 'MedalsUnavailable($code)';
}

/// Platzhalter, bis die Komposition den echten Adapter einsetzt.
const MedalRepository unavailableMedalRepository =
    _UnavailableMedalRepository();

class _UnavailableMedalRepository implements MedalRepository {
  const _UnavailableMedalRepository();

  @override
  Future<MedalBoard> mine(String account) async =>
      throw const MedalsUnavailable('medal_repository_not_configured');
}
