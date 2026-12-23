import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/place_questions/application/place_question_consent.dart';
import 'package:fact_app/features/place_questions/application/place_question_desk.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_status.dart';
import 'package:fact_app/features/place_questions/data/key_value_place_question_store.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/domain/place_question_store.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_place_question_server.dart';
import '../place_question_contract.dart';

const String ask = 'Wer hat den Turm gebaut?';

class _Account extends Notifier<String?> {
  @override
  String? build() => null;

  void become(String? account) => state = account;
}

class _Syncing extends Notifier<bool> {
  @override
  bool build() => false;

  void turn({required bool isOn}) => state = isOn;
}

/// Ein Speicher, in den nichts mehr passt.
class _FullDevice implements KeyValueStore {
  @override
  bool? readBool(String key) => null;

  @override
  String? readString(String key) => null;

  @override
  Future<void> writeBool(String key, bool value) async {}

  @override
  Future<void> writeString(String key, String value) async {}

  @override
  Future<void> remove(String key) async {}
}

class _Device {
  _Device(this.server, {KeyValueStore? store})
    : store = store ?? InMemoryKeyValueStore() {
    start();
  }

  final FakePlaceQuestionServer server;
  final KeyValueStore store;
  late ProviderContainer container;
  int _ids = 0;

  static final _account = NotifierProvider<_Account, String?>(_Account.new);
  static final _syncing = NotifierProvider<_Syncing, bool>(_Syncing.new);

  /// Die App startet, wie nach einem Abbruch: nur [store] bleibt.
  void start() {
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        placeQuestionAccountProvider.overrideWith((ref) => ref.watch(_account)),
        placeQuestionRepositoryProvider.overrideWith(
          (ref) => server.user(ref.watch(_account)),
        ),
        placeQuestionStoreProvider.overrideWithValue(
          KeyValuePlaceQuestionStore(store),
        ),
        placeQuestionCollectionSyncingProvider.overrideWith(
          (ref) => ref.watch(_syncing),
        ),
        placeQuestionClockProvider.overrideWithValue(() => server.now),
        placeQuestionOperationIdProvider.overrideWithValue(
          () => 'kennung${_ids++}',
        ),
      ],
    );
  }

  void become(String? account) =>
      container.read(_account.notifier).become(account);

  void sync({required bool isOn}) =>
      container.read(_syncing.notifier).turn(isOn: isOn);

  String? get account => container.read(_account);

  /// Hält die Seite zu [factId] offen, bis der Rückgabewert läuft.
  void Function() open(int factId) =>
      container.listen(desk(factId), (_, _) {}).close;

  NotifierProvider<PlaceQuestionDeskNotifier, PlaceQuestionDesk> desk(
    int factId,
  ) => placeQuestionDeskProvider((account: account, factId: factId));

  PlaceQuestionDeskNotifier act(int factId) =>
      container.read(desk(factId).notifier);

  PlaceQuestionDesk see(int factId) => container.read(desk(factId));

  PlaceQuestionStatusView status(int? factId) => container.read(
    placeQuestionStatusProvider((account: account, factId: factId)),
  );
}

