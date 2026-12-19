import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kiosk und Level-Münzen in der Domäne (P44b).
void main() {
  const KioskItem coat = KioskItem(
    id: 'c',
    key: 'coat_explorer',
    slot: 'coat',
    price: 2500,
    minLevel: 5,
  );

  group('kioskLevelLockOf', () {
    test('unter dem Mindestlevel gesperrt, ab dem Level frei', () {
      expect(kioskLevelLockOf(coat, level: 4), 5);
      expect(kioskLevelLockOf(coat, level: 5), isNull);
      expect(kioskLevelLockOf(coat, level: 9), isNull);
    });

    test('was schon gehört, ist nie gesperrt', () {
      expect(kioskLevelLockOf(coat.copyWith(owned: true), level: 1), isNull);
    });

    test('ohne Mindestlevel nie gesperrt', () {
      const KioskItem shirt = KioskItem(
        id: 's',
        key: 'shirt_navy',
        slot: 'shirt',
        price: 100,
      );
      expect(kioskLevelLockOf(shirt, level: 1), isNull);
    });
  });

  test('KioskCatalog: Konto erkennt man an Level und Guthaben', () {
    expect(const KioskCatalog(items: <KioskItem>[]).isAccount, isFalse);
    expect(
      const KioskCatalog(
        items: <KioskItem>[],
        level: 1,
        coinBalance: 0,
      ).isAccount,
      isTrue,
    );
  });

  group('levelUpNoticesSince', () {
    LevelRewards rewards(int level, {Set<int> paid = const <int>{}}) =>
        LevelRewards(
          xp: 0,
          level: level,
          steps: <LevelReward>[
            for (int n = 1; n <= 10; n++)
              LevelReward(
                level: n,
                minXp: n * 10,
                coins: n * 50,
                paidCoins: paid.contains(n) ? n * 50 : null,
              ),
          ],
        );

    test('ohne Merkzettel still übernommen', () {
      final LevelUpCheck check = levelUpNoticesSince(
        seen: null,
        rewards: rewards(4, paid: <int>{2, 3, 4}),
      );
      expect(check.notices, isEmpty);
      expect(check.seen, 4);
    });

    test('jedes neue Level einmal, aufsteigend, mit gezahlten Münzen', () {
      final LevelUpCheck check = levelUpNoticesSince(
        seen: 2,
        rewards: rewards(4, paid: <int>{2, 3}),
      );
      expect(check.notices, const <LevelUpNotice>[
        LevelUpNotice(level: 3, coins: 150),
        LevelUpNotice(level: 4, coins: 0),
      ]);
      expect(check.seen, 4);
    });

    test('nichts Neues, nichts gemeldet, Merkzettel bleibt', () {
      final LevelUpCheck check = levelUpNoticesSince(
        seen: 5,
        rewards: rewards(4),
      );
      expect(check.notices, isEmpty);
      expect(check.seen, 5);
    });
  });
}
