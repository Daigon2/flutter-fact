import 'dart:io';

import 'package:fact_app/features/progression/domain/level.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('0 XP ist Level 1 bei 0 Prozent', () {
    expect(levelForXp(0), const LevelInfo(level: 1, percent: 0));
  });

  test('genau auf der Schwelle beginnt das nächste Level', () {
    expect(levelForXp(49).level, 1);
    expect(levelForXp(50), const LevelInfo(level: 2, percent: 0));
  });

  test('der Prozentwert rundet wie Math.round in der Quelle', () {
    // Level 2 reicht von 50 bis 120, also 70 XP. 85 XP sind 35/70 = 50 %.
    expect(levelForXp(85).percent, 50);
    // 10 XP in Level 1 (0 bis 50) sind 20 %.
    expect(levelForXp(10).percent, 20);
    // 1/50 = 2 %, 1/70 = 1,43 % wird 1.
    expect(levelForXp(51).percent, 1);
  });

  test('das letzte Level steht bei 100 Prozent, auch weit darüber', () {
    expect(levelForXp(2000), const LevelInfo(level: 10, percent: 100));
    expect(levelForXp(99999), const LevelInfo(level: 10, percent: 100));
  });

  test('ein Sammeln (10 XP) bewegt den Balken in Level 1 um 20 Prozent', () {
    // Die Regel `discover` schreibt 10 XP gut.
    expect(levelForXp(10).percent - levelForXp(0).percent, 20);
  });

  group('Noch N Geschichten bis zum nächsten Level (P35)', () {
    // `screen-map.jsx:5059-5061`:
    // `max(1, ceil((next.xp - lv.xp) / COLLECT_XP))`, `lv.xp` ist dabei die
    // eigene XP-Zahl (`getLevelInfo`, `storage.jsx:400`), nicht die Schwelle.
    test('am Start fünf Geschichten bis Level 2 (50 XP)', () {
      expect(storiesToNextLevel(0), 5);
    });

    test('eine Geschichte vor der Schwelle ist es genau eine', () {
      expect(storiesToNextLevel(40), 1);
      expect(storiesToNextLevel(49), 1, reason: '1 XP fehlt, aufgerundet');
      expect(storiesToNextLevel(41), 1, reason: '9 XP fehlen, aufgerundet');
    });

    test('ein XP mehr als eine volle Geschichte rundet auf zwei', () {
      expect(storiesToNextLevel(39), 2, reason: '11 XP fehlen');
      expect(storiesToNextLevel(30), 2, reason: '20 XP fehlen');
    });

    test('genau auf der Schwelle zählt das nächste Level', () {
      // 50 XP sind Level 2, bis Level 3 (120) fehlen 70 XP.
      expect(storiesToNextLevel(50), 7);
      expect(storiesToNextLevel(1450), 55);
    });

    test('vor dem letzten Level eine, im letzten keine Angabe', () {
      expect(storiesToNextLevel(1999), 1);
      expect(storiesToNextLevel(2000), isNull);
      expect(storiesToNextLevel(99999), isNull);
    });

    test('nie null Geschichten, solange es ein nächstes Level gibt', () {
      for (var xp = 0; xp < levelThresholds.last; xp++) {
        final int? left = storiesToNextLevel(xp);
        expect(left, isNotNull, reason: '$xp XP');
        expect(left, greaterThanOrEqualTo(1), reason: '$xp XP');
        // Mit `left` Geschichten ist das nächste Level erreicht, mit einer
        // weniger noch nicht.
        final int level = levelForXp(xp).level;
        expect(levelForXp(xp + left! * xpPerStory).level, level + 1);
        expect(levelForXp(xp + (left - 1) * xpPerStory).level, level);
      }
    });
  });

  group('Noch N Geschichten bis zu einem beliebigen Level (Dein Weg)', () {
    // `screen-profil.jsx:1226`: `max(0, ceil((lv.xp - xp) / perStory))`.
    test('erreichte Level brauchen keine Geschichte mehr', () {
      expect(storiesUntilLevel(xp: 120, level: 1), 0);
      expect(storiesUntilLevel(xp: 120, level: 3), 0);
    });

    test('offene Level zählen von der eigenen XP-Zahl aus', () {
      expect(storiesUntilLevel(xp: 120, level: 4), 10);
      expect(storiesUntilLevel(xp: 0, level: 10), 200);
      expect(storiesUntilLevel(xp: 1995, level: 10), 1);
    });
  });

  group('Die Level-Tabelle', () {
    test('zehn Level mit den Namen und Symbolen der Quelle', () {
      // `storage.jsx:335-346`.
      expect(levelTiers.map((t) => t.xp).toList(), levelThresholds);
      expect(
        levelTiers.map((t) => t.level).toList(),
        List<int>.generate(10, (i) => i + 1),
      );
      expect(levelTiers.first.nameDe, 'Tagestourist');
      expect(levelTiers.first.nameEn, 'Day Tourist');
      expect(levelTiers.first.icon, '🎒');
      expect(levelTiers[3].nameDe, 'Stadtspürer');
      expect(levelTiers[3].nameEn, 'City Sleuth');
      expect(levelTiers.last.nameDe, 'Legende');
      expect(levelTiers.last.nameEn, 'Legend');
      for (final tier in levelTiers) {
        expect(tier.nameDe, isNotEmpty);
        expect(tier.nameEn, isNotEmpty);
        expect(tier.icon, isNotEmpty);
      }
    });

    test('tierFor liefert das Level zur Nummer', () {
      expect(levelTierFor(1).nameDe, 'Tagestourist');
      expect(levelTierFor(10).nameDe, 'Legende');
    });
  });

  test('xpPerStory ist die XP der zuletzt konfigurierten discover-Regel', () {
    // Wie `collect_coin_amount_contract_test.dart` für die Münzen: ändert
    // jemand die Regel in einer Migration, fällt dieser Test, statt dass
    // die Blase still eine falsche Zahl Geschichten nennt.
    final List<File> migrations =
        Directory('supabase/migrations')
            .listSync()
            .whereType<File>()
            .where((File f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));
    final RegExp call = RegExp(
      r'select\s+private\.configure_discovery_reward_rule\(\s*\d+\s*,\s*(\d+)\s*,',
    );
    int? xp;
    for (final File file in migrations) {
      for (final RegExpMatch match in call.allMatches(
        file.readAsStringSync(),
      )) {
        xp = int.parse(match.group(1)!);
      }
    }
    expect(xp, isNotNull, reason: 'keine discover-Regel in den Migrationen');
    expect(xpPerStory, xp);
  });
}
