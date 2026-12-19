import 'package:fact_app/features/progression/domain/medal_showcase.dart';

/// Liest und ändert die Vitrine des eigenen Kontos (P62).
abstract interface class ShowcaseRepository {
  /// Die Vitrine von [account].
  ///
  /// Wirft [ShowcaseUnavailable], wenn die Sitzung inzwischen einem anderen
  /// Konto gehört, der Server ablehnt oder die Antwort unlesbar ist.
  Future<MedalShowcase> mine(String account);

  /// Stellt die Medaille [key] in die Vitrine oder nimmt sie heraus und gibt
  /// den neuen Stand zurück. [expectedVersion] ist der zuletzt gelesene
  /// Stand; hat ein anderes Gerät inzwischen geändert, wirft der Aufruf
  /// [ShowcaseUnavailable] mit `conflict`.
  Future<MedalShowcase> select(
    String account, {
    required String key,
    required bool selected,
    required int expectedVersion,
  });
}

/// Die Vitrine ist gerade nicht zu haben oder nicht zu ändern.
final class ShowcaseUnavailable implements Exception {
  /// Erzeugt den Fehler.
  const ShowcaseUnavailable(this.code);

  /// Maschinenlesbarer Grund.
  final String code;

  @override
  String toString() => 'ShowcaseUnavailable($code)';
}

/// Platzhalter, bis die Komposition den echten Adapter einsetzt.
const ShowcaseRepository unavailableShowcaseRepository =
    _UnavailableShowcaseRepository();

class _UnavailableShowcaseRepository implements ShowcaseRepository {
  const _UnavailableShowcaseRepository();

  @override
  Future<MedalShowcase> mine(String account) async =>
      throw const ShowcaseUnavailable('showcase_repository_not_configured');

  @override
  Future<MedalShowcase> select(
    String account, {
    required String key,
    required bool selected,
    required int expectedVersion,
  }) async =>
      throw const ShowcaseUnavailable('showcase_repository_not_configured');
}
