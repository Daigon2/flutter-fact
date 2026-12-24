import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_puzzle_repository.dart';

const Puzzle _puzzle = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'de',
  question: 'Welche Hausnummer?',
  type: 'inschrift',
);

const Puzzle _english = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'en',
  question: 'Which number?',
  type: 'inschrift',
);

const PuzzleSessionKey _anna = (account: 'anna', puzzleId: 'p1');
const PuzzleSessionKey _ben = (account: 'ben', puzzleId: 'p1');

void main() {
  late FakePuzzleRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakePuzzleRepository();
    container = ProviderContainer(
      overrides: [
        puzzleRepositoryProvider.overrideWithValue(repository),
        progressRepositoryProvider.overrideWithValue(const _Progress()),
      ],
    );
    addTearDown(container.dispose);
    for (final String account in <String>['anna', 'ben']) {
      container.listen(progressProvider(account), (_, _) {});
    }
  });

  PuzzleSessionNotifier notifier([PuzzleSessionKey key = _anna]) =>
      container.read(puzzleSessionProvider(key).notifier);
  PuzzleSession session([PuzzleSessionKey key = _anna]) =>
      container.read(puzzleSessionProvider(key));
  int? coins(String account) =>
      container.read(progressProvider(account)).value?.coinBalance;

  Future<void> answer(String text, {Puzzle puzzle = _puzzle}) {
    notifier().setDraft(text);
    return notifier().submit(puzzle);
  }

  group('Auswertung', () {
    test('das Urteil kommt allein vom Server', () async {
      // Zweimal dieselbe Eingabe, zwei Urteile: die App hat nichts, womit sie
      // selbst entscheiden könnte.
      repository.onSubmit = (_) async => wrong();
      await answer('16');
      expect(session().isSolved, isFalse);
      expect(session().result!.attemptsLeft, 1);

      repository.onSubmit = (_) async => right(explanation: 'Seit 1920.');
      await notifier().submit(_puzzle);
      expect(session().isSolved, isTrue);
      expect(session().result!.explanation, 'Seit 1920.');
    });

    test('solange nichts zurück ist, steht kein Urteil da', () async {
      final Completer<PuzzleAnswerResult> pending =
          Completer<PuzzleAnswerResult>();
      repository.onSubmit = (_) => pending.future;
      final Future<void> running = answer('16');

      expect(session().isSubmitting, isTrue);
      expect(session().result, isNull);
      // Es kann Coins geben, also liest solange niemand den Stand (E-680).
      expect(container.read(loadRecoveryProvider).isHolding, isTrue);

      pending.complete(right());
      await running;
      expect(session().isSubmitting, isFalse);
      expect(container.read(loadRecoveryProvider).isHolding, isFalse);
    });

    test('ein zweiter Tipp währenddessen schickt nichts', () async {
      final Completer<PuzzleAnswerResult> pending =
          Completer<PuzzleAnswerResult>();
      repository.onSubmit = (_) => pending.future;
      final Future<void> running = answer('16');
      await notifier().submit(_puzzle);

      expect(repository.answers, hasLength(1));
      pending.complete(right());
      await running;
    });

    test('gelöst ist gelöst, danach geht nichts mehr raus', () async {
      repository.onSubmit = (_) async => right();
      await answer('16');
      await answer('17');
      expect(repository.answers, hasLength(1));
    });

    test('leere Eingabe geht nicht raus', () async {
      await answer('   ');
      expect(repository.answers, isEmpty);
    });

    test(
      'die Coins stammen aus der Antwort, nicht aus einer Rechnung',
      () async {
        await container.read(progressProvider('anna').future);
        expect(coins('anna'), 50);

        repository.onSubmit = (_) async => right(balance: 173);
        await answer('16');

        expect(coins('anna'), 173);
      },
    );
  });

  group('Wiederholen', () {
    test('ohne Antwort des Servers bleibt die Kennung dieselbe', () async {
      repository.onSubmit = (_) async => throw const PuzzleUnavailable();
      await answer('16');
      expect(session().failure, isA<PuzzleUnavailable>());
      expect(session().draft, '16');
      expect(session().result, isNull);

      repository.onSubmit = (_) async => right();
      await notifier().submit(_puzzle);

      expect(repository.answers, hasLength(2));
      expect(
        repository.answers[1].operationId,
        repository.answers[0].operationId,
      );
      expect(session().failure, isNull);
    });

    test('eine andere Eingabe ist ein neuer Versuch', () async {
      repository.onSubmit = (_) async => throw const PuzzleUnavailable();
      await answer('16');
      await answer('17');
      expect(
        repository.answers[1].operationId,
        isNot(repository.answers[0].operationId),
      );
    });

    test('dieselbe Eingabe nach einem echten Urteil auch', () async {
      repository.onSubmit = (_) async => wrong();
      await answer('16');
      await notifier().submit(_puzzle);
      expect(
        repository.answers[1].operationId,
        isNot(repository.answers[0].operationId),
      );
    });

    test('in einer anderen Sprache gilt eine neue Kennung', () async {
      // Dieselbe mit anderem Inhalt lehnt der Server ab.
      repository.onSubmit = (_) async => throw const PuzzleUnavailable();
      await answer('16');
      await notifier().submit(_english);
      expect(
        repository.answers[1].operationId,
        isNot(repository.answers[0].operationId),
      );
    });
  });

  group('Sperre', () {
    final DateTime until = DateTime.utc(2026, 12, 17, 14, 30);

    test('nach dem letzten Fehler bis zur Zeit des Servers', () async {
      repository.onSubmit = (_) async => wrong(left: 0, lockedUntil: until);
      await answer('16');
      expect(
        session().isLockedAt(until.subtract(const Duration(minutes: 1))),
        isTrue,
      );
      expect(
        session().isLockedAt(until.add(const Duration(minutes: 1))),
        isFalse,
      );
    });

    test('auch wenn der Server sie erst beim Absenden nennt', () async {
      repository.onSubmit = (_) async =>
          throw PuzzleAttemptsExhausted(lockedUntilUtc: until);
      await answer('16');
      expect(
        session().isLockedAt(until.subtract(const Duration(hours: 1))),
        isTrue,
      );
    });
  });

  test('eine überholte Fassung lädt die Rätsel neu', () async {
    repository.puzzles['de'] = <Puzzle>[_puzzle];
    const ({int factId, String languageCode}) key = (
      factId: 12,
      languageCode: 'de',
    );
    container.listen(factPuzzlesProvider(key), (_, _) {});
    await container.read(factPuzzlesProvider(key).future);
    repository.onSubmit = (_) async => throw const PuzzleOutdated();
    await answer('16');
    await container.read(factPuzzlesProvider(key).future);

    expect(repository.loads, hasLength(2));
    expect(session().failure, isA<PuzzleOutdated>());
  });

  test('die Sprache gehört zum Ladeschlüssel', () async {
    repository.puzzles = <String, List<Puzzle>>{
      'de': <Puzzle>[_puzzle],
      'en': <Puzzle>[_english],
    };
    for (final String language in <String>['de', 'en']) {
      final List<Puzzle> loaded = await container.read(
        factPuzzlesProvider((factId: 12, languageCode: language)).future,
      );
      expect(loaded.single.languageCode, language);
    }
    expect(repository.loads, <(int, String)>[(12, 'de'), (12, 'en')]);
  });

  group('Konten (E-100)', () {
    test('der Stand des einen zeigt sich nie beim anderen', () async {
      repository.onSubmit = (_) async => right();
      await answer('16');

      expect(session().isSolved, isTrue);
      expect(session(_ben).isSolved, isFalse);
      expect(session(_ben).draft, isEmpty);
    });

    test('eine späte Antwort landet beim Konto, das gefragt hat', () async {
      await container.read(progressProvider('anna').future);
      await container.read(progressProvider('ben').future);
      final Completer<PuzzleAnswerResult> pending =
          Completer<PuzzleAnswerResult>();
      repository.onSubmit = (_) => pending.future;
      final Future<void> running = answer('16');
      // Jetzt meldet sich Ben an, die Antwort trifft erst danach ein.
      expect(session(_ben).isSubmitting, isFalse);
      pending.complete(right(balance: 173));
      await running;

      expect(coins('anna'), 173);
      expect(coins('ben'), 50);
      expect(session(_ben).isSolved, isFalse);
    });

    test('ohne Konto geht nichts an den Server', () async {
      const PuzzleSessionKey guest = (account: null, puzzleId: 'p1');
      notifier(guest).setDraft('16');
      await notifier(guest).submit(_puzzle);
      await notifier(guest).showNextHint(_puzzle);

      expect(repository.answers, isEmpty);
      expect(repository.hintLoads, 0);
      expect(session(guest).failure, isA<PuzzleSignInRequired>());
    });
  });

  group('Tipps', () {
    PuzzleHint closed(int number, {int price = 0}) =>
        PuzzleHint(number: number, price: price, isOpen: false);
    PuzzleHintPurchase bought(SentReveal sent, {int paid = 0}) =>
        PuzzleHintPurchase(
          number: sent.number,
          text: 'Text ${sent.number}',
          paidCoins: paid,
          coinBalance: 42,
        );
    List<String?> texts() => <String?>[
      for (final PuzzleHint hint in session().hints!) hint.text,
    ];

    test(
      'kostenlose kommen mit einem Tippen, einer nach dem anderen',
      () async {
        repository
          ..hintList = <PuzzleHint>[closed(1), closed(2)]
          ..onReveal = (SentReveal sent) async => bought(sent);

        await notifier().showNextHint(_puzzle);
        expect(texts(), <String?>['Text 1', null]);

        await notifier().showNextHint(_puzzle);
        expect(texts(), <String?>['Text 1', 'Text 2']);
        expect(repository.hintLoads, 1);
        expect(coins('anna'), isNot(42), reason: 'nichts bezahlt');
      },
    );

    test('kostet er etwas, steht erst der Preis da', () async {
      await container.read(progressProvider('anna').future);
      repository
        ..hintList = <PuzzleHint>[closed(1, price: 3)]
        ..onReveal = (SentReveal sent) async => bought(sent, paid: 3);

      await notifier().showNextHint(_puzzle);
      expect(repository.reveals, isEmpty);
      expect(session().hints!.single.price, 3);

      await notifier().showNextHint(_puzzle);
      expect(repository.reveals.single.shownPrice, 3);
      expect(coins('anna'), 42);
    });

    group('schon geholt, aber hier noch nicht zu sehen (P121, Fund 18)', () {
      const PuzzleHint opened = PuzzleHint(
        number: 1,
        price: 0,
        isOpen: true,
        text: 'Text 1',
      );

      test('der Knopf zeigt ihn und nimmt nicht gleich den nächsten', () async {
        repository
          ..hintList = <PuzzleHint>[opened, closed(2)]
          ..onReveal = (SentReveal sent) async => bought(sent);

        await notifier().showNextHint(_puzzle);
        expect(texts(), <String?>['Text 1', null]);
        expect(repository.reveals, isEmpty);

        await notifier().showNextHint(_puzzle);
        expect(texts(), <String?>['Text 1', 'Text 2']);
      });

      test('beim Öffnen kommt er von allein, ohne etwas zu holen', () async {
        repository.hintList = <PuzzleHint>[opened, closed(2)];
        await notifier().restoreHints(_puzzle);
        expect(texts(), <String?>['Text 1', null]);
        expect(repository.reveals, isEmpty);
      });

      test('ist noch keiner offen, bleibt alles wie vorher', () async {
        repository.hintList = <PuzzleHint>[closed(1, price: 3)];
        await notifier().restoreHints(_puzzle);
        expect(session().hints, isNull);
      });
    });

    test('ein geänderter Preis kauft nicht, sondern zeigt den neuen', () async {
      repository
        ..hintList = <PuzzleHint>[closed(1, price: 3)]
        ..onReveal = (_) async => throw const PuzzleHintPriceChanged();
      await notifier().showNextHint(_puzzle);
      repository.hintList = <PuzzleHint>[closed(1, price: 5)];
      await notifier().showNextHint(_puzzle);

      expect(repository.reveals, hasLength(1));
      expect(session().hints!.single.price, 5);
      expect(session().hintFailure, isA<PuzzleHintPriceChanged>());
    });

    test('nach einem Funkloch trägt der Kauf dieselbe Kennung', () async {
      repository
        ..hintList = <PuzzleHint>[closed(1)]
        ..onReveal = (_) async => throw const PuzzleUnavailable();
      await notifier().showNextHint(_puzzle);
      await notifier().showNextHint(_puzzle);
      expect(
        repository.reveals[1].operationId,
        repository.reveals[0].operationId,
      );
    });

    test('in der anderen Sprache werden sie neu geholt', () async {
      repository
        ..hintList = <PuzzleHint>[closed(1)]
        ..onReveal = (SentReveal sent) async => bought(sent);
      await notifier().showNextHint(_puzzle);

      expect(session().hintsFor(_english), isNull);
      await notifier().showNextHint(_english);
      expect(repository.hintLoads, 2);
    });
  });
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 50, xp: 1, score: 1);
}
