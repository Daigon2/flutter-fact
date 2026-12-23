import 'dart:io';

import 'package:fact_app/features/puzzles/domain/puzzle_reward_rule.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Lohnregel für den Satz unter „Tipp anzeigen“ (P101, J30, J78).
///
/// Gebucht wird allein auf dem Server. Die Zahlen stehen in der App nur, damit
/// der Satz sie nennen kann, und der Vertragstest hält sie an der Migration
/// fest, wie `collect_coin_amount_contract_test.dart` beim Sammeln.
void main() {
  group('PuzzleRewardRule', () {
    test('ohne Tipp 10, dann 7, 4 und 1, darunter nie', () {
      expect(
        <int>[
          for (int hints = 0; hints <= 5; hints++)
            PuzzleRewardRule.coinsAfter(hints),
        ],
        <int>[10, 7, 4, 1, 1, 1],
      );
    });

    test('drei Tipps senken den Lohn je um den vollen Betrag, der vierte '
        'nicht mehr', () {
      expect(
        <bool>[
          for (int number = 1; number <= 5; number++)
            PuzzleRewardRule.hintLowersReward(number),
        ],
        <bool>[true, true, true, false, false],
      );
    });
  });

  group('Vertrag mit den Migrationen', () {
    /// Der letzte Treffer über alle Migrationen in ihrer Reihenfolge.
    RegExpMatch lastMatch(RegExp pattern) {
      final List<File> migrations =
          Directory('supabase/migrations')
              .listSync()
              .whereType<File>()
              .where((File file) => file.path.endsWith('.sql'))
              .toList()
            ..sort((File a, File b) => a.path.compareTo(b.path));
      RegExpMatch? last;
      for (final File file in migrations) {
        for (final RegExpMatch match in pattern.allMatches(
          file.readAsStringSync(),
        )) {
          last = match;
        }
      }
      expect(last, isNotNull, reason: 'kein Treffer für ${pattern.pattern}');
      return last!;
    }

    test('Ausgangswert ist die zuletzt gesetzte Regel puzzle_solved', () {
      final RegExpMatch rule = lastMatch(
        RegExp(r'select\s+private\.configure_puzzle_reward_rule\(\s*(\d+)\s*,'),
      );
      expect(PuzzleRewardRule.baseCoins, int.parse(rule.group(1)!));
    });

    test('Abzug und Mindestlohn stehen so in puzzle_reward_coins', () {
      final RegExpMatch rule = lastMatch(
        RegExp(
          r'function private\.puzzle_reward_coins\(.*?'
          r'greatest\((\d+)::bigint,\s*p_rule_coins-(\d+)\*',
          dotAll: true,
        ),
      );
      expect(PuzzleRewardRule.minimumCoins, int.parse(rule.group(1)!));
      expect(PuzzleRewardRule.coinsPerHint, int.parse(rule.group(2)!));
    });
  });
}
