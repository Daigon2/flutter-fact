import 'dart:async';

import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_puzzle_repository.dart';

const PuzzleSessionKey _anna = (account: 'anna', puzzleId: 'p1');
const PuzzleSessionKey _ben = (account: 'ben', puzzleId: 'p1');

const Puzzle _puzzle = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'de',
  question: 'Welche Hausnummer?',
  type: 'inschrift',
);

/// Was die App nach einem Neustart über gelöste und gesperrte Rätsel weiß
/// (P52, E-134).
void main() {
  final DateTime noon = DateTime.utc(2026, 12, 16, 12);
  final DateTime evening = DateTime.utc(2026, 12, 16, 20);

  PuzzleProgress entry({bool solved = false, DateTime? until}) =>
      PuzzleProgress(puzzleId: 'p1', isSolved: solved, lockedUntilUtc: until);

  group('Zusammenführen', () {
    test('gelöst bleibt gelöst, in beiden Richtungen', () {
      expect(entry(solved: true).mergedWith(entry()).isSolved, isTrue);
      expect(entry().mergedWith(entry(solved: true)).isSolved, isTrue);
    });

    test('die spätere Sperre gilt, in beiden Richtungen', () {
      final PuzzleProgress early = entry(until: noon);
      final PuzzleProgress late = entry(until: evening);
      expect(early.mergedWith(late).lockedUntilUtc, evening);
      expect(late.mergedWith(early).lockedUntilUtc, evening);
      expect(late.mergedWith(entry()).lockedUntilUtc, evening);
      expect(entry().mergedWith(late).lockedUntilUtc, evening);
    });

    test('es gelten die wenigeren Versuche, in beiden Richtungen', () {
      const PuzzleProgress one = PuzzleProgress(
        puzzleId: 'p1',
        isSolved: false,
        attemptsLeft: 1,
      );
      const PuzzleProgress two = PuzzleProgress(
        puzzleId: 'p1',
        isSolved: false,
        attemptsLeft: 2,
      );
      expect(one.mergedWith(two).attemptsLeft, 1);
      expect(two.mergedWith(one).attemptsLeft, 1);
      expect(one.mergedWith(entry()).attemptsLeft, 1);
      expect(entry().mergedWith(one).attemptsLeft, 1);
    });

    test('eine abgelaufene Sperre hält niemanden auf', () {
      expect(entry(until: noon).isDoneAt(evening), isFalse);
      expect(entry(until: evening).isDoneAt(noon), isTrue);
      expect(entry(solved: true).isDoneAt(evening), isTrue);
    });
  });

  group('Laden', () {
    late FakePuzzleRepository repository;
    late ProviderContainer container;
    late String? account;

    setUp(() {
      repository = FakePuzzleRepository();
      account = 'anna';
      container = ProviderContainer(
        overrides: [
          puzzleRepositoryProvider.overrideWithValue(repository),
          progressionAccountProvider.overrideWith((ref) => account),
        ],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
    });

    Future<void> sync() async {
      container.listen(puzzleProgressSyncProvider, (_, _) {});
      await container.read(puzzleProgressSyncProvider.future);
    }

    PuzzleSession session([PuzzleSessionKey key = _anna]) =>
        container.read(puzzleSessionProvider(key));
    PuzzleProgressBook book(String? of) =>
        container.read(puzzleProgressProvider(of));

    test('gelöst steht nach dem Start an der Sitzung', () async {
      repository.onProgress = () async => <PuzzleProgress>[entry(solved: true)];
      await sync();

      expect(session().isSolved, isTrue);
      expect(session().result, isNull, reason: 'keine erfundene Auswertung');
      expect(book('anna').isComplete, isTrue);
    });

    test('eine schon offene Akte erfährt es nachträglich', () async {
      container.listen(puzzleSessionProvider(_anna), (_, _) {});
      expect(session().isSolved, isFalse);

      repository.onProgress = () async => <PuzzleProgress>[
        entry(until: evening),
      ];
      await sync();

      expect(session().isLockedAt(noon), isTrue);
    });

    test('ein Fehlschlag heißt unbekannt und sperrt nichts', () async {
      repository
        ..onProgress = (() async => throw const PuzzleUnavailable())
        ..onSubmit = (_) async => right();
      container.listen(puzzleProgressSyncProvider, (_, _) {});
      await expectLater(
        container.read(puzzleProgressSyncProvider.future),
        throwsA(isA<PuzzleUnavailable>()),
      );

      expect(book('anna').isComplete, isFalse);
      final PuzzleSessionNotifier notifier = container.read(
        puzzleSessionProvider(_anna).notifier,
      )..setDraft('16');
      await notifier.submit(_puzzle);
      expect(session().isSolved, isTrue);
      expect(book('anna').byPuzzleId['p1']!.isSolved, isTrue);
      expect(book('anna').isComplete, isFalse);
    });

    test('eine langsame Liste nimmt nichts zurück', () async {
      final Completer<List<PuzzleProgress>> slow =
          Completer<List<PuzzleProgress>>();
      repository
        ..onProgress = (() => slow.future)
        ..onSubmit = (_) async => right(explanation: 'Seit 1920.');
      container.listen(puzzleProgressSyncProvider, (_, _) {});
      final PuzzleSessionNotifier notifier = container.read(
        puzzleSessionProvider(_anna).notifier,
      )..setDraft('16');
      await notifier.submit(_puzzle);

      slow.complete(<PuzzleProgress>[entry()]);
      await container.read(puzzleProgressSyncProvider.future);

      expect(session().isSolved, isTrue);
      expect(session().result!.explanation, 'Seit 1920.');
      expect(session().wasSolvedBefore, isFalse, reason: 'die Coins bleiben');
    });

    test('nach der Sperre weiß es auch die Schnitzeljagd', () async {
      repository.onSubmit = (_) async => wrong(left: 0, lockedUntil: evening);
      final PuzzleSessionNotifier notifier = container.read(
        puzzleSessionProvider(_anna).notifier,
      )..setDraft('17');
      await notifier.submit(_puzzle);
      expect(book('anna').byPuzzleId['p1']!.isDoneAt(noon), isTrue);
    });

    test('auch wenn der Server sie erst beim Absenden nennt', () async {
      repository.onSubmit = (_) async =>
          throw PuzzleAttemptsExhausted(lockedUntilUtc: evening);
      final PuzzleSessionNotifier notifier = container.read(
        puzzleSessionProvider(_anna).notifier,
      )..setDraft('17');
      await notifier.submit(_puzzle);
      expect(book('anna').byPuzzleId['p1']!.isDoneAt(noon), isTrue);
    });

    test('ein Kontowechsel lädt neu und vermischt nichts (E-100)', () async {
      repository.onProgress = () async => <PuzzleProgress>[entry(solved: true)];
      await sync();

      account = 'ben';
      repository.onProgress = () async => const <PuzzleProgress>[];
      container.invalidate(progressionAccountProvider);
      await container.read(puzzleProgressSyncProvider.future);

      expect(session(_ben).isSolved, isFalse);
      expect(book('ben').isComplete, isTrue);
      expect(session().isSolved, isTrue);
    });

    test('eine Antwort nach dem Wechsel landet nicht beim Neuen', () async {
      final Completer<List<PuzzleProgress>> slow =
          Completer<List<PuzzleProgress>>();
      repository.onProgress = () => slow.future;
      container.listen(puzzleProgressSyncProvider, (_, _) {});
      await pumpEventQueue();

      account = 'ben';
      repository.onProgress = () async => const <PuzzleProgress>[];
      container.invalidate(progressionAccountProvider);
      await container.read(puzzleProgressSyncProvider.future);
      slow.complete(<PuzzleProgress>[entry(solved: true)]);
      await pumpEventQueue();

      expect(book('ben').byPuzzleId, isEmpty);
    });

    test('ein Gast fragt nicht, und es gibt nichts zu wissen', () async {
      account = null;
      int calls = 0;
      repository.onProgress = () async {
        calls++;
        return const <PuzzleProgress>[];
      };
      await sync();
      expect(calls, 0);
      expect(book(null).isComplete, isTrue);
    });
  });
}