void main() {
  late FakePlaceQuestionServer server;
  late _Device device;
  late String anna;
  late int fact;

  /// Anna hat gesammelt und zugestimmt, die Seite ist offen.
  setUp(() async {
    server = FakePlaceQuestionServer();
    device = _Device(server);
    addTearDown(() => device.container.dispose());
    anna = await server.newAccount();
    fact = await server.newStory();
    await server.collect(anna, fact);
    server.accounts[anna]!.consentVersion = 1;
    device.become(anna);
  });

  Future<void> open() async {
    device.open(fact);
    await pumpEventQueue();
  }

  Future<void> sendText([String text = ask]) async {
    await device.act(fact).write(text);
    await device.act(fact).send();
  }

  PlaceQuestionFailureKind? failure() => device.see(fact).failure?.kind;

  group('fragen', () {
    test('die Antwort steht da, das Feld ist leer, der Stand kommt aus der '
        'Antwort (G7)', () async {
      server.freePerWeek = 1;
      await server.giveExtra(anna, 2);
      await open();
      expect(device.status(fact).status!.questionsLeft, 3);
      final int loads = server.statusCalls.length;
      await sendText();
      final PlaceQuestionDesk desk = device.see(fact);
      expect(desk.answer!.text, server.answerText);
      expect(desk.answer!.question, ask);
      expect(desk.isNewAnswer, isTrue);
      expect((desk.text, desk.sent), ('', null));
      expect(device.status(fact).status!.questionsLeft, 2);
      expect(server.statusCalls, hasLength(loads));
    });

    test('kommt kein Stand mit, lädt die App ihn', () async {
      server.sendsStatus = false;
      await open();
      await sendText();
      await pumpEventQueue();
      expect(device.status(fact).status!.questionsLeft, 4);
    });

    test('zweimal getippt ist einmal gefragt', () async {
      await open();
      await device.act(fact).write(ask);
      await Future.wait(<Future<void>>[
        device.act(fact).send(),
        device.act(fact).send(),
      ]);
      expect(server.asked, hasLength(1));
    });

    test('zu kurz und zu lang bleibt am Gerät (G6)', () async {
      await open();
      await sendText('ab');
      await sendText('ä' * 301);
      expect(server.asked, isEmpty);
      await sendText('ä' * 300);
      expect(server.asked, hasLength(1));
    });

    test('hinaus geht der aufgeräumte Text in der Sprache der App', () async {
      await open();
      await sendText('  Wie\u200b hoch\n ist er? ');
      expect(server.asked.single.text, 'Wie hoch ist er?');
      expect(server.asked.single.languageCode, 'de');
    });

    test('nichts gefunden: der Text bleibt, nichts ist gezählt', () async {
      server.next(ModelOutcome.unanswered);
      await open();
      await sendText();
      final PlaceQuestionDesk desk = device.see(fact);
      expect(desk.hasFoundNothing, isTrue);
      expect((desk.text, desk.sent, desk.answer), (ask, null, null));
      expect(device.status(fact).status!.questionsLeft, 5);
      // Weiterschreiben räumt den Satz weg.
      await device.act(fact).write('$ask!');
      expect(device.see(fact).hasFoundNothing, isFalse);
    });

    test('die Rückfrage nimmt genau das Paar davor mit (G16)', () async {
      await open();
      await sendText();
      expect(server.asked.single.previous, isNull);
      server.answerText = 'Mit Ziegeln.';
      await sendText('Und womit?');
      expect(server.asked.last.previous, (
        question: ask,
        answer: 'Der Turm wurde 1488 vollendet.',
      ));
      expect(server.asked.last.operationId, isNot(server.asked[0].operationId));
      await sendText('Und wann?');
      expect(server.asked.last.previous, (
        question: 'Und womit?',
        answer: 'Mit Ziegeln.',
      ));
    });
  });

  group('Einwilligung', () {
    setUp(() => server.accounts[anna]!.consentVersion = 0);

    test('erst nach der Zustimmung geht die Frage hinaus, genau einmal '
        '(G3)', () async {
      await open();
      await sendText();
      expect(device.see(fact).asksConsent, isTrue);
      expect(server.asked, isEmpty);
      device.act(fact).declineConsent();
      expect(device.see(fact).asksConsent, isFalse);
      expect(device.see(fact).text, ask);
      await device.act(fact).send();
      expect(device.see(fact).asksConsent, isTrue);
      expect(server.asked, isEmpty);
      await Future.wait(<Future<void>>[
        device.act(fact).agree(),
        device.act(fact).agree(),
      ]);
      await pumpEventQueue();
      expect(server.asked, hasLength(1));
      expect(server.consentCalls.map((c) => (c.$1, c.$2)), <(int, bool)>[
        (1, true),
      ]);
      expect(device.see(fact).answer, isNotNull);
      expect(device.see(fact).asksConsent, isFalse);
    });

    test('ohne Netz bleibt die Karte stehen', () async {
      server.failNext['consent'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      await open();
      await sendText();
      await device.act(fact).agree();
      expect(device.see(fact).asksConsent, isTrue);
      expect(failure(), PlaceQuestionFailureKind.offline);
      expect(server.asked, isEmpty);
      await device.act(fact).agree();
      expect(server.asked, hasLength(1));
    });

    test('eine neue Fassung, die diese App nicht kennt: Karte ja, zustimmen '
        'nein (G4)', () async {
      server.accounts[anna]!.consentVersion = 1;
      await open();
      server.consentVersion = 2;
      await sendText();
      await pumpEventQueue();
      expect(device.see(fact).asksConsent, isTrue);
      expect(device.see(fact).text, ask);
      expect(device.status(fact).status!.consentVersion, 2);
      await device.act(fact).agree();
      expect(server.consentCalls, isEmpty);
      expect(device.see(fact).answer, isNull);
    });

    test('widerrufen, während eine Frage läuft: die Antwort kommt, dann die '
        'Karte (G5)', () async {
      server.accounts[anna]!.consentVersion = 1;
      await open();
      final Completer<void> model = server.holdModel();
      final Future<void> sending = sendText();
      await pumpEventQueue();
      final account = placeQuestionConsentProvider(anna);
      device.container.listen(account, (_, _) {});
      await pumpEventQueue();
      await device.container.read(account.notifier).change(given: false);
      model.complete();
      await sending;
      expect(device.see(fact).answer, isNotNull);
      expect(device.see(fact).asksConsent, isTrue);
      await sendText('Und wie hoch?');
      expect(server.asked, hasLength(1));
    });

    test('ist der Stand unbekannt, geht nichts hinaus', () async {
      server.failNext['status'] = <PlaceQuestionFailure>[
        for (int i = 0; i < 2; i++)
          const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      await open();
      await sendText();
      expect(failure(), PlaceQuestionFailureKind.offline);
      expect(device.see(fact).text, ask);
      expect(server.asked, isEmpty);
      // Beim nächsten Tipp ist das Netz wieder da.
      await device.act(fact).send();
      expect(device.see(fact).asksConsent, isTrue);
    });
  });

  group('Einstellung', () {
    test('erteilen und widerrufen, mit dem Stand vom Server', () async {
      server.accounts[anna]!.consentVersion = 0;
      final provider = placeQuestionConsentProvider(anna);
      device.container.listen(provider, (_, _) {});
      await pumpEventQueue();
      expect(server.statusCalls, <int?>[null]);
      expect(device.container.read(provider).isGiven, isFalse);
      await device.container.read(provider.notifier).change(given: true);
      expect(device.container.read(provider).isGiven, isTrue);
      await device.container.read(provider.notifier).change(given: false);
      expect(device.container.read(provider).isGiven, isFalse);
      expect(server.accounts[anna]!.consentVersion, 0);
    });

    test('scheitert es, bleibt der Schalter, wo er war', () async {
      final provider = placeQuestionConsentProvider(anna);
      device.container.listen(provider, (_, _) {});
      await pumpEventQueue();
      server.failNext['consent'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      await device.container.read(provider.notifier).change(given: false);
      final PlaceQuestionConsent seen = device.container.read(provider);
      expect((seen.isGiven, seen.isSaving), (true, false));
      expect(seen.failure, PlaceQuestionFailureKind.offline);
    });
  });

  group('verloren', () {
    test('dieselbe Kennung und dieselbe Frage, gezählt wird einmal '
        '(G9)', () async {
      server.loseNextAnswer();
      await open();
      await sendText();
      PlaceQuestionDesk desk = device.see(fact);
      expect(desk.isOpen, isTrue);
      expect(failure(), PlaceQuestionFailureKind.unclear);
      // Bis das geklärt ist, ist der Text fest.
      await device.act(fact).write('etwas anderes');
      expect(device.see(fact).text, ask);
      await device.act(fact).send();
      desk = device.see(fact);
      expect(desk.answer, isNotNull);
      expect(server.asked[1].operationId, server.asked[0].operationId);
      expect(device.status(fact).status!.questionsLeft, 4);
    });

    test('auch das Paar davor bleibt beim Holen dasselbe', () async {
      await open();
      await sendText();
      server.loseNextAnswer();
      await sendText('Und womit?');
      await device.act(fact).send();
      expect(server.asked.last.previous, server.asked[1].previous);
      expect(server.asked.last.previous!.question, ask);
    });

    test('kein Netz beim Holen: sie bleibt offen', () async {
      server.loseNextAnswer();
      await open();
      await sendText();
      for (final PlaceQuestionFailureKind kind in <PlaceQuestionFailureKind>[
        PlaceQuestionFailureKind.offline,
        PlaceQuestionFailureKind.paused,
        PlaceQuestionFailureKind.limitReached,
        PlaceQuestionFailureKind.upstreamDown,
        PlaceQuestionFailureKind.signInRequired,
        PlaceQuestionFailureKind.consentRequired,
        PlaceQuestionFailureKind.unexpected,
      ]) {
        server.failNext['ask'] = <PlaceQuestionFailure>[
          PlaceQuestionFailure(kind),
        ];
        await device.act(fact).send();
        expect(device.see(fact).isOpen, isTrue, reason: kind.name);
        expect(failure(), kind);
      }
      await device.act(fact).send();
      expect(device.see(fact).answer, isNotNull);
      expect(device.status(fact).status!.questionsLeft, 4);
    });

    test('schon zweimal geholt: der Text bleibt, die nächste Kennung ist '
        'neu', () async {
      server
        ..loseNextAnswer()
        ..loseNextAnswer();
      await open();
      await sendText();
      await device.act(fact).send();
      await device.act(fact).send();
      expect(failure(), PlaceQuestionFailureKind.alreadyAnswered);
      expect((device.see(fact).text, device.see(fact).sent), (ask, null));
      await device.act(fact).send();
      expect(server.asked.last.operationId, isNot(server.asked[0].operationId));
    });

    test('verwerfen macht das Feld frei', () async {
      server.loseNextAnswer();
      await open();
      await sendText();
      await device.act(fact).discard();
      expect((device.see(fact).text, device.see(fact).sent), ('', null));
      expect(
        device.store.readString(
          KeyValuePlaceQuestionStore.questionsKeyFor(anna),
        ),
        isNull,
      );
    });

    testWidgets(
      'der Server rechnet noch: nach fünf Sekunden einmal selbst, dann auf '
      'Tipp (G9)',
      (WidgetTester tester) async {
        const PlaceQuestionFailure running = PlaceQuestionFailure(
          PlaceQuestionFailureKind.stillRunning,
        );
        server.failNext['ask'] = <PlaceQuestionFailure>[running, running];
        device.open(fact);
        await tester.pump();
        unawaited(sendText());
        await tester.pump();
        expect(server.asked, hasLength(1));
        expect(device.see(fact).isWaiting, isTrue);
        await tester.pump(const Duration(milliseconds: 4900));
        expect(server.asked, hasLength(1));
        await tester.pump(const Duration(milliseconds: 200));
        expect(server.asked, hasLength(2));
        expect(device.see(fact).isWaiting, isFalse);
        expect(device.see(fact).isOpen, isTrue);
        await tester.pump(const Duration(minutes: 1));
        expect(server.asked, hasLength(2));
        unawaited(device.act(fact).send());
        await tester.pump();
        expect(
          server.asked.map((PlaceQuestion q) => q.operationId).toSet(),
          hasLength(1),
        );
        expect(device.see(fact).answer, isNotNull);
      },
    );

    testWidgets('wer die Seite vorher verlässt, fragt nicht nach', (
      WidgetTester tester,
    ) async {
      server.failNext['ask'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.stillRunning),
      ];
      final void Function() close = device.open(fact);
      await tester.pump();
      unawaited(sendText());
      await tester.pump();
      close();
      await tester.pump(const Duration(minutes: 1));
      expect(server.asked, hasLength(1));
    });
  });

  group('abgelehnt (G8, G12)', () {
    for (final PlaceQuestionFailureKind kind
        in PlaceQuestionFailureKind.values.where(
          (PlaceQuestionFailureKind k) =>
              k != PlaceQuestionFailureKind.unclear &&
              k != PlaceQuestionFailureKind.stillRunning &&
              k != PlaceQuestionFailureKind.alreadyReported,
        )) {
      test('${kind.name}: der Text bleibt, nichts zählt, die nächste Frage hat '
          'eine neue Kennung', () async {
        server.failNext['ask'] = <PlaceQuestionFailure>[
          PlaceQuestionFailure(kind),
        ];
        await open();
        await sendText();
        await pumpEventQueue();
        expect(failure(), kind);
        expect((device.see(fact).text, device.see(fact).sent), (ask, null));
        expect(device.status(fact).status!.questionsLeft, 5);
        await device.act(fact).send();
        expect(server.asked, hasLength(2));
        expect(server.asked[1].operationId, isNot(server.asked[0].operationId));
      });
    }

    test('ein zweites Gerät hat die letzte Frage genommen: der Stand kommt '
        'neu', () async {
      server.freePerWeek = 1;
      await open();
      await server
          .user(anna)
          .ask(
            PlaceQuestion(
              factId: fact,
              text: ask,
              languageCode: 'de',
              operationId: 'zweites-gerät',
            ),
          );
      expect(device.status(fact).status!.questionsLeft, 1);
      await sendText();
      await pumpEventQueue();
      expect(failure(), PlaceQuestionFailureKind.noQuestionsLeft);
      expect(device.status(fact).status!.questionsLeft, 0);
    });
  });

  group('Gerät und Konto', () {
    test('neu gestartet: die offene Frage wartet noch (G10)', () async {
      server.loseNextAnswer();
      await open();
      await sendText();
      device
        ..container.dispose()
        ..start()
        ..become(anna);
      await open();
      expect(device.see(fact).isOpen, isTrue);
      expect(device.see(fact).text, ask);
      expect(server.asked, hasLength(1));
      await device.act(fact).send();
      expect(server.asked.last.operationId, server.asked[0].operationId);
      expect(device.see(fact).answer, isNotNull);
    });

    test('neu gestartet: die letzte Antwort steht da, mit Quelle, und wird '
        'nicht angesagt', () async {
      await open();
      await sendText();
      device
        ..container.dispose()
        ..start()
        ..become(anna);
      await open();
      final PlaceQuestionDesk desk = device.see(fact);
      expect(desk.answer!.text, server.answerText);
      expect(desk.answer!.sources.single.name, 'Stadtarchiv');
      expect(desk.isNewAnswer, isFalse);
    });

    test('ein anderes Konto sieht weder Frage noch Antwort (G10)', () async {
      await open();
      await sendText();
      await device.act(fact).write('Noch ein Entwurf');
      final String berta = await server.newAccount();
      device.become(berta);
      await open();
      expect((device.see(fact).text, device.see(fact).answer), ('', null));
    });

    test('Abmelden mitten in der Frage: die Antwort landet nirgends '
        '(E-159)', () async {
      await open();
      final Completer<void> model = server.holdModel();
      final Future<void> sending = sendText();
      await pumpEventQueue();
      device.become(null);
      await device.store.remove(
        KeyValuePlaceQuestionStore.questionsKeyFor(anna),
      );
      model.complete();
      await sending;
      expect(
        device.store.readString(KeyValuePlaceQuestionStore.answersKeyFor(anna)),
        isNull,
      );
      expect(
        device.store.readString(
          KeyValuePlaceQuestionStore.questionsKeyFor(anna),
        ),
        isNull,
      );
    });

    test('die Antwort gehört zur Geschichte, auch wenn die Seite schon zu ist '
        '(G11)', () async {
      final int other = await server.newStory();
      await server.collect(anna, other);
      final void Function() close = device.open(fact);
      await pumpEventQueue();
      final Completer<void> model = server.holdModel();
      final Future<void> sending = sendText();
      await pumpEventQueue();
      close();
      device.open(other);
      await pumpEventQueue();
      model.complete();
      await sending;
      expect(device.see(other).answer, isNull);
      device.open(fact);
      expect(device.see(fact).answer, isNotNull);
    });

    test('Speicher voll: die Antwort steht trotzdem da (G11)', () async {
      device.container.dispose();
      device = _Device(server, store: _FullDevice())..become(anna);
      await open();
      await sendText();
      expect(device.see(fact).answer, isNotNull);
    });

    test('der Entwurf des Gastes zieht nur um, wenn er von hier kam '
        '(G2)', () async {
      device.become(null);
      await open();
      await device.act(fact).write(ask);
      await device.act(fact).send();
      expect(server.asked, isEmpty);

      device.become(anna);
      device.open(fact);
      expect(device.see(fact).text, '');

      device.become(null);
      device.container
          .read(placeQuestionSignInProvider.notifier)
          .leaveFrom(fact);
      device.become(await server.newAccount());
      device.open(fact);
      expect(device.see(fact).text, ask);
      await pumpEventQueue();
      expect(
        device.store.readString(KeyValuePlaceQuestionStore.guestKey),
        null,
      );
      expect(device.container.read(placeQuestionSignInProvider), isNull);
      expect(server.asked, isEmpty);
    });
  });

  group('Ablage', () {
    PlaceAnswer answer(int factId) => PlaceAnswer(
      factId: factId,
      questionId: 'k$factId',
      question: ask,
      text: 'Text $factId',
      languageCode: 'de',
      sources: const <AnswerSource>[],
    );

    test('die 21. Antwort verdrängt die älteste (G11)', () {
      List<PlaceAnswer> answers = const <PlaceAnswer>[];
      for (int i = 0; i < 21; i++) {
        answers = withPlaceAnswer(answers, answer(i));
      }
      expect(answers, hasLength(20));
      expect(answers.first.factId, 1);
      expect(withPlaceAnswer(answers, answer(5)), hasLength(20));
    });

    test('eine offene Frage fällt nach den Entwürfen weg', () {
      List<StoredPlaceQuestion> questions = <StoredPlaceQuestion>[
        StoredPlaceQuestion(
          factId: 0,
          text: ask,
          sent: PlaceQuestion(
            factId: 0,
            text: ask,
            languageCode: 'de',
            operationId: 'offen',
          ),
        ),
      ];
      for (int i = 1; i <= 20; i++) {
        questions = withPlaceQuestion(
          questions,
          StoredPlaceQuestion(factId: i, text: 'Entwurf $i'),
        );
      }
      expect(questions, hasLength(20));
      expect(questions.first.sent!.operationId, 'offen');
      expect(questions[1].factId, 2);
    });

    test('Kaputtes am Gerät ist nichts', () async {
      final InMemoryKeyValueStore device = InMemoryKeyValueStore();
      final KeyValuePlaceQuestionStore store = KeyValuePlaceQuestionStore(
        device,
      );
      for (final String broken in <String>['{', '{}', '[1,{"fact":"x"}]']) {
        await device.writeString(
          KeyValuePlaceQuestionStore.questionsKeyFor('a'),
          broken,
        );
        await device.writeString(
          KeyValuePlaceQuestionStore.answersKeyFor('a'),
          broken,
        );
        expect(store.readQuestions('a'), isEmpty);
        expect(store.readAnswers('a'), isEmpty);
      }
    });
  });

  group('melden (G14)', () {
    test('Grund und Notiz gehen hinaus, danach steht es an der Antwort, auch '
        'nach einem Neustart', () async {
      await open();
      await sendText();
      expect(
        await device
            .act(fact)
            .report(
              AnswerReportReason.notInSource,
              details: ' Steht da nicht ',
            ),
        isNull,
      );
      final (PlaceAnswer reported, reason, details, _) = server.reports.single;
      expect(reported.text, server.answerText);
      expect(reason, AnswerReportReason.notInSource);
      expect(details, 'Steht da nicht');
      expect(device.see(fact).answer!.isReported, isTrue);
      device
        ..container.dispose()
        ..start()
        ..become(anna);
      await open();
      expect(device.see(fact).answer!.isReported, isTrue);
    });

    test('verloren und noch einmal gemeldet: dieselbe Kennung', () async {
      await open();
      await sendText();
      server.failNext['report'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.unclear),
      ];
      final PlaceQuestionDeskNotifier act = device.act(fact);
      expect(
        await act.report(AnswerReportReason.untrue),
        PlaceQuestionFailureKind.unclear,
      );
      expect(device.see(fact).answer!.isReported, isFalse);
      expect(await act.report(AnswerReportReason.untrue), isNull);
    });

    test('schon gemeldet: so steht es dann da', () async {
      await open();
      await sendText();
      server.failNext['report'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.alreadyReported),
      ];
      expect(
        await device.act(fact).report(AnswerReportReason.untrue),
        PlaceQuestionFailureKind.alreadyReported,
      );
      expect(device.see(fact).answer!.isReported, isTrue);
    });
  });

  group('Stand', () {
    test('lädt neu nach dem Sammeln, nach dem Abgleich und nach fünf Minuten '
        'im Hintergrund', () async {
      server.accounts[anna]!.collected.clear();
      await open();
      expect(device.status(fact).status!.isCollected, isFalse);

      device.sync(isOn: true);
      await pumpEventQueue();
      await server.collect(anna, fact);
      device.sync(isOn: false);
      await pumpEventQueue();
      expect(device.status(fact).status!.isCollected, isTrue);

      int loads = server.statusCalls.length;
      device.container.read(placeQuestionReloadsProvider.notifier).request();
      await pumpEventQueue();
      expect(server.statusCalls, hasLength(++loads));

      final AppForegroundNotifier app = device.container.read(
        appForegroundProvider.notifier,
      );
      app.apply(AppLifecycleState.paused);
      server.passTime(const Duration(minutes: 4));
      app.apply(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(server.statusCalls, hasLength(loads));
      app.apply(AppLifecycleState.paused);
      server.passTime(const Duration(minutes: 6));
      app.apply(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(server.statusCalls, hasLength(loads + 1));
    });

    test('scheitert das Neuladen, bleibt der alte Stand', () async {
      await open();
      server.failNext['status'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      device.container.read(placeQuestionReloadsProvider.notifier).request();
      await pumpEventQueue();
      expect(device.status(fact).status!.questionsLeft, 5);
    });
  });
}
