import 'dart:async';

import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';

typedef SentAnswer = ({
  String versionId,
  String languageCode,
  String answer,
  String operationId,
});

typedef SentReveal = ({
  String languageCode,
  int number,
  int shownPrice,
  String operationId,
});

class FakePuzzleRepository implements PuzzleRepository {
  Map<String, List<Puzzle>> puzzles = <String, List<Puzzle>>{};
  Object? loadError;
  final List<(int, String)> loads = <(int, String)>[];

  Future<PuzzleAnswerResult> Function(SentAnswer sent)? onSubmit;
  final List<SentAnswer> answers = <SentAnswer>[];

  List<PuzzleHint> hintList = const <PuzzleHint>[];
  int hintLoads = 0;

  Future<PuzzleHintPurchase> Function(SentReveal sent)? onReveal;
  final List<SentReveal> reveals = <SentReveal>[];

  Future<List<PuzzleProgress>> Function() onProgress = () async =>
      const <PuzzleProgress>[];

  @override
  Future<List<PuzzleProgress>> myProgress() => onProgress();

  @override
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode) async {
    loads.add((factId, languageCode));
    if (loadError case final Object error) {
      throw error;
    }
    return puzzles[languageCode] ?? const <Puzzle>[];
  }

  @override
  Future<PuzzleAnswerResult> submitAnswer({
    required String versionId,
    required String languageCode,
    required String answer,
    required String operationId,
  }) {
    final SentAnswer sent = (
      versionId: versionId,
      languageCode: languageCode,
      answer: answer,
      operationId: operationId,
    );
    answers.add(sent);
    return onSubmit!(sent);
  }

  @override
  Future<List<PuzzleHint>> hints({
    required String versionId,
    required String languageCode,
  }) async {
    hintLoads++;
    return hintList;
  }

  @override
  Future<PuzzleHintPurchase> revealHint({
    required String versionId,
    required String languageCode,
    required int number,
    required int shownPrice,
    required String operationId,
  }) {
    final SentReveal sent = (
      languageCode: languageCode,
      number: number,
      shownPrice: shownPrice,
      operationId: operationId,
    );
    reveals.add(sent);
    return onReveal!(sent);
  }
}

PuzzleAnswerResult right({
  int coins = 10,
  int balance = 10,
  bool already = false,
  String? explanation,
}) => PuzzleAnswerResult(
  correct: true,
  alreadySolved: already,
  creditedCoins: coins,
  coinBalance: balance,
  xp: 20,
  score: 30,
  explanation: explanation,
);

PuzzleAnswerResult wrong({int left = 1, DateTime? lockedUntil}) =>
    PuzzleAnswerResult(
      correct: false,
      alreadySolved: false,
      creditedCoins: 0,
      coinBalance: 0,
      xp: 0,
      score: 0,
      attemptsLeft: left,
      lockedUntilUtc: lockedUntil,
    );
