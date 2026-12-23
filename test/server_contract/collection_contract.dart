import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Sammeln, Merken, Belohnungen, Kiosk, Medaillen und Rangliste.
///
/// Die Tests bauen aufeinander auf: Münzen für den Kiosk und die erste Medaille
/// entstehen so, wie sie in der App entstehen, durch Sammeln.
void collectionContract(World Function() world) {
  late Device ben;
  late Device cleo;
  late List<Fact> facts;

  setUpAll(() async {
    ben = await world().person('ben');
    cleo = await world().person('cleo');
    facts = world().facts;
  });

  test('ein leeres Konto ist leer und kein Fehler', () async {
    final ProgressSnapshot progress = await ben.progress.read(ben.id);
    expect(progress.coinBalance, 0);
    expect(progress.xp, 0);
    expect(await ben.collection.collectedFactIds(ben.id), isEmpty);
    expect(await ben.saved.savedFactIds(ben.id), isEmpty);
    expect((await ben.facts.fetchMyArchivedFacts()).facts, isEmpty);
    expect((await ben.showcase.mine(ben.id)).keys, isEmpty);
    expect((await ben.medals.mine(ben.id)).earnedCount, 0);
    expect((await ben.kiosk.levelRewards(ben.id)).level, 1);
  });

  test('ohne Münzen lehnt der Kiosk ab und nennt das Guthaben', () async {
    final KioskItem item = await _item(ben, 'shirt_forest');
    await expectLater(
      _buy(ben, item),
      throwsA(
        isA<KioskNotEnoughCoins>().having(
          (KioskNotEnoughCoins f) => f.balance,
          'balance',
          0,
        ),
      ),
    );
  });

  test('zu weit weg, zu ungenau, zu alt und unmöglich', () async {
    final Fact fact = facts.first;
    await expectLater(
      ben.collect(fact, metersNorth: 60),
      throwsA(isA<CollectOutOfRange>()),
    );
    await expectLater(
      ben.collect(fact, accuracyMeters: 31),
      throwsA(isA<CollectGpsTooInaccurate>()),
    );
    await expectLater(
      ben.collect(
        fact,
        measuredAtUtc: DateTime.now().toUtc().subtract(
          const Duration(seconds: 40),
        ),
      ),
      throwsA(isA<CollectMeasurementStale>()),
    );
    await expectLater(
      ben.collection.collect(
        CollectAttempt(
          factId: fact.id.value,
          latitude: 91,
          longitude: 9,
          accuracyMeters: 5,
          measuredAtUtc: DateTime.now().toUtc(),
          operationId: newOperationId(),
        ),
      ),
      throwsA(isA<CollectInvalidPosition>()),
    );
    expect(await ben.collection.collectedFactIds(ben.id), isEmpty);
  });

  test('nah genug zählt, dieselbe Kennung und ein zweites Mal nicht', () async {
    final Fact fact = facts.first;
    final String operation = newOperationId();
    final DateTime measured = DateTime.now().toUtc();
    Future<CollectOutcome> send() => ben.collect(
      fact,
      metersNorth: 40,
      measuredAtUtc: measured,
      operationId: operation,
    );

    final CollectOutcome first = await send();
    expect(first.rewarded, isTrue);
    expect(
      <int>[first.creditedCoins, first.creditedXp, first.creditedScore],
      <int>[50, 10, 10],
    );
    expect(first.coinBalance, 50);
    expect(first.confirmedAtUtc.isUtc, isTrue);
    expect(
      first.confirmedAtUtc.difference(DateTime.now().toUtc()).abs(),
      lessThan(const Duration(minutes: 1)),
    );

    final CollectOutcome replay = await send();
    expect(replay.creditedCoins, 50, reason: 'die Quittung, keine Buchung');
    expect(replay.confirmedAtUtc, first.confirmedAtUtc);

    final CollectOutcome again = await ben.collect(fact);
    expect(again.alreadyClaimed, isTrue);
    expect(again.creditedCoins, 0);
    expect((await ben.progress.read(ben.id)).coinBalance, 50);

    await expectLater(
      ben.collect(facts[1], measuredAtUtc: measured, operationId: operation),
      throwsA(isA<CollectOperationConflict>()),
    );
  });

  test('offline Gesammeltes zählt erst vor Ort', () async {
    final Fact fact = facts[1];
    final String operation = newOperationId();
    for (int i = 0; i < 2; i++) {
      await ben.collection.recordOffline(
        factId: fact.id.value,
        operationId: operation,
      );
    }
    expect(await ben.collection.collectedFactIds(ben.id), <int>[
      facts.first.id.value,
      fact.id.value,
    ]);
    expect((await ben.progress.read(ben.id)).coinBalance, 50);

    expect((await ben.collect(fact)).rewarded, isTrue);
    expect((await ben.progress.read(ben.id)).coinBalance, 100);
    await expectLater(
      ben.collection.recordOffline(
        factId: 999999999,
        operationId: newOperationId(),
      ),
      throwsA(isA<CollectFactUnavailable>()),
    );
  });

  test('gemerkte Fakten kommen in der Reihenfolge des Merkens', () async {
    Future<void> save(int factId, {required bool saved}) => ben.saved.setSaved(
      factId: factId,
      saved: saved,
      operationId: newOperationId(),
    );
    final int first = facts[3].id.value;
    final int second = facts[2].id.value;
    await save(first, saved: true);
    await save(second, saved: true);
    await save(second, saved: true);
    expect(await ben.saved.savedFactIds(ben.id), <int>[first, second]);
    await save(first, saved: false);
    expect(await ben.saved.savedFactIds(ben.id), <int>[second]);
    await expectLater(
      save(999999999, saved: true),
      throwsA(isA<SaveFactGone>()),
    );
  });

  test('alle Fakten der Stadt bringen Level, Medaille und Siegel', () async {
    for (final Fact fact in facts.skip(2)) {
      await ben.collect(fact);
    }
    final int xp = facts.length * 10;
    final ProgressSnapshot progress = await ben.progress.read(ben.id);
    final LevelRewards levels = await ben.kiosk.levelRewards(ben.id);
    expect(progress.xp, xp);
    expect(levels.xp, xp);
    expect(levels.level, 2);
    expect(levels.steps, hasLength(10));
    expect(levels.steps[1].paidCoins, 50);
    expect(levels.steps[2].paidCoins, isNull);
    expect(progress.coinBalance, facts.length * 50 + 50);

    final MedalBoard board = await ben.medals.mine(ben.id);
    final MedalProgress collector = board.medals.singleWhere(
      (MedalProgress m) => m.key == 'collector',
    );
    expect(collector.value, facts.length);
    expect(collector.tier, MedalTier.bronze);
    final CityMedalProgress city = board.cities.singleWhere(
      (CityMedalProgress c) => c.slug == World.citySlug,
    );
    expect(city.have, facts.length);
    expect(city.nameIn('en'), isNotEmpty);
  });

  test('Kaufen, Anziehen und Ablegen', () async {
    final KioskItem locked = await _item(ben, 'coat_explorer');
    await expectLater(
      _buy(ben, locked),
      throwsA(
        isA<KioskLevelRequired>().having(
          (KioskLevelRequired f) => f.level,
          'level',
          locked.minLevel,
        ),
      ),
    );
    final KioskItem shirt = await _item(ben, 'shirt_forest');
    await expectLater(
      _buy(ben, shirt, shownPrice: shirt.price + 1),
      throwsA(
        isA<KioskPriceChanged>().having(
          (KioskPriceChanged f) => f.price,
          'price',
          shirt.price,
        ),
      ),
    );
    await expectLater(
      ben.kiosk.equip(
        ben.id,
        slot: shirt.slot,
        itemId: shirt.id,
        expectedVersion: 0,
      ),
      throwsA(isA<KioskRejected>()),
      reason: 'was niemand gekauft hat, zieht niemand an',
    );

    final int before = (await ben.progress.read(ben.id)).coinBalance;
    final KioskPurchase bought = await _buy(ben, shirt);
    expect(bought.itemKey, 'shirt_forest');
    expect(bought.paidCoins, shirt.price);
    expect(bought.coinBalance, before - shirt.price);
    final KioskPurchase twice = await _buy(ben, shirt);
    expect(twice.alreadyOwned, isTrue);
    expect(twice.paidCoins, 0);
    final KioskCatalog catalog = await ben.kiosk.catalog(ben.id);
    expect(catalog.isAccount, isTrue);
    expect(catalog.coinBalance, before - shirt.price);
    expect((await _item(ben, 'shirt_forest')).owned, isTrue);

    final int version = (await ben.kiosk.equipment(ben.id)).version;
    final KioskEquipment worn = await ben.kiosk.equip(
      ben.id,
      slot: shirt.slot,
      itemId: shirt.id,
      expectedVersion: version,
    );
    expect(worn.itemsBySlot, <String, String>{'shirt': 'shirt_forest'});
    expect(worn.ownedKeys, contains('shirt_forest'));
    await expectLater(
      ben.kiosk.equip(
        ben.id,
        slot: shirt.slot,
        itemId: null,
        expectedVersion: version,
      ),
      throwsA(isA<KioskEquipConflict>()),
    );
    final KioskEquipment bare = await ben.kiosk.equip(
      ben.id,
      slot: shirt.slot,
      itemId: null,
      expectedVersion: worn.version,
    );
    expect(bare.itemsBySlot, isEmpty);
  });

  test('eine verdiente Medaille geht in die Vitrine und heraus', () async {
    final int version = (await ben.showcase.mine(ben.id)).version;
    final MedalShowcase shown = await ben.showcase.select(
      ben.id,
      key: 'collector',
      selected: true,
      expectedVersion: version,
    );
    expect(shown.keys, <String>['collector']);
    Matcher refused(String code) => throwsA(
      isA<ShowcaseUnavailable>().having(
        (ShowcaseUnavailable f) => f.code,
        'code',
        code,
      ),
    );
    await expectLater(
      ben.showcase.select(
        ben.id,
        key: 'collector',
        selected: false,
        expectedVersion: version,
      ),
      refused('conflict'),
    );
    await expectLater(
      ben.showcase.select(
        ben.id,
        key: 'globetrotter',
        selected: true,
        expectedVersion: shown.version,
      ),
      refused('not_earned'),
    );
    final RankedPlayer me = (await ben.leaderboard.own(
      ben.id,
      filter: LeaderboardFilter.initial,
    ))!;
    final RankedPlayer card = (await cleo.leaderboard.card(me.handle))!;
    expect(card.username, world().usernameOf('ben'));
    expect(card.medals.single.key, 'collector');
    expect(
      (await ben.showcase.select(
        ben.id,
        key: 'collector',
        selected: false,
        expectedVersion: shown.version,
      )).keys,
      isEmpty,
    );
  });

  test('die Rangliste zeigt den Platz, bis jemand sich ausblendet', () async {
    for (final RankingPeriod period in RankingPeriod.values) {
      for (final bool inCity in <bool>[true, false]) {
        final LeaderboardFilter filter = LeaderboardFilter(
          period: period,
          city: inCity ? world().city.id : null,
        );
        final RankedPlayer? own = await ben.leaderboard.own(
          ben.id,
          filter: filter,
        );
        expect(own!.score, facts.length * 10, reason: '$filter');
        expect(own.username, world().usernameOf('ben'));
        final List<RankedPlayer> top = await ben.leaderboard.top(
          filter: filter,
          limit: 10,
        );
        expect(top.first.rank, 1);
        expect(top.first.score, greaterThanOrEqualTo(own.score));
      }
    }

    final String handle = (await ben.leaderboard.own(
      ben.id,
      filter: LeaderboardFilter.initial,
    ))!.handle;
    expect(await ben.leaderboard.isVisible(ben.id), isTrue);
    expect(await ben.leaderboard.setVisible(ben.id, visible: false), isFalse);
    expect(await ben.leaderboard.isVisible(ben.id), isFalse);
    expect(await cleo.leaderboard.card(handle), isNull);
    expect(await ben.leaderboard.setVisible(ben.id, visible: true), isTrue);
    expect(await cleo.leaderboard.card(handle), isNotNull);
  });

  test('ein zweites Konto sieht nichts vom ersten', () async {
    expect(await cleo.collection.collectedFactIds(ben.id), isEmpty);
    expect(await cleo.saved.savedFactIds(ben.id), isEmpty);
    expect((await cleo.progress.read(ben.id)).coinBalance, 0);
    final List<Map<String, Object?>> profiles = await cleo.client
        .from('profiles')
        .select('id');
    expect(profiles.single['id'], cleo.id);
    expect((await cleo.kiosk.equipment(cleo.id)).ownedKeys, isEmpty);
    expect((await _item(cleo, 'shirt_forest')).owned, isFalse);
    expect((await cleo.medals.mine(cleo.id)).earnedCount, 0);
    expect(await cleo.puzzles.myProgress(), isEmpty);
    await expectLater(
      cleo.kiosk.catalog(ben.id),
      throwsA(isA<KioskAccountChanged>()),
    );
  });
}

Future<KioskItem> _item(Device device, String key) async =>
    (await device.kiosk.catalog(
      device.id,
    )).items.singleWhere((KioskItem item) => item.key == key);

Future<KioskPurchase> _buy(Device device, KioskItem item, {int? shownPrice}) =>
    device.kiosk.buy(
      device.id,
      itemId: item.id,
      shownPrice: shownPrice ?? item.price,
      operationId: newOperationId(),
    );
