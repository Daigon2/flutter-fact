import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_kiosk_repository.dart';

class _Progress implements ProgressRepository {
  final Map<String, ProgressSnapshot> byAccount = <String, ProgressSnapshot>{};
  final List<String> reads = <String>[];

  @override
  Future<ProgressSnapshot> read(String userId) async {
    reads.add(userId);
    return byAccount[userId] ?? ProgressSnapshot.zero;
  }
}

/// Kaufen, Anziehen und der Hinweis beim Level-Aufstieg (P44b).
void main() {
  const String a = 'user-a';
  late FakeKioskRepository kiosk;
  late _Progress progress;
  late InMemoryLevelUpSeenStore seen;

  setUp(() {
    kiosk = FakeKioskRepository();
    progress = _Progress()
      ..byAccount[a] = const ProgressSnapshot(
        coinBalance: 1000,
        xp: 60,
        score: 0,
      );
    seen = InMemoryLevelUpSeenStore();
  });

  ProviderContainer scope({String? account = a}) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        kioskRepositoryProvider.overrideWithValue(kiosk),
        progressRepositoryProvider.overrideWithValue(progress),
        progressionAccountProvider.overrideWithValue(account),
        levelUpSeenStoreProvider.overrideWithValue(seen),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<KioskItem> item(ProviderContainer c, String key) async =>
      (await c.read(
        kioskCatalogProvider(a).future,
      )).items.firstWhere((i) => i.key == key);

  group('Kaufen', () {
    test('Guthaben neu gelesen, Katalog neu, Teil angezogen', () async {
      final ProviderContainer c = scope();
      c.listen(kioskCatalogProvider(a), (_, _) {});
      c.listen(kioskEquipmentProvider(a), (_, _) {});
      c.listen(progressProvider(a), (_, _) {});
      await c.read(progressProvider(a).future);
      final KioskItem navy = await item(c, 'shirt_navy');
      // Der Stand des Servers nach dem Kauf.
      progress.byAccount[a] = const ProgressSnapshot(
        coinBalance: 900,
        xp: 60,
        score: 0,
      );

      await c.read(kioskPurchaseProvider(a).notifier).buy(navy);
      await pumpEventQueue();

      final KioskPurchaseState state = c.read(kioskPurchaseProvider(a));
      expect(state.done?.itemKey, 'shirt_navy');
      expect(state.pending, isNull);
      expect(c.read(progressProvider(a)).value?.coinBalance, 900);
      expect(c.read(progressProvider(a)).value?.xp, 60);
      expect((await item(c, 'shirt_navy')).owned, isTrue);
      expect(kiosk.calls, contains('equip:$a:shirt:id-shirt_navy'));
      expect(
        c.read(kioskEquipmentProvider(a)).value?.itemsBySlot['shirt'],
        'shirt_navy',
      );
    });

    test('ohne Antwort bleibt die Operation, der zweite Versuch schickt '
        'dieselbe', () async {
      final ProviderContainer c = scope();
      final KioskItem navy = await item(c, 'shirt_navy');
      kiosk.onBuy = (_, _) => const KioskUnreachable('ClientException');
      final KioskPurchaseNotifier buyer = c.read(
        kioskPurchaseProvider(a).notifier,
      );

      await buyer.buy(navy);
      expect(c.read(kioskPurchaseProvider(a)).pending, isNotNull);
      expect(c.read(kioskPurchaseProvider(a)).failure, isA<KioskUnreachable>());
      buyer.dismiss();
      expect(c.read(kioskPurchaseProvider(a)).pending, isNotNull);

      kiosk.onBuy = null;
      await buyer.buy(navy);

      expect(kiosk.buys, hasLength(2));
      expect(kiosk.buys[1].operationId, kiosk.buys[0].operationId);
      expect(c.read(kioskPurchaseProvider(a)).pending, isNull);
    });

    test('P70: ein wiederholter Kauf nimmt nicht das alte Guthaben der '
        'Quittung', () async {
      // Erster Versuch ohne Antwort, dazwischen gesammelt; der Server
      // antwortet beim zweiten Versuch mit der Quittung des ersten (900),
      // obwohl das Konto inzwischen 1100 hat.
      final _StaleReceipt stale = _StaleReceipt(kiosk);
      final ProviderContainer c = ProviderContainer(
        overrides: [
          kioskRepositoryProvider.overrideWithValue(stale),
          progressRepositoryProvider.overrideWithValue(progress),
          progressionAccountProvider.overrideWithValue(a),
          levelUpSeenStoreProvider.overrideWithValue(seen),
        ],
      );
      addTearDown(c.dispose);
      c.listen(progressProvider(a), (_, _) {});
      await c.read(progressProvider(a).future);
      progress.byAccount[a] = const ProgressSnapshot(
        coinBalance: 1100,
        xp: 80,
        score: 0,
      );

      await c
          .read(kioskPurchaseProvider(a).notifier)
          .buy(await item(c, 'shirt_navy'));
      await pumpEventQueue();

      expect(c.read(kioskPurchaseProvider(a)).done?.coinBalance, 900);
      expect(c.read(progressProvider(a)).value?.coinBalance, 1100);
    });

    test('ein anderes Teil bekommt eine neue Operation', () async {
      final ProviderContainer c = scope();
      kiosk.onBuy = (_, _) => const KioskUnreachable('ClientException');
      final KioskPurchaseNotifier buyer = c.read(
        kioskPurchaseProvider(a).notifier,
      );
      await buyer.buy(await item(c, 'shirt_navy'));
      await buyer.buy(await item(c, 'shirt_forest'));
      expect(kiosk.buys[1].operationId, isNot(kiosk.buys[0].operationId));
    });

    test('40001: nichts offen, Katalog neu, der nächste Kauf mit neuem '
        'Preis und neuer Operation', () async {
      final ProviderContainer c = scope();
      c.listen(kioskCatalogProvider(a), (_, _) {});
      final KioskItem navy = await item(c, 'shirt_navy');
      kiosk.onBuy = (_, int price) =>
          price == 100 ? const KioskPriceChanged(120) : null;
      kiosk.catalogs[a] = KioskCatalog(
        level: 1,
        coinBalance: 1000,
        items: <KioskItem>[
          const KioskItem(
            id: 'id-shirt_navy',
            key: 'shirt_navy',
            slot: 'shirt',
            price: 120,
          ),
        ],
      );
      final KioskPurchaseNotifier buyer = c.read(
        kioskPurchaseProvider(a).notifier,
      );

      await buyer.buy(navy);
      expect(c.read(kioskPurchaseProvider(a)).pending, isNull);
      expect(
        c.read(kioskPurchaseProvider(a)).failure,
        isA<KioskPriceChanged>().having((f) => f.price, 'price', 120),
      );
      final KioskItem fresh = await item(c, 'shirt_navy');
      expect(fresh.price, 120);

      await buyer.buy(fresh);
      expect(kiosk.buys[1].shownPrice, 120);
      expect(kiosk.buys[1].operationId, isNot(kiosk.buys[0].operationId));
      expect(c.read(kioskPurchaseProvider(a)).done, isNotNull);
    });

    test('zu wenig Münzen übernimmt das Guthaben des Servers', () async {
      final ProviderContainer c = scope();
      c.listen(progressProvider(a), (_, _) {});
      await c.read(progressProvider(a).future);
      kiosk.onBuy = (_, _) => const KioskNotEnoughCoins(30);
      await c
          .read(kioskPurchaseProvider(a).notifier)
          .buy(await item(c, 'shirt_gold'));
      expect(c.read(progressProvider(a)).value?.coinBalance, 30);
      expect(c.read(kioskPurchaseProvider(a)).pending, isNull);
    });

    test('Käufe sind je Konto getrennt', () async {
      final ProviderContainer c = scope();
      kiosk.onBuy = (_, _) => const KioskUnreachable('x');
      await c
          .read(kioskPurchaseProvider(a).notifier)
          .buy(await item(c, 'shirt_navy'));
      expect(c.read(kioskPurchaseProvider('user-b')).pending, isNull);
      expect(c.read(kioskPurchaseProvider('user-b')).failure, isNull);
    });
  });

  group('Anziehen mit veraltetem Stand (P115)', () {
    Future<(KioskFailure?, KioskEquipment?, _Versioned)> equipAfter(
      KioskEquipment onServer,
    ) async {
      final _Versioned server = _Versioned(kiosk);
      final ProviderContainer c = ProviderContainer(
        overrides: [kioskRepositoryProvider.overrideWithValue(server)],
      );
      addTearDown(c.dispose);
      c.listen(kioskEquipmentProvider(a), (_, _) {});
      await c.read(kioskEquipmentProvider(a).future);
      server.now = onServer;
      final KioskFailure? failure = await c
          .read(kioskEquipmentProvider(a).notifier)
          .equip('shirt', null);
      return (failure, c.read(kioskEquipmentProvider(a)).value, server);
    }

    test('hat nur die Vitrine den Stand hochgezählt, sitzt das Teil beim '
        'ersten Tipp', () async {
      final (failure, shown, server) = await equipAfter(
        const KioskEquipment(
          version: 4,
          itemsBySlot: <String, String>{'shirt': 'shirt_navy'},
        ),
      );
      expect(failure, isNull);
      expect(shown?.itemsBySlot, isEmpty);
      expect(server.expected, <int>[1, 4]);
    });

    test(
      'hat ein anderes Gerät denselben Platz geändert, gilt dessen Stand',
      () async {
        final (failure, shown, server) = await equipAfter(
          const KioskEquipment(
            version: 2,
            itemsBySlot: <String, String>{'shirt': 'shirt_forest'},
          ),
        );
        expect(failure, isA<KioskEquipConflict>());
        expect(shown?.itemsBySlot, <String, String>{'shirt': 'shirt_forest'});
        expect(server.expected, <int>[1]);
      },
    );

    test('bleibt der Konflikt, wird nicht endlos wiederholt', () async {
      final _ConflictAlways server = _ConflictAlways(kiosk);
      final ProviderContainer c = ProviderContainer(
        overrides: [kioskRepositoryProvider.overrideWithValue(server)],
      );
      addTearDown(c.dispose);
      c.listen(kioskEquipmentProvider(a), (_, _) {});
      await c.read(kioskEquipmentProvider(a).future);
      final KioskFailure? failure = await c
          .read(kioskEquipmentProvider(a).notifier)
          .equip('shirt', null);
      expect(failure, isA<KioskEquipConflict>());
      expect(server.writes, 2);
    });
  });

  test('P70: Besitz bleibt, wenn ein Teil aus dem Katalog verschwindet '
      '(zurück auf Entwurf)', () async {
    // Der Katalog zeigt nur aktive Teile; das gekaufte Sticker-Teil steht
    // dort nicht mehr, im Besitz laut get_my_customization schon.
    kiosk.equipments[a] = const KioskEquipment(
      version: 1,
      itemsBySlot: <String, String>{},
      ownedKeys: <String>{'sticker_old'},
    );
    final ProviderContainer c = scope();
    c.listen(ownedItemKeysProvider, (_, _) {});
    await c.read(kioskCatalogProvider(a).future);
    await c.read(kioskEquipmentProvider(a).future);
    await pumpEventQueue();
    expect(c.read(ownedItemKeysProvider), contains('sticker_old'));
  });

  group('Hinweis beim Level-Aufstieg', () {
    LevelRewards rewards(int level) => LevelRewards(
      xp: 0,
      level: level,
      steps: <LevelReward>[
        for (int n = 1; n <= 10; n++)
          LevelReward(
            level: n,
            minXp: 0,
            coins: n * 50,
            paidCoins: n >= 2 && n <= level ? n * 50 : null,
          ),
      ],
    );

    test('erster Stand still gemerkt, ohne Anfrage', () async {
      final ProviderContainer c = scope();
      c.listen(levelUpNoticeProvider, (_, _) {});
      await c.read(progressProvider(a).future);
      await pumpEventQueue();
      expect(c.read(levelUpNoticeProvider), isEmpty);
      expect(seen.read(a), 2);
      expect(kiosk.calls, isNot(contains('rewards:$a')));
    });

    test('steigt das Level, meldet es mit Münzen und liest das Guthaben '
        'neu', () async {
      await seen.write(a, 2);
      kiosk.rewards[a] = rewards(3);
      final ProviderContainer c = scope();
      c.listen(levelUpNoticeProvider, (_, _) {});
      await c.read(progressProvider(a).future);
      await pumpEventQueue();
      expect(c.read(levelUpNoticeProvider), isEmpty);

      // Ein Fund bringt 130 XP, Level 3.
      c
          .read(progressProvider(a).notifier)
          .applyServerTotals(coinBalance: 1010, xp: 130, score: 0);
      progress.byAccount[a] = const ProgressSnapshot(
        coinBalance: 1110,
        xp: 130,
        score: 0,
      );
      await pumpEventQueue();

      expect(c.read(levelUpNoticeProvider), const <LevelUpNotice>[
        LevelUpNotice(level: 3, coins: 150),
      ]);
      expect(seen.read(a), 3);
      expect(c.read(progressProvider(a)).value?.coinBalance, 1110);

      // Derselbe Stand meldet sich nicht noch einmal.
      c.read(levelUpNoticeProvider.notifier).dismiss();
      c.invalidate(progressProvider(a));
      await pumpEventQueue();
      expect(c.read(levelUpNoticeProvider), isEmpty);
    });

    test('scheitert die Anfrage, bleibt der Merkzettel', () async {
      await seen.write(a, 1);
      kiosk.rewardsError = const KioskUnreachable('x');
      final ProviderContainer c = scope();
      c.listen(levelUpNoticeProvider, (_, _) {});
      await c.read(progressProvider(a).future);
      await pumpEventQueue();
      expect(c.read(levelUpNoticeProvider), isEmpty);
      expect(seen.read(a), 1);
    });

    test('P70: scheitert die Anfrage, liest der Aufstieg das Guthaben '
        'trotzdem neu', () async {
      await seen.write(a, 2);
      kiosk.rewardsError = const KioskUnreachable('x');
      final ProviderContainer c = scope();
      c.listen(levelUpNoticeProvider, (_, _) {});
      await c.read(progressProvider(a).future);
      await pumpEventQueue();

      c
          .read(progressProvider(a).notifier)
          .applyServerTotals(coinBalance: 1010, xp: 130, score: 0);
      progress.byAccount[a] = const ProgressSnapshot(
        coinBalance: 1110,
        xp: 130,
        score: 0,
      );
      await pumpEventQueue();

      expect(seen.read(a), 2);
      expect(c.read(progressProvider(a)).value?.coinBalance, 1110);
    });

    test('P70: ohne Merkzettel liest der Aufstieg das Guthaben trotzdem '
        'neu', () async {
      // Ein Gerätespeicher, der still nicht schreibt, hält „noch nichts
      // gemerkt“ fest.
      final ProviderContainer c = ProviderContainer(
        overrides: [
          kioskRepositoryProvider.overrideWithValue(kiosk),
          progressRepositoryProvider.overrideWithValue(progress),
          progressionAccountProvider.overrideWithValue(a),
          levelUpSeenStoreProvider.overrideWithValue(_ForgetfulStore()),
        ],
      );
      addTearDown(c.dispose);
      c.listen(levelUpNoticeProvider, (_, _) {});
      await c.read(progressProvider(a).future);
      await pumpEventQueue();

      c
          .read(progressProvider(a).notifier)
          .applyServerTotals(coinBalance: 1010, xp: 130, score: 0);
      progress.byAccount[a] = const ProgressSnapshot(
        coinBalance: 1110,
        xp: 130,
        score: 0,
      );
      await pumpEventQueue();

      expect(c.read(progressProvider(a)).value?.coinBalance, 1110);
      expect(c.read(levelUpNoticeProvider), isEmpty);
    });

    test('ein Gast bekommt nichts und fragt nichts', () async {
      final ProviderContainer c = scope(account: null);
      c.listen(levelUpNoticeProvider, (_, _) {});
      await pumpEventQueue();
      expect(c.read(levelUpNoticeProvider), isEmpty);
      expect(kiosk.calls, isEmpty);
    });
  });
}

