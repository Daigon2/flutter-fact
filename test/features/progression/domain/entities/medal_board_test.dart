import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was die Anzeige aus dem Stand des Servers ableitet (P23), nach
/// `progressText` und `progressPct` in `ProfMedalBoard`.
void main() {
  MedalProgress medal(int value, MedalTier? tier) => MedalProgress(
    key: 'collector',
    title: 'Geschichtensammler',
    thresholds: const <int>[10, 50, 200, 750],
    value: value,
    tier: tier,
  );

  group('MedalTier.fromServer', () {
    test('-1 ist noch keine, 0 bis 3 Bronze bis Platin', () {
      expect(MedalTier.fromServer(-1), isNull);
      expect(MedalTier.fromServer(0), MedalTier.bronze);
      expect(MedalTier.fromServer(3), MedalTier.platinum);
    });

    test('alles andere ist ein Vertragsbruch', () {
      expect(() => MedalTier.fromServer(4), throwsRangeError);
      expect(() => MedalTier.fromServer(-2), throwsRangeError);
    });
  });

  group('nextTarget', () {
    test('ohne Stufe die erste Schwelle', () {
      expect(medal(3, null).nextTarget, 10);
    });

    test('mit Bronze die Silber-Schwelle', () {
      expect(medal(12, MedalTier.bronze).nextTarget, 50);
    });

    test('mit Platin keine', () {
      expect(medal(900, MedalTier.platinum).nextTarget, isNull);
    });
  });

  group('progressToNext', () {
    test('misst von der erreichten Schwelle aus', () {
      expect(medal(30, MedalTier.bronze).progressToNext, closeTo(0.5, 1e-9));
    });

    test('ohne Stufe von null aus', () {
      expect(medal(5, null).progressToNext, closeTo(0.5, 1e-9));
    });

    test('bleibt zwischen 0 und 1, auch wenn der Zähler gesunken ist', () {
      expect(medal(4, MedalTier.silver).progressToNext, 0);
      expect(medal(400, MedalTier.silver).progressToNext, 1);
    });

    test('mit Platin voll', () {
      expect(medal(750, MedalTier.platinum).progressToNext, 1);
    });
  });

  test('reached folgt der Stufe des Servers, nicht dem Zähler', () {
    final MedalProgress m = medal(3, MedalTier.silver);
    expect(
      <bool>[for (int i = 0; i < 4; i++) m.reached(i)],
      <bool>[true, true, false, false],
    );
    expect(medal(60, null).reached(0), isFalse);
  });

  group('MedalBoard', () {
    const CityMedalProgress muenchen = CityMedalProgress(
      slug: 'muenchen',
      names: <String, String>{'de': 'München', 'en': 'Munich'},
      have: 12,
      total: 100,
      percent: 12,
      sealed: false,
      tier: MedalTier.bronze,
    );
    const CityMedalProgress koeln = CityMedalProgress(
      slug: 'koeln',
      names: <String, String>{},
      have: 0,
      total: 40,
      percent: 0,
      sealed: false,
    );
    const CityMedalProgress goettingen = CityMedalProgress(
      slug: 'goettingen',
      names: <String, String>{'de': 'Göttingen'},
      have: 10,
      total: 10,
      percent: 100,
      sealed: true,
      tier: MedalTier.platinum,
    );
    final MedalBoard board = MedalBoard(
      medals: <MedalProgress>[medal(12, MedalTier.bronze), medal(0, null)],
      cities: const <CityMedalProgress>[goettingen, muenchen, koeln],
      citySteps: const <int>[10, 25, 50, 80],
    );

    test('zählt verdiente Medaillen, der Stadtkenner gehört dazu (P121)', () {
      expect(board.earnedCount, 3);
      expect(board.shownCount, 4);
    });

    test('trennt angefangene und unberührte Städte', () {
      expect(board.startedCities.map((c) => c.slug), <String>[
        'goettingen',
        'muenchen',
      ]);
      expect(board.untouchedCities.single.slug, 'koeln');
    });

    test('kennt die nächste Stufe einer Stadt', () {
      expect(board.nextCityStep(muenchen), 25);
      expect(board.nextCityStep(koeln), 10);
      expect(board.nextCityStep(goettingen), isNull);
    });

    test(
      'nimmt den Namen in der Sprache, sonst Deutsch, sonst die Kennung',
      () {
        expect(muenchen.nameIn('en'), 'Munich');
        expect(goettingen.nameIn('en'), 'Göttingen');
        expect(koeln.nameIn('en'), 'koeln');
      },
    );
  });
}
