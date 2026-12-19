import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/medal_rank_up.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vitrine, Rahmen, Siegel und Aufstiegs-Hinweis (P62), nach
/// `ProfShowcase`, `factBestMedalTier` und dem Effekt in `app.jsx:274-294`.
void main() {
  MedalProgress medal(String key, MedalTier? tier) => MedalProgress(
    key: key,
    title: key,
    thresholds: const <int>[10, 50, 200, 750],
    value: 0,
    tier: tier,
  );
  CityMedalProgress city(String slug, MedalTier? tier, {bool sealed = false}) =>
      CityMedalProgress(
        slug: slug,
        names: const <String, String>{},
        have: 1,
        total: 10,
        percent: 10,
        sealed: sealed,
        tier: tier,
      );
  MedalBoard board(
    List<MedalProgress> medals, [
    List<CityMedalProgress> cities = const <CityMedalProgress>[],
  ]) => MedalBoard(
    medals: medals,
    cities: cities,
    citySteps: const <int>[10, 25, 50, 80],
  );

  group('Rahmen und Siegel', () {
    test('die beste Stufe zählt Medaillen und Städte', () {
      expect(board(<MedalProgress>[medal('a', null)]).bestTier, isNull);
      expect(
        board(
          <MedalProgress>[medal('a', MedalTier.silver)],
          <CityMedalProgress>[city('x', MedalTier.gold)],
        ).bestTier,
        MedalTier.gold,
      );
      expect(
        board(
          <MedalProgress>[medal('a', MedalTier.platinum)],
          <CityMedalProgress>[city('x', MedalTier.bronze)],
        ).bestTier,
        MedalTier.platinum,
      );
    });

    test('versiegelt sind nur Städte mit Siegel', () {
      final MedalBoard b = board(const <MedalProgress>[], <CityMedalProgress>[
        city('x', MedalTier.platinum, sealed: true),
        city('y', MedalTier.gold),
      ]);
      expect(b.sealedCitySlugs, <String>{'x'});
      expect(board(const <MedalProgress>[]).sealedCitySlugs, isEmpty);
    });
  });

  group('Vitrine', () {
    const MedalShowcase two = MedalShowcase(
      keys: <String>['a', 'b'],
      version: 4,
    );

    test('drei Plätze, danach voll', () {
      expect(MedalShowcase.slots, 3);
      expect(two.isFull, isFalse);
      expect(two.canAdd('c'), isTrue);
      expect(two.canAdd('a'), isFalse);
      const MedalShowcase three = MedalShowcase(
        keys: <String>['a', 'b', 'c'],
        version: 5,
      );
      expect(three.isFull, isTrue);
      expect(three.canAdd('d'), isFalse);
      expect(three.contains('c'), isTrue);
    });

    test('zeigt nur verdiente Medaillen der Übersicht, in Platzfolge', () {
      final MedalBoard b = board(<MedalProgress>[
        medal('a', MedalTier.bronze),
        medal('b', null),
        medal('c', MedalTier.gold),
      ]);
      const MedalShowcase chosen = MedalShowcase(
        keys: <String>['c', 'b', 'gone', 'a'],
        version: 1,
      );
      expect(chosen.shownFrom(b).map((MedalProgress m) => m.key), <String>[
        'c',
        'a',
      ]);
    });
  });

  group('Aufstiegs-Hinweis', () {
    test('ohne Merkzettel wird still übernommen', () {
      final MedalRankUpCheck check = checkMedalRankUps(
        seen: null,
        board: board(
          <MedalProgress>[medal('a', MedalTier.gold), medal('b', null)],
          <CityMedalProgress>[city('x', MedalTier.bronze)],
        ),
      );
      expect(check.rankUps, isEmpty);
      expect(check.marks, <String, int>{'medal:a': 2, 'city:x': 0});
    });

    test('eine neue Stufe meldet sich genau einmal', () {
      final MedalBoard b = board(<MedalProgress>[medal('a', MedalTier.silver)]);
      final MedalRankUpCheck first = checkMedalRankUps(
        seen: const <String, int>{'medal:a': 0},
        board: b,
      );
      expect(first.rankUps, const <MedalRankUp>[
        MedalRankUp(
          kind: MedalRankUpKind.medal,
          key: 'a',
          tier: MedalTier.silver,
        ),
      ]);
      expect(first.marks, <String, int>{'medal:a': 1});
      final MedalRankUpCheck again = checkMedalRankUps(
        seen: first.marks,
        board: b,
      );
      expect(again.rankUps, isEmpty);
    });

    test('jede Medaille meldet sich, nicht nur die letzte', () {
      final MedalRankUpCheck check = checkMedalRankUps(
        seen: const <String, int>{},
        board: board(
          <MedalProgress>[medal('a', MedalTier.bronze), medal('b', null)],
          <CityMedalProgress>[city('x', MedalTier.silver)],
        ),
      );
      expect(check.rankUps, const <MedalRankUp>[
        MedalRankUp(
          kind: MedalRankUpKind.medal,
          key: 'a',
          tier: MedalTier.bronze,
        ),
        MedalRankUp(
          kind: MedalRankUpKind.city,
          key: 'x',
          tier: MedalTier.silver,
        ),
      ]);
    });

    test('zwei Stufen auf einmal melden die höhere', () {
      final MedalRankUpCheck check = checkMedalRankUps(
        seen: const <String, int>{},
        board: board(<MedalProgress>[medal('a', MedalTier.gold)]),
      );
      expect(check.rankUps.single.tier, MedalTier.gold);
    });

    test('eine gesunkene Stufe meldet sich beim Wiederkommen nicht', () {
      final MedalRankUpCheck check = checkMedalRankUps(
        seen: const <String, int>{'medal:a': 2, 'medal:gone': 1},
        board: board(<MedalProgress>[medal('a', MedalTier.silver)]),
      );
      expect(check.rankUps, isEmpty);
      expect(check.marks, <String, int>{'medal:a': 2, 'medal:gone': 1});
    });
  });
}
