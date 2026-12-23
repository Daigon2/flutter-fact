import 'dart:async';

import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/domain/place_question_text.dart';
import 'package:fact_app/features/place_questions/domain/repositories/place_question_repository.dart';

import 'place_question_contract.dart';

const PlaceQuestionFailure _signIn = PlaceQuestionFailure(
  PlaceQuestionFailureKind.signInRequired,
);

/// Ein Konto auf dem Fake.
class FakeAsker {
  final Set<int> collected = <int>{};
  int consentVersion = 0;
  int extra = 0;
  int packsLeft = 2;
  final Set<String> consentOperations = <String>{};
}

/// Eine Kennung mit ihren Versuchen, Tabelle „Lebenslauf einer Ortsfrage“.
class FakeOperation {
  FakeOperation(this.account, this.factId);

  final String account;
  final int factId;

  /// `reserved`, `answered`, `unanswered`, `failed` oder `repeating`.
  String state = '';
  int attempt = 0;
  bool isRepeated = false;
  bool isExtra = false;
  late DateTime week;
  late DateTime startedAt;
}

/// Datenbank und `ask-place` in einem, mit den Regeln aus
/// `nv1-kommentare-und-guide.md`. Fragt keine KI und rechnet mit [now].
class FakePlaceQuestionServer implements PlaceQuestionWorld {
  /// Mittwoch, 23.12.2026, 13 Uhr in Berlin.
  DateTime now = DateTime.utc(2026, 12, 23, 12);

  int consentVersion = 1;
  bool isPaused = false;
  int freePerWeek = 5;
  final Map<String, FakeAsker> accounts = <String, FakeAsker>{};

  /// Geschichten mit gültigem Ortsblatt.
  final Set<int> sheets = <int>{};

  final Map<String, FakeOperation> operations = <String, FakeOperation>{};

  /// Beginn und Preis je Versuch, wie `place_question_attempts`.
  final Map<(String, int), ({DateTime at, int cost, String account})> attempts =
      <(String, int), ({DateTime at, int cost, String account})>{};

  /// Was das Gerät verlassen hat, in dieser Reihenfolge.
  final List<PlaceQuestion> asked = <PlaceQuestion>[];
  final List<int?> statusCalls = <int?>[];
  final List<(int, bool, String)> consentCalls = <(int, bool, String)>[];
  final List<(PlaceAnswer, AnswerReportReason, String?, String)> reports =
      <(PlaceAnswer, AnswerReportReason, String?, String)>[];

  /// Wie die nächsten Versuche ausgehen, danach [ModelOutcome.answered].
  final List<ModelOutcome> outcomes = <ModelOutcome>[];

  /// Nächste Fehler je Aufruf (`status`, `ask`, `consent`, `report`), bevor er
  /// ankommt.
  final Map<String, List<PlaceQuestionFailure>> failNext =
      <String, List<PlaceQuestionFailure>>{};

  /// So viele Antworten gehen auf dem Rückweg verloren.
  int loseAnswers = 0;

  /// Hält die KI an, bis er endet.
  Completer<void>? gate;

  /// Ob der Server den Stand mitschickt.
  bool sendsStatus = true;

  /// Die Antwort der KI.
  String answerText = 'Der Turm wurde 1488 vollendet.';
  List<AnswerSource> sources = const <AnswerSource>[
    AnswerSource(
      isSheet: true,
      heading: 'Bau des Turms',
      languageCode: 'de',
      name: 'Stadtarchiv',
    ),
  ];

  static const int maxPrice = 100;
  static const int realPrice = 25;

  @override
  int get spent => attempts.values.fold(0, (int sum, a) => sum + a.cost);

  @override
  Future<String> newAccount() async {
    final String id = 'konto${accounts.length + 1}';
    accounts[id] = FakeAsker();
    return id;
  }

  @override
  Future<int> newStory({bool hasSheet = true}) async {
    final int id = 100 + sheets.length + operations.length;
    if (hasSheet) {
      sheets.add(id);
    }
    return id;
  }

  @override
  Future<void> collect(String account, int factId) async =>
      accounts[account]!.collected.add(factId);

  @override
  Future<void> giveExtra(String account, int questions) async =>
      accounts[account]!.extra += questions;

  @override
  void next(ModelOutcome outcome) => outcomes.add(outcome);

  @override
  void passTime(Duration time) => now = now.add(time);

  @override
  Completer<void> holdModel() => gate = Completer<void>();

  @override
  void loseNextAnswer() => loseAnswers++;

  @override
  PlaceQuestionRepository user(String? account) => _User(this, account);

