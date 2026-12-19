import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';

/// Kiosk, Auswahl und Level-Münzen auf dem Server (P44b).
///
/// Alle Methoden mit Konto werfen [KioskAccountChanged], wenn die Sitzung
/// vor oder nach der Anfrage einem anderen Konto gehört (E-100), und sonst
/// eine [KioskFailure].
abstract interface class KioskRepository {
  /// Der Katalog für [account]. Für Gäste (`null`) ohne Level, Guthaben und
  /// Besitz.
  Future<KioskCatalog> catalog(String? account);

  /// Kauft [itemId] zu [shownPrice], dem Preis, den die App gezeigt hat.
  ///
  /// [operationId] bleibt bis zu einer Antwort dieselbe: ein neuer Versuch
  /// nach [KioskUnreachable] bekommt vom Server die Antwort des ersten, statt
  /// ein zweites Mal abzubuchen.
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  });

  /// Was [account] angezogen hat.
  Future<KioskEquipment> equipment(String account);

  /// Zieht [itemId] auf [slot] an, `null` für „Standard“, und gibt den neuen
  /// Stand zurück.
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  });

  /// Level-Münzen von [account].
  Future<LevelRewards> levelRewards(String account);
}

/// Platzhalter, bis die Komposition den echten Adapter einsetzt.
const KioskRepository unavailableKioskRepository =
    _UnavailableKioskRepository();

class _UnavailableKioskRepository implements KioskRepository {
  const _UnavailableKioskRepository();

  static const KioskFailure _failure = KioskUnreachable(
    'kiosk_repository_not_configured',
  );

  @override
  Future<KioskCatalog> catalog(String? account) async => throw _failure;

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) async => throw _failure;

  @override
  Future<KioskEquipment> equipment(String account) async => throw _failure;

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async => throw _failure;

  @override
  Future<LevelRewards> levelRewards(String account) async => throw _failure;
}

/// Merkt je Konto das höchste schon gemeldete Level (P44b).
///
/// Am Gerät, wie der Merkzettel der Medaillen: der Hinweis ist Anzeige, die
/// Münzen zahlt der Server ohnehin nur einmal. Gehört zum Konto und geht
/// beim Abmelden mit (`accountScopedKeys`).
abstract interface class LevelUpSeenStore {
  /// Das höchste gemeldete Level von [account], `null`, wenn noch keins.
  int? read(String account);

  /// Merkt [level] für [account]. Scheitert still.
  Future<void> write(String account, int level);
}

/// Ein Merkzettel nur im Speicher, für Tests und als Vorgabe.
final class InMemoryLevelUpSeenStore implements LevelUpSeenStore {
  /// Erzeugt den Merkzettel.
  InMemoryLevelUpSeenStore([Map<String, int>? initial])
    : _seen = <String, int>{...?initial};

  final Map<String, int> _seen;

  @override
  int? read(String account) => _seen[account];

  @override
  Future<void> write(String account, int level) async {
    _seen[account] = level;
  }
}
