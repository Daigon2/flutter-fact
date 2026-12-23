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
    /// Alle Migrationen hintereinander, in ihrer Reihenfolge.
    final String sql =
        (Directory('supabase/migrations')
                .listSync()
                .whereType<File>()
                .where((File file) => file.path.endsWith('.sql'))
                .toList()
              ..sort((File a, File b) => a.path.compareTo(b.path)))
            .map((File file) => file.readAsStringSync())
            .join('\n');

    /// Der letzte Treffer, also was am Ende gilt.
    RegExpMatch lastMatch(RegExp pattern) {
      final RegExpMatch? last = pattern.allMatches(sql).lastOrNull;
      expect(last, isNotNull, reason: 'kein Treffer für ${pattern.pattern}');
      return last!;
    }

    test('Ausgangswert ist die zuletzt gesetzte Regel puzzle_solved', () {
      final RegExpMatch rule = lastMatch(
        RegExp(r'select\s+private\.configure_puzzle_reward_rule\(\s*(\d+)\s*,'),
      );
      expect(PuzzleRewardRule.baseCoins, int.parse(rule.group(1)!));
    });

    // Seit D32 tragen die Fassungen der Regel Abzug und Mindestlohn selbst. Die
    // erste schreibt sie als Zahlen hin, jede weitere übernimmt sie, und nur
    // `configure_puzzle_hint_reward_rule` ändert sie.
    test('Abzug und Mindestlohn sind die der zuletzt gesetzten Fassung', () {
      final RegExp change = RegExp(
        r'(?:select|perform)\s+private\.configure_puzzle_hint_reward_rule\(',
      );
      final RegExp readable = RegExp(
        '${change.pattern}'
        r'\s*(\d+)\s*,\s*(\d+)\s*,',
      );
      expect(
        readable.allMatches(sql),
        hasLength(change.allMatches(sql).length),
        reason: 'eine Änderung der Regel, die dieser Test nicht lesen kann',
      );
      final RegExpMatch rule = lastMatch(
        change.hasMatch(sql)
            ? readable
            : RegExp(
                r'hint_deduction,minimum_coins\)\s*'
                r"values\('puzzle_solved',[^;]*,(\d+),(\d+)\)",
              ),
      );
      expect(PuzzleRewardRule.coinsPerHint, int.parse(rule.group(1)!));
      expect(PuzzleRewardRule.minimumCoins, int.parse(rule.group(2)!));
    });

    test('gerechnet wird wie in puzzle_reward_coins', () {
      final RegExpMatch function = lastMatch(
        RegExp(
          r'create (?:or replace )?function private\.puzzle_reward_coins\('
          r'(.*?)\).*?\$\$(.*?)\$\$;',
          dotAll: true,
        ),
      );
      expect(
        function.group(1),
        'p_rule_coins bigint,p_hints integer,p_deduction bigint,'
        'p_minimum bigint',
      );
      expect(
        function.group(2)!.replaceAll(RegExp(r'\s+'), ' ').trim(),
        'select case when coalesce(p_rule_coins,0)<=0 then 0::bigint '
        'else greatest(p_minimum,'
        'p_rule_coins-p_deduction*greatest(coalesce(p_hints,0),0)) end',
      );
      // Und der Lohn nimmt die Zahlen aus der Fassung, nicht eigene.
      expect(
        lastMatch(
          RegExp(r'coins:=private\.puzzle_reward_coins\(([^)]*)\)'),
        ).group(1),
        'rule.coins,hints,rule.hint_deduction,rule.minimum_coins',
      );
    });
  });
}
