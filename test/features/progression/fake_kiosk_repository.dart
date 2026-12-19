import 'dart:async';

import 'package:fact_app/features/progression/data/bundled_kiosk_catalog.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';

/// Kiosk und Level-Münzen ohne Netz (P44b).
class FakeKioskRepository implements KioskRepository {
  /// Katalog je Konto; ohne Eintrag der gebündelte mit Kennungen und 1000
  /// Münzen auf Level 1.
  final Map<String, KioskCatalog> catalogs = <String, KioskCatalog>{};

  /// Auswahl je Konto.
  final Map<String, KioskEquipment> equipments = <String, KioskEquipment>{};

  /// Level-Münzen je Konto.
  final Map<String, LevelRewards> rewards = <String, LevelRewards>{};

  /// Alle Aufrufe in Reihenfolge, etwa `catalog:a` oder `buy:a:<op>`.
  final List<String> calls = <String>[];

  /// Die gesendeten Käufe.
  final List<({String itemId, int shownPrice, String operationId})> buys =
      <({String itemId, int shownPrice, String operationId})>[];

  /// Antwort auf den nächsten Kauf; ohne Wert ein gelungener Kauf.
  Object? Function(String itemId, int shownPrice)? onBuy;

  /// Hält Käufe an, solange gesetzt.
  Completer<void>? buyGate;

  /// Lässt Level-Münzen scheitern.
  Object? rewardsError;

  /// Der Standardkatalog eines Kontos.
  static KioskCatalog accountCatalog({int level = 1, int coins = 1000}) =>
      KioskCatalog(
        level: level,
        coinBalance: coins,
        items: <KioskItem>[
          for (final KioskItem item in bundledGuestKioskCatalog.items)
            KioskItem(
              id: 'id-${item.key}',
              key: item.key,
              slot: item.slot,
              price: item.price,
              minLevel: item.minLevel,
            ),
        ],
      );

  @override
  Future<KioskCatalog> catalog(String? account) async {
    calls.add('catalog:$account');
    if (account == null) {
      return bundledGuestKioskCatalog;
    }
    return catalogs[account] ?? accountCatalog();
  }

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) async {
    calls.add('buy:$account');
    buys.add((
      itemId: itemId,
      shownPrice: shownPrice,
      operationId: operationId,
    ));
    await buyGate?.future;
    final Object? answer = onBuy?.call(itemId, shownPrice);
    if (answer is KioskFailure) {
      throw answer;
    }
    final KioskCatalog current = catalogs[account] ?? accountCatalog();
    final KioskItem item = current.items.firstWhere((i) => i.id == itemId);
    final int balance = (current.coinBalance ?? 0) - item.price;
    catalogs[account] = KioskCatalog(
      level: current.level,
      coinBalance: balance,
      items: <KioskItem>[
        for (final KioskItem i in current.items)
          i.id == itemId ? i.copyWith(owned: true) : i,
      ],
    );
    return KioskPurchase(
      itemKey: item.key,
      slot: item.slot,
      alreadyOwned: false,
      paidCoins: item.price,
      coinBalance: balance,
    );
  }

  @override
  Future<KioskEquipment> equipment(String account) async {
    calls.add('equipment:$account');
    return equipments[account] ?? KioskEquipment.none;
  }

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async {
    calls.add('equip:$account:$slot:$itemId');
    final KioskEquipment current = equipments[account] ?? KioskEquipment.none;
    final Map<String, String> next = <String, String>{...current.itemsBySlot};
    if (itemId == null) {
      next.remove(slot);
    } else {
      next[slot] = itemId.replaceFirst('id-', '');
    }
    return equipments[account] = KioskEquipment(
      version: current.version + 1,
      itemsBySlot: next,
      ownedKeys: current.ownedKeys,
    );
  }

  @override
  Future<LevelRewards> levelRewards(String account) async {
    calls.add('rewards:$account');
    final Object? failure = rewardsError;
    if (failure != null) {
      throw failure;
    }
    return rewards[account]!;
  }
}