  /// Montag, 0 Uhr in Berlin. Der Fake kennt nur die Winterzeit.
  DateTime _weekOf(DateTime moment) {
    final DateTime local = moment.toUtc().add(const Duration(hours: 1));
    return DateTime.utc(
      local.year,
      local.month,
      local.day - (local.weekday - DateTime.monday),
    ).subtract(const Duration(hours: 1));
  }

  bool _isRunning(FakeOperation operation) =>
      (operation.state == 'reserved' || operation.state == 'repeating') &&
      now.difference(operation.startedAt) < const Duration(minutes: 2);

  /// Ob die Frage gerade als verbraucht zählt.
  bool _counts(FakeOperation operation) =>
      operation.state == 'answered' ||
      operation.state == 'repeating' ||
      operation.state == 'reserved' && _isRunning(operation);

  int _freeLeft(String account) {
    final int used = operations.values
        .where(
          (FakeOperation o) =>
              o.account == account &&
              !o.isExtra &&
              o.week == _weekOf(now) &&
              _counts(o),
        )
        .length;
    return used >= freePerWeek ? 0 : freePerWeek - used;
  }

  int _extraLeft(String account) =>
      accounts[account]!.extra -
      operations.values
          .where(
            (FakeOperation o) =>
                o.account == account && o.isExtra && _counts(o),
          )
          .length;

  PlaceQuestionStatus statusOf(String? account, int? factId) {
    final FakeAsker? asker = accounts[account];
    return PlaceQuestionStatus(
      isAvailable: factId == null || sheets.contains(factId),
      isPaused: isPaused,
      consentVersion: consentVersion,
      hasConsent: asker?.consentVersion == consentVersion,
      isCollected: asker?.collected.contains(factId) ?? false,
      freeLeft: account == null ? 0 : _freeLeft(account),
      extraLeft: account == null ? 0 : _extraLeft(account),
      renewsAt: account == null
          ? null
          : _weekOf(now).add(const Duration(days: 7)),
      packsLeft: asker?.packsLeft ?? 0,
    );
  }

  /// `begin_place_question`, in der Reihenfolge des Plans.
  FakeOperation _begin(String account, PlaceQuestion question) {
    Never refuse(PlaceQuestionFailureKind kind, {Duration? retryAfter}) =>
        throw PlaceQuestionFailure(kind, retryAfter: retryAfter);
    final FakeAsker asker = accounts[account]!;
    if (isPaused) {
      refuse(PlaceQuestionFailureKind.paused);
    }
    if (!sheets.contains(question.factId)) {
      refuse(PlaceQuestionFailureKind.noSheet);
    }
    if (!asker.collected.contains(question.factId)) {
      refuse(PlaceQuestionFailureKind.notCollected);
    }
    if (asker.consentVersion != consentVersion) {
      refuse(PlaceQuestionFailureKind.consentRequired);
    }
    final FakeOperation operation =
        operations[question.operationId] ??
        FakeOperation(account, question.factId);
    if (operation.account != account || operation.factId != question.factId) {
      refuse(PlaceQuestionFailureKind.invalid);
    }
    if (_isRunning(operation)) {
      refuse(PlaceQuestionFailureKind.stillRunning);
    }
    // Eine Wiederholung, die abgelaufen ist, bleibt offen.
    final bool wasAnswered =
        operation.state == 'answered' || operation.state == 'repeating';
    if (wasAnswered && operation.isRepeated) {
      refuse(PlaceQuestionFailureKind.alreadyAnswered);
    }
    final List<DateTime> recent = <DateTime>[
      for (final a in attempts.values)
        if (a.account == account &&
            now.difference(a.at) < const Duration(hours: 1))
          a.at,
    ];
    if (recent.length >= 10) {
      refuse(
        PlaceQuestionFailureKind.limitReached,
        retryAfter: recent.first.add(const Duration(hours: 1)).difference(now),
      );
    }
    if (!wasAnswered) {
      if (_freeLeft(account) == 0 && _extraLeft(account) == 0) {
        refuse(PlaceQuestionFailureKind.noQuestionsLeft);
      }
      operation
        ..isExtra = _freeLeft(account) == 0
        ..week = _weekOf(now);
    }
    operation
      ..state = wasAnswered ? 'repeating' : 'reserved'
      ..startedAt = now
      ..attempt += 1;
    operations[question.operationId] = operation;
    attempts[(question.operationId, operation.attempt)] = (
      at: now,
      cost: maxPrice,
      account: account,
    );
    return operation;
  }

