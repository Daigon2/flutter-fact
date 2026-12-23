import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/domain/repositories/place_question_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wie ein Versuch bei der KI ausgeht.
enum ModelOutcome { answered, unanswered, failed, unknown, blocked }

/// Ein Server, gegen den der Vertragssatz läuft.
///
/// Der Fake erfüllt ihn sofort. Für den echten (P130e, J3) baut ein zweiter
/// Adapter Konten und Ortsblätter im lokalen Stapel, mit der festen Antwort von
/// `ask-place` statt eines Anbieters.
abstract interface class PlaceQuestionWorld {
  /// Ein neues Konto, liefert seine Kennung.
  Future<String> newAccount();

  /// Eine neue Geschichte, ab Werk mit gültigem Ortsblatt.
  Future<int> newStory({bool hasSheet = true});

  /// [account] hat [factId] gesammelt.
  Future<void> collect(String account, int factId);

  /// Schreibt [account] gekaufte Fragen gut.
  Future<void> giveExtra(String account, int questions);

  /// Der nächste Versuch geht so aus.
  void next(ModelOutcome outcome);

  /// Lässt Zeit vergehen.
  void passTime(Duration time);

  /// Die KI antwortet erst, wenn der [Completer] endet.
  Completer<void> holdModel();

  /// Die nächste Antwort geht auf dem Rückweg verloren.
  void loseNextAnswer();

  /// Was die Versuche bisher gekostet haben: 100 ist der Höchstpreis eines
  /// Versuchs, 25 der tatsächliche. `null`, wenn der Server es nicht verrät.
  int? get spent;

  /// Der Port als [account], `null` als Gast.
  PlaceQuestionRepository user(String? account);
}

