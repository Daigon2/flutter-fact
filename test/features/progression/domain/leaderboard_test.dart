import 'dart:io';

import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/leaderboard.dart';
import 'package:flutter_test/flutter_test.dart';

RankedPlayer _player(String handle, {int score = 10, int rank = 1}) =>
    RankedPlayer(
      handle: handle,
      username: 'name_$handle',
      score: score,
      rank: rank,
    );

void main() {
  test('scorePerStory ist die zuletzt gesetzte Regel discover', () {
    final String sql =
        (Directory('supabase/migrations')
                .listSync()
                .whereType<File>()
                .where((File file) => file.path.endsWith('.sql'))
                .toList()
              ..sort((File a, File b) => a.path.compareTo(b.path)))
            .map((File file) => file.readAsStringSync())
            .join('\n');
    int last(RegExp pattern) =>
        int.parse(pattern.allMatches(sql).last.group(1)!);

    expect(
      scorePerStory,
      last(
        RegExp(
          r'select\s+private\.configure_discovery_reward_rule\('
          r'\s*\d+\s*,\s*\d+\s*,\s*(\d+)\s*,',
        ),
      ),
    );
    // Der Satz sagt „Rätsel keine“.
    expect(
      last(
        RegExp(
          r'select\s+private\.configure_puzzle_reward_rule\('
          r'\s*\d+\s*,\s*\d+\s*,\s*(\d+)\s*,',
        ),
      ),
      0,
    );
  });

  test('die eigene Zeile wird an der Kennung erkannt, nicht am Platz', () {
    // Zwei auf Platz 1: am Platz oder an den Punkten wären beide „Du“.
    final Leaderboard board = arrangeLeaderboard(
      top: <RankedPlayer>[_player('a'), _player('b')],
      own: _player('b'),
    );

    expect(board.rows.map((r) => r.isOwn), <bool>[false, true]);
    expect(board.ownBelow, isNull);
  });

  test('Gleichstand behält Reihenfolge und Plätze des Servers', () {
    final Leaderboard board = arrangeLeaderboard(
      top: <RankedPlayer>[
        _player('z', score: 30),
        _player('a', score: 30),
        _player('m', rank: 3),
      ],
      own: null,
    );

    expect(board.rows.map((r) => r.player.handle), <String>['z', 'a', 'm']);
    expect(board.rows.map((r) => r.player.rank), <int>[1, 1, 3]);
    expect(board.rows.any((r) => r.isOwn), isFalse);
  });

  test('wer hinter der Liste steht, bekommt seine Zeile darunter', () {
    final RankedPlayer own = _player('ich', rank: 37);
    final Leaderboard board = arrangeLeaderboard(
      top: <RankedPlayer>[_player('a', score: 90)],
      own: own,
    );

    expect(board.ownBelow, same(own));
    expect(board.rows.single.isOwn, isFalse);
  });

  test('auch bei Gleichstand mit der letzten Zeile', () {
    // Die Grenze schneidet mitten im Gleichstand: gleicher Platz, aber nicht
    // in der Liste.
    final RankedPlayer own = _player('ich', rank: 2);
    final Leaderboard board = arrangeLeaderboard(
      top: <RankedPlayer>[_player('a', score: 90), _player('b', rank: 2)],
      own: own,
    );

    expect(board.ownBelow, same(own));
  });

  test('ohne Punkte steht niemand in der Liste, auch man selbst nicht', () {
    final Leaderboard board = arrangeLeaderboard(
      top: <RankedPlayer>[_player('a', score: 0), _player('b', score: 0)],
      own: _player('ich', score: 0),
    );

    expect(board.rows, isEmpty);
    expect(board.ownBelow, isNull);
    expect(board.isEmpty, isTrue);
  });

  test('ein Punkt genügt', () {
    final Leaderboard board = arrangeLeaderboard(
      top: <RankedPlayer>[_player('a', score: 1)],
      own: _player('ich', score: 1),
    );

    expect(board.rows, hasLength(1));
    expect(board.ownBelow, isNotNull);
    expect(board.isEmpty, isFalse);
  });
}