/// Antwortet beim Kauf wie ein wiederholter Aufruf: mit der Quittung des
/// ersten Versuchs und deren Guthaben.
class _StaleReceipt extends _ConflictAlways {
  _StaleReceipt(super.inner);

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) async => const KioskPurchase(
    itemKey: 'shirt_navy',
    slot: 'shirt',
    alreadyOwned: false,
    paidCoins: 100,
    coinBalance: 900,
  );

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) => _inner.equip(
    account,
    slot: slot,
    itemId: itemId,
    expectedVersion: expectedVersion,
  );
}

/// Ein Gerätespeicher, der nie etwas behält.
class _ForgetfulStore implements LevelUpSeenStore {
  @override
  int? read(String account) => null;

  @override
  Future<void> write(String account, int level) async {}
}

/// Prüft die Fassung wie `set_equipment`.
class _Versioned extends _ConflictAlways {
  _Versioned(super.inner);

  KioskEquipment now = const KioskEquipment(
    version: 1,
    itemsBySlot: <String, String>{'shirt': 'shirt_navy'},
  );
  final List<int> expected = <int>[];

  @override
  Future<KioskEquipment> equipment(String account) async => now;

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async {
    expected.add(expectedVersion);
    if (expectedVersion != now.version) {
      throw const KioskEquipConflict();
    }
    return now = KioskEquipment(
      version: now.version + 1,
      itemsBySlot: <String, String>{...now.itemsBySlot}..remove(slot),
    );
  }
}

class _ConflictAlways implements KioskRepository {
  _ConflictAlways(this._inner);

  final KioskRepository _inner;
  int writes = 0;

  @override
  Future<KioskEquipment> equipment(String account) => _inner.equipment(account);

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async {
    writes++;
    throw const KioskEquipConflict();
  }

  @override
  Future<KioskCatalog> catalog(String? account) => _inner.catalog(account);

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) => _inner.buy(
    account,
    itemId: itemId,
    shownPrice: shownPrice,
    operationId: operationId,
  );

  @override
  Future<LevelRewards> levelRewards(String account) =>
      _inner.levelRewards(account);
}