  /// `finish_place_question`.
  void _finish(String id, int attempt, ModelOutcome outcome) {
    final FakeOperation operation = operations[id]!;
    final (:DateTime at, cost: _, :String account) = attempts[(id, attempt)]!;
    attempts[(id, attempt)] = (
      at: at,
      account: account,
      cost: switch (outcome) {
        ModelOutcome.answered || ModelOutcome.unanswered => realPrice,
        ModelOutcome.failed || ModelOutcome.blocked => 0,
        ModelOutcome.unknown => maxPrice,
      },
    );
    if (operation.attempt != attempt || !_isRunning(operation)) {
      return;
    }
    final bool isRepeating = operation.state == 'repeating';
    switch (outcome) {
      case ModelOutcome.answered || ModelOutcome.unanswered when isRepeating:
        operation
          ..state = 'answered'
          ..isRepeated = true;
      case _ when isRepeating:
        operation.state = 'answered';
      case ModelOutcome.answered:
        operation.state = 'answered';
      case ModelOutcome.unanswered:
        operation.state = 'unanswered';
      case _:
        operation.state = 'failed';
    }
    if (outcome == ModelOutcome.blocked) {
      isPaused = true;
    }
  }
}

class _User implements PlaceQuestionRepository {
  _User(this.server, this.account);

  final FakePlaceQuestionServer server;
  final String? account;

  /// Ein Aufruf dauert mindestens einen Umlauf.
  Future<void> _arrive(String call) async {
    await Future<void>.value();
    final List<PlaceQuestionFailure>? failures = server.failNext[call];
    if (failures != null && failures.isNotEmpty) {
      throw failures.removeAt(0);
    }
  }

  @override
  Future<PlaceQuestionStatus> status(int? factId) async {
    server.statusCalls.add(factId);
    await _arrive('status');
    return server.statusOf(account, factId);
  }

  @override
  Future<PlaceQuestionResult> ask(PlaceQuestion question) async {
    server.asked.add(question);
    await _arrive('ask');
    if (!canAskPlaceQuestion(question.text)) {
      throw const PlaceQuestionFailure(PlaceQuestionFailureKind.invalid);
    }
    final String? account = this.account;
    if (account == null || !server.accounts.containsKey(account)) {
      throw _signIn;
    }
    final int attempt = server._begin(account, question).attempt;
    final ModelOutcome outcome = server.outcomes.isEmpty
        ? ModelOutcome.answered
        : server.outcomes.removeAt(0);
    await server.gate?.future;
    server._finish(question.operationId, attempt, outcome);
    if (server.loseAnswers > 0) {
      server.loseAnswers--;
      throw const PlaceQuestionFailure(PlaceQuestionFailureKind.unclear);
    }
    final PlaceQuestionStatus? status = server.sendsStatus
        ? server.statusOf(account, question.factId)
        : null;
    return switch (outcome) {
      ModelOutcome.answered => PlaceQuestionResult(
        status: status,
        answer: PlaceAnswer(
          factId: question.factId,
          questionId: question.operationId,
          question: question.text,
          text: server.answerText,
          languageCode: question.languageCode,
          sources: server.sources,
        ),
      ),
      ModelOutcome.unanswered => PlaceQuestionResult(status: status),
      ModelOutcome.blocked => throw const PlaceQuestionFailure(
        PlaceQuestionFailureKind.paused,
      ),
      ModelOutcome.failed || ModelOutcome.unknown =>
        throw const PlaceQuestionFailure(PlaceQuestionFailureKind.upstreamDown),
    };
  }

  @override
  Future<void> setConsent(
    int version, {
    required bool given,
    required String operationId,
  }) async {
    server.consentCalls.add((version, given, operationId));
    await _arrive('consent');
    final FakeAsker? asker = server.accounts[account];
    if (asker == null) {
      throw _signIn;
    }
    if (given && version != server.consentVersion) {
      throw const PlaceQuestionFailure(
        PlaceQuestionFailureKind.consentRequired,
      );
    }
    asker.consentVersion = given ? version : 0;
  }

  @override
  Future<void> report(
    PlaceAnswer answer,
    AnswerReportReason reason, {
    required String operationId,
    String? details,
  }) async {
    await _arrive('report');
    final FakeOperation? operation = server.operations[answer.questionId];
    if (operation == null ||
        operation.account != account ||
        operation.state != 'answered') {
      throw const PlaceQuestionFailure(PlaceQuestionFailureKind.invalid);
    }
    final Iterable<String> earlier = server.reports
        .where((r) => r.$1.questionId == answer.questionId)
        .map((r) => r.$4);
    if (earlier.contains(operationId)) {
      return;
    }
    if (earlier.isNotEmpty) {
      throw const PlaceQuestionFailure(
        PlaceQuestionFailureKind.alreadyReported,
      );
    }
    server.reports.add((answer, reason, details, operationId));
  }
}