/// Der Vertragssatz aus `nv1-kommentare-faelle.md` (G17), Zeile für Zeile aus
/// „Lebenslauf einer Ortsfrage“, und was am Port sonst zu sehen ist.
void placeQuestionContract(
  String name,
  PlaceQuestionWorld Function() create,
) => group('Vertrag, $name', () {
  late PlaceQuestionWorld world;
  late String account;
  late int fact;

  setUp(() async {
    world = create();
    account = await world.newAccount();
    fact = await world.newStory();
    await world.collect(account, fact);
    await world
        .user(account)
        .setConsent(1, given: true, operationId: newOperationId());
  });

  Matcher refused(PlaceQuestionFailureKind kind) => throwsA(
    isA<PlaceQuestionFailure>().having(
      (PlaceQuestionFailure f) => f.kind,
      'kind',
      kind,
    ),
  );

  Future<PlaceQuestionResult> ask(
    String operation, {
    String? by,
    int? about,
    String text = 'Wer hat den Turm gebaut?',
  }) => world
      .user(by ?? account)
      .ask(
        PlaceQuestion(
          factId: about ?? fact,
          text: text,
          languageCode: 'de',
          operationId: operation,
        ),
      );

  Future<int> left() async =>
      (await world.user(account).status(fact)).questionsLeft;

  void expectSpent(int amount) {
    if (world.spent case final int spent) {
      expect(spent, amount);
    }
  }

  test('reserviert: eine Frage und der Höchstpreis sind zurückgelegt, '
      'dieselbe Kennung wartet', () async {
    final Completer<void> model = world.holdModel();
    final String operation = newOperationId();
    final Future<PlaceQuestionResult> running = ask(operation);
    await pumpEventQueue();
    expect(await left(), 4);
    expectSpent(100);
    await expectLater(
      ask(operation),
      refused(PlaceQuestionFailureKind.stillRunning),
    );
    expect(await left(), 4);
    expectSpent(100);
    model.complete();
    expect((await running).answer, isNotNull);
  });

  test('beantwortet: eine Frage weg, der Stand kommt mit', () async {
    final PlaceQuestionResult result = await ask(newOperationId());
    expect(result.answer!.text, isNotEmpty);
    expect(result.answer!.sources, isNotEmpty);
    expect(result.status!.questionsLeft, 4);
    expect(await left(), 4);
    expectSpent(25);
  });

  test('ohne Antwort: Frage zurück, bezahlt ist trotzdem', () async {
    world.next(ModelOutcome.unanswered);
    final PlaceQuestionResult result = await ask(newOperationId());
    expect(result.answer, isNull);
    expect(await left(), 5);
    expectSpent(25);
  });

  test(
    'der Anbieter meldet einen Fehler: Frage zurück, kostet nichts',
    () async {
      world.next(ModelOutcome.failed);
      await expectLater(
        ask(newOperationId()),
        refused(PlaceQuestionFailureKind.upstreamDown),
      );
      expect(await left(), 5);
      expectSpent(0);
    },
  );

  test('Zeitgrenze: Frage zurück, der Höchstpreis bleibt', () async {
    world.next(ModelOutcome.unknown);
    await expectLater(
      ask(newOperationId()),
      refused(PlaceQuestionFailureKind.upstreamDown),
    );
    expect(await left(), 5);
    expectSpent(100);
  });

  test('zwei Minuten ohne Ende: Frage zurück, und ein spätes Ende ändert nur '
      'den Preis', () async {
    final Completer<void> model = world.holdModel();
    final Future<PlaceQuestionResult> running = ask(newOperationId());
    await pumpEventQueue();
    world.passTime(const Duration(minutes: 2));
    expect(await left(), 5);
    expectSpent(100);
    model.complete();
    await running;
    expect(await left(), 5);
    expectSpent(25);
  });

  test(
    'gescheitert, dieselbe Kennung noch einmal: neuer Versuch in der jetzigen '
    'Woche',
    () async {
      final String operation = newOperationId();
      world.next(ModelOutcome.failed);
      await expectLater(
        ask(operation),
        refused(PlaceQuestionFailureKind.upstreamDown),
      );
      world.passTime(const Duration(days: 7));
      expect((await ask(operation)).answer, isNotNull);
      expect(await left(), 4);
    },
  );

  test(
    'verloren und noch einmal geholt: zählt einmal, danach ist Schluss',
    () async {
      final String operation = newOperationId();
      world.loseNextAnswer();
      await expectLater(
        ask(operation),
        refused(PlaceQuestionFailureKind.unclear),
      );
      expect(await left(), 4);
      expect((await ask(operation)).answer, isNotNull);
      expect(await left(), 4);
      expectSpent(50);
      await expectLater(
        ask(operation),
        refused(PlaceQuestionFailureKind.alreadyAnswered),
      );
      expect(await left(), 4);
      expectSpent(50);
    },
  );

  test('eine leere Wiederholung gibt die Frage nicht zurück', () async {
    final String operation = newOperationId();
    await ask(operation);
    world.next(ModelOutcome.unanswered);
    expect((await ask(operation, text: 'Unsinn?')).answer, isNull);
    expect(await left(), 4);
    await expectLater(
      ask(operation),
      refused(PlaceQuestionFailureKind.alreadyAnswered),
    );
  });

  test('scheitert die Wiederholung, bleibt sie offen', () async {
    final String operation = newOperationId();
    await ask(operation);
    world.next(ModelOutcome.failed);
    await expectLater(
      ask(operation),
      refused(PlaceQuestionFailureKind.upstreamDown),
    );
    expect(await left(), 4);
    expect((await ask(operation)).answer, isNotNull);
    expect(await left(), 4);
  });

  test('erst die freien, dann die gekauften, dann keine; montags wieder '
      'fünf', () async {
    await world.giveExtra(account, 1);
    for (int i = 0; i < 5; i++) {
      await ask(newOperationId());
    }
    PlaceQuestionStatus status = await world.user(account).status(fact);
    expect((status.freeLeft, status.extraLeft), (0, 1));
    await ask(newOperationId());
    await expectLater(
      ask(newOperationId()),
      refused(PlaceQuestionFailureKind.noQuestionsLeft),
    );
    world.passTime(const Duration(days: 7));
    status = await world.user(account).status(fact);
    expect((status.freeLeft, status.extraLeft), (5, 0));
  });

  test('elf Versuche in einer Stunde: der elfte wartet, mit Zeit', () async {
    for (int i = 0; i < 10; i++) {
      world.next(ModelOutcome.unanswered);
      await ask(newOperationId());
    }
    await expectLater(
      ask(newOperationId()),
      throwsA(
        isA<PlaceQuestionFailure>()
            .having(
              (PlaceQuestionFailure f) => f.kind,
              'kind',
              PlaceQuestionFailureKind.limitReached,
            )
            .having(
              (PlaceQuestionFailure f) => f.retryAfter,
              'retryAfter',
              isNotNull,
            ),
      ),
    );
  });

  test('ohne Ortsblatt, ohne Sammeln, ohne Einwilligung, ohne Konto', () async {
    final int bare = await world.newStory(hasSheet: false);
    await world.collect(account, bare);
    expect((await world.user(account).status(bare)).isAvailable, isFalse);
    await expectLater(
      ask(newOperationId(), about: bare),
      refused(PlaceQuestionFailureKind.noSheet),
    );
    final String other = await world.newAccount();
    expect((await world.user(other).status(fact)).isCollected, isFalse);
    await expectLater(
      ask(newOperationId(), by: other),
      refused(PlaceQuestionFailureKind.notCollected),
    );
    await world.collect(other, fact);
    expect((await world.user(other).status(fact)).hasConsent, isFalse);
    await expectLater(
      ask(newOperationId(), by: other),
      refused(PlaceQuestionFailureKind.consentRequired),
    );
    final PlaceQuestionStatus guest = await world.user(null).status(fact);
    expect((guest.isAvailable, guest.questionsLeft), (true, 0));
  });

  test('eine fremde Kennung verrät nichts', () async {
    final String operation = newOperationId();
    final PlaceAnswer answer = (await ask(operation)).answer!;
    final String other = await world.newAccount();
    await world.collect(other, fact);
    await world
        .user(other)
        .setConsent(1, given: true, operationId: newOperationId());
    await expectLater(
      ask(operation, by: other),
      refused(PlaceQuestionFailureKind.invalid),
    );
    await expectLater(
      world
          .user(other)
          .report(
            answer,
            AnswerReportReason.untrue,
            operationId: newOperationId(),
          ),
      refused(PlaceQuestionFailureKind.invalid),
    );
  });

  test('widerrufen gilt sofort, eine alte Fassung zählt nicht', () async {
    final PlaceQuestionRepository user = world.user(account);
    await user.setConsent(1, given: false, operationId: newOperationId());
    expect((await user.status(null)).hasConsent, isFalse);
    await expectLater(
      ask(newOperationId()),
      refused(PlaceQuestionFailureKind.consentRequired),
    );
    await expectLater(
      user.setConsent(7, given: true, operationId: newOperationId()),
      refused(PlaceQuestionFailureKind.consentRequired),
    );
  });

  test('melden geht einmal', () async {
    final PlaceAnswer answer = (await ask(newOperationId())).answer!;
    final String operation = newOperationId();
    Future<void> report(String operation) => world
        .user(account)
        .report(answer, AnswerReportReason.untrue, operationId: operation);
    await report(operation);
    // Dieselbe Kennung ist dieselbe Meldung.
    await report(operation);
    await expectLater(
      report(newOperationId()),
      refused(PlaceQuestionFailureKind.alreadyReported),
    );
  });
});
