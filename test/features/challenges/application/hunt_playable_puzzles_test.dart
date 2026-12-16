import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_playable_puzzles.dart';
import 'package:fact_app/features/challenges/application/hunt_route_generator.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_test/flutter_test.dart';

/// Welche Rätsel in eine neue Jagd kommen (P52, E-136).
void main() {
  final DateTime now = DateTime.utc(2026, 12, 16, 12);

  FactPuzzle puzzle(
    String id, {
    List<String>? languages,
    PuzzleDifficulty difficulty = PuzzleDifficulty.leicht,
  }) => FactPuzzle(
    question: 'Wie viele Löwen?',
    type: 'inschrift',
    id: id,
    difficulty: difficulty,
    languageCodes: languages,
  );

  Fact fact(int id, List<FactPuzzle> puzzles, {String category = 'hist'}) =>
      Fact(
        id: FactId(id),
        content: FactText(title: 'Fakt $id'),
        categoryId: category,
        coordinates: FactCoordinates(
          latitude: 48.137 + id * 0.0035,
          longitude: 11.575,
        ),
        puzzles: puzzles,
      );

  bool worth(
    FactPuzzle candidate, {
    String language = 'de',
    List<PuzzleProgress> progress = const <PuzzleProgress>[],
  }) => isPuzzleWorthAStation(
    candidate,
    languageCode: language,
    progress: <String, PuzzleProgress>{
      for (final PuzzleProgress entry in progress) entry.puzzleId: entry,
    },
    now: now,
  );

  group('ein einzelnes Rätsel', () {
    test('gelöst lohnt nicht, unbekannt schon', () {
      const PuzzleProgress solved = PuzzleProgress(
        puzzleId: 'a',
        isSolved: true,
      );
      expect(worth(puzzle('a'), progress: [solved]), isFalse);
      expect(worth(puzzle('b'), progress: [solved]), isTrue);
    });

    test('gesperrt lohnt nicht, abgelaufen wieder', () {
      PuzzleProgress locked(Duration left) => PuzzleProgress(
        puzzleId: 'a',
        isSolved: false,
        lockedUntilUtc: now.add(left),
      );
      expect(
        worth(puzzle('a'), progress: [locked(const Duration(hours: 1))]),
        isFalse,
      );
      expect(
        worth(puzzle('a'), progress: [locked(const Duration(hours: -1))]),
        isTrue,
      );
    });

    test('nur in einer Sprache, die es gibt', () {
      final FactPuzzle german = puzzle('a', languages: const <String>['de']);
      expect(worth(german), isTrue);
      expect(worth(german, language: 'en'), isFalse);
    });

    test('sagt der Server nichts zur Sprache, bleibt es dabei', () {
      // So antwortet die Datenbank, solange die Migration dort fehlt.
      expect(worth(puzzle('a'), language: 'en'), isTrue);
    });
  });

  group('in der Route', () {
    HuntPlan? route(List<Fact> facts, Set<String> blocked) => generateHuntRoute(
      facts: facts,
      difficulty: PuzzleDifficulty.leicht,
      duration: HuntDuration.thirty,
      seed: 'probe',
      isPlayable: (FactPuzzle candidate) => !blocked.contains(candidate.id),
    );

    test('ein Fakt ohne offenes Rätsel wird keine Station', () {
      final HuntPlan plan = route(
        <Fact>[
          for (int i = 1; i <= 6; i++) fact(i, <FactPuzzle>[puzzle('p$i')]),
        ],
        <String>{'p2', 'p5'},
      )!;
      final List<String?> used = <String?>[
        for (final HuntStop stop in plan.stops) stop.puzzle.id,
      ];
      expect(used, hasLength(greaterThan(1)));
      expect(used, isNot(contains('p2')));
      expect(used, isNot(contains('p5')));
    });

    test('hat ein Fakt noch ein offenes, kommt genau das dran', () {
      final HuntPlan plan = route(
        <Fact>[
          fact(1, <FactPuzzle>[puzzle('a'), puzzle('b')]),
        ],
        <String>{'a'},
      )!;
      expect(plan.stops.single.puzzle.id, 'b');
    });

    test('auch nicht über den Rückfall auf eine andere Stufe', () {
      // Findet der Generator zur Stufe nichts, nimmt er irgendein Rätsel. Ein
      // gelöstes darf auch dann nicht hineinrutschen.
      final HuntPlan plan = route(
        <Fact>[
          fact(1, <FactPuzzle>[
            puzzle('a'),
            puzzle('b', difficulty: PuzzleDifficulty.schwer),
          ]),
        ],
        <String>{'a'},
      )!;
      expect(plan.stops.single.puzzle.id, 'b');
    });

    test('ist alles erledigt, gibt es keine Route', () {
      expect(
        route(
          <Fact>[
            fact(1, <FactPuzzle>[puzzle('a')]),
          ],
          <String>{'a'},
        ),
        isNull,
      );
    });
  });

  group('der Grund, wenn nichts übrig bleibt', () {
    NoHuntReason why(
      List<Fact> facts, {
      Set<FactCategory> categories = const <FactCategory>{},
      String language = 'en',
    }) =>
        whyNoHunt(facts: facts, categories: categories, languageCode: language);

    test('keine Rätsel in der Stadt, auch wenn ein Thema gewählt ist', () {
      final List<Fact> bare = <Fact>[fact(1, const <FactPuzzle>[])];
      expect(why(bare), NoHuntReason.noPuzzles);
      expect(
        why(bare, categories: <FactCategory>{FactCategory.ofId('hist')}),
        NoHuntReason.noPuzzles,
      );
    });

    test('keine zu den Themen', () {
      expect(
        why(
          <Fact>[
            fact(1, <FactPuzzle>[puzzle('a')]),
          ],
          categories: <FactCategory>{FactCategory.ofId('nat')},
        ),
        NoHuntReason.noneForThemes,
      );
    });

    test('keine in der Sprache, sonst liegt es am Konto', () {
      final List<Fact> german = <Fact>[
        fact(1, <FactPuzzle>[
          puzzle('a', languages: const <String>['de']),
        ]),
      ];
      expect(why(german), NoHuntReason.noneInLanguage);
      expect(why(german, language: 'de'), NoHuntReason.allDone);
    });
  });
}
