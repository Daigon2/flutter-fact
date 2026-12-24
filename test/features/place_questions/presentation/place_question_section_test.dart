import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_footer.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/presentation/place_question_texts.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/answer_report_sheet.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_answer_card.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_consent_card.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_consent_switch.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_field.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_pieces.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/keyboard.dart';
import '../../../support/text_layout.dart';
import '../fake_place_question_server.dart';
import '../place_question_contract.dart';
import 'place_question_harness.dart';

const String ask = 'Wer hat den Turm gebaut?';

/// Das Bauteil auf der echten Akte und der echten Buchseite, gegen den Fake.
void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  final AppStrings de = AppStrings.of(AppLanguage.de);
  final AppStrings en = AppStrings.of(AppLanguage.en);

  late FakePlaceQuestionServer server;
  late String anna;
  late int fact;

  setUp(() async {
    server = FakePlaceQuestionServer();
    anna = await server.newAccount();
    fact = await server.newStory();
    await server.collect(anna, fact);
    server.accounts[anna]!.consentVersion = 1;
  });

  PlaceQuestionApp app({bool isGuest = false}) =>
      PlaceQuestionApp(server, fact, account: isGuest ? null : anna);

  Finder field() => find.byKey(PlaceQuestionField.inputKey);
  Finder arrow() => find.byKey(PlaceQuestionField.sendKey);
  Finder sentence(String key, [Map<String, String> params = const {}]) =>
      find.text(de.text('placeQuestions.$key', params: params));

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder target) async {
    await scrollTo(tester, target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, [String text = ask]) async {
    await scrollTo(tester, field());
    await tester.enterText(field(), text);
    await tester.pump();
  }

  Future<void> send(WidgetTester tester, [String text = ask]) async {
    await write(tester, text);
    await tapOn(tester, arrow());
  }

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(field()).controller!.text;

  bool canSend(WidgetTester tester) => tester
      .getSemantics(arrow())
      .getSemanticsData()
      .flagsCollection
      .isEnabled
      .toBoolOrNull()!;

  /// Kein Überlauf, und in unseren Bauteilen ist jedes Wort ganz. Der Rest der
  /// Akte bricht bei Schrift 3.0 schon ohne die Ortsfragen, deshalb wird nur
  /// hier gemessen, an der Breite des längsten Worts.
  void expectFits(WidgetTester tester) {
    expect(tester.takeException(), isNull);
    final List<String> broken = <String>[];
    void walk(RenderObject object) {
      if (object is RenderParagraph && object.softWrap && object.hasSize) {
        if (object.size.width <
            object.getMinIntrinsicWidth(double.infinity) - 0.5) {
          broken.add(object.text.toPlainText());
        }
      }
      object.visitChildren(walk);
    }

    for (final Type type in <Type>[
      PlaceQuestionSection,
      AnswerReportSheet,
      PlaceConsentDialog,
    ]) {
      for (final Element element in find.byType(type).evaluate()) {
        walk(element.renderObject!);
      }
    }
    expect(broken, isEmpty);
  }

  group('wann es dasteht (G1)', () {
    for (final bool inBook in <bool>[false, true]) {
      final String where = inBook ? 'Buchseite' : 'Akte';

      testWidgets('$where: alles da', (WidgetTester tester) async {
        await app().pump(tester, inBook: inBook);
        expect(find.text(de.text('wallet.askTitle')), findsOneWidget);
        expect(field(), findsOneWidget);
        expect(find.text('5 Fragen übrig, neue ab Montag'), findsOneWidget);
      });

      testWidgets('$where: ohne Funktion auf dem Server und ohne Ortsblatt '
          'nichts', (WidgetTester tester) async {
        server.failNext['status'] = <PlaceQuestionFailure>[
          const PlaceQuestionFailure(PlaceQuestionFailureKind.notAvailableYet),
        ];
        await app().pump(tester, inBook: inBook);
        expect(find.text(de.text('wallet.askTitle')), findsNothing);
        await tester.pumpWidget(const SizedBox());
        server.sheets.clear();
        await app().pump(tester, inBook: inBook);
        expect(find.text(de.text('wallet.askTitle')), findsNothing);
        expect(field(), findsNothing);
      });
    }

    testWidgets('ohne Netz beim Öffnen: nichts, solange hier nichts liegt', (
      WidgetTester tester,
    ) async {
      server.failNext['status'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      await app().pump(tester);
      expect(find.text(de.text('wallet.askTitle')), findsNothing);
    });

    testWidgets('nicht gesammelt: der Hinweis, kein Feld, für Gast und Konto', (
      WidgetTester tester,
    ) async {
      server.accounts[anna]!.collected.clear();
      for (final bool isGuest in <bool>[false, true]) {
        await tester.pumpWidget(const SizedBox());
        await (app(isGuest: isGuest)..isCollectedHere = false).pump(tester);
        expect(sentence('collectFirst'), findsOneWidget);
        expect(field(), findsNothing);
        expect(find.byKey(PlaceQuestionSection.signInKey), findsNothing);
      }
    });

    testWidgets('gesammelt, aber noch nicht abgeglichen: „Noch einmal“ stößt '
        'es an', (WidgetTester tester) async {
      server.accounts[anna]!.collected.clear();
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      expect(sentence('syncing'), findsOneWidget);
      await tapOn(tester, find.byKey(PlaceQuestionSection.resyncKey));
      expect(page.resyncs, 1);
    });

    testWidgets('kein Ortsblatt mehr: die letzte Antwort bleibt lesbar, '
        'gefragt wird nicht (G12)', (WidgetTester tester) async {
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      await send(tester);
      await write(tester, 'Ein Entwurf');
      await tester.pumpWidget(const SizedBox());
      server.sheets.clear();
      await (app()..device = page.device).pump(tester);
      expect(find.text(server.answerText), findsOneWidget);
      expect(field(), findsNothing);
      expect(sentence('revised'), findsNothing);
    });

    testWidgets('ohne Netz: die letzte Antwort und das Feld stehen da (G8)', (
      WidgetTester tester,
    ) async {
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      await send(tester);
      await tester.pumpWidget(const SizedBox());
      server.failNext['status'] = <PlaceQuestionFailure>[
        for (int i = 0; i < 2; i++)
          const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      await (app()..device = page.device).pump(tester);
      expect(find.text(server.answerText), findsOneWidget);
      await send(tester, 'Und wann?');
      expect(sentence('offline'), findsOneWidget);
      expect(fieldText(tester), 'Und wann?');
      expect(server.asked, hasLength(1));
    });
  });

  group('Gast (G2)', () {
    testWidgets('tippen ja, senden führt zur Anmeldung, danach steht die Frage '
        'noch da und ist nicht gesendet', (WidgetTester tester) async {
      final PlaceQuestionApp page = app(isGuest: true);
      await page.pump(tester);
      expect(find.text(de.text('wallet.askGuestBody')), findsOneWidget);
      await write(tester);
      await tapOn(tester, find.byKey(PlaceQuestionSection.signInKey));
      expect(find.text('ANMELDUNG'), findsOneWidget);
      page.signIn(anna);
      page.router.pop();
      await tester.pumpAndSettle();
      expect(fieldText(tester), ask);
      expect(server.asked, isEmpty);
      expect(find.byKey(PlaceQuestionSection.signInKey), findsNothing);
      await tapOn(tester, arrow());
      expect(find.text(server.answerText), findsOneWidget);
    });

    testWidgets('der Pfeil führt auch zur Anmeldung; wer sie abbricht, gibt '
        'seinen Text nicht dem nächsten Konto', (WidgetTester tester) async {
      final PlaceQuestionApp page = app(isGuest: true);
      await page.pump(tester);
      await send(tester);
      expect(page.signIns, 1);
      page.router.pop();
      await tester.pumpAndSettle();
      expect(fieldText(tester), ask);
      page.signIn(anna);
      await tester.pumpAndSettle();
      expect(fieldText(tester), '');
    });
  });

  test('der Montag in Berlin heißt überall Montag, im Winter und im Sommer '
      '(E-545)', () {
    // Schlägt mit der alten Rechnung nur auf Rechnern mit UTC fehl, wie im CI.
    for (final DateTime renewsAt in <DateTime>[
      DateTime.utc(2026, 12, 27, 23),
      DateTime.utc(2026, 7, 5, 22),
    ]) {
      expect(
        placeQuestionStockText(
          de,
          PlaceQuestionStatus(
            isAvailable: true,
            isPaused: false,
            consentVersion: 1,
            hasConsent: true,
            isCollected: true,
            freeLeft: 5,
            renewsAt: renewsAt,
          ),
        ),
        contains('Montag'),
      );
    }
  });

  group('Einwilligung', () {
    testWidgets('Karte beim Senden, „Lieber nicht“, wieder senden, '
        '„Einverstanden“ (G3)', (WidgetTester tester) async {
      server.accounts[anna]!.consentVersion = 0;
      await app().pump(tester);
      expect(find.byType(PlaceConsentCard), findsNothing);
      await send(tester);
      expect(sentence('consent'), findsOneWidget);
      expect(server.asked, isEmpty);
      await tapOn(tester, find.byKey(PlaceConsentCard.declineKey));
      expect(find.byType(PlaceConsentCard), findsNothing);
      expect(fieldText(tester), ask);
      await tapOn(tester, arrow());
      await tapOn(tester, find.byKey(PlaceConsentCard.agreeKey));
      expect(server.asked, hasLength(1));
      expect(find.text(server.answerText), findsOneWidget);
      expect(find.byType(PlaceConsentCard), findsNothing);
    });

    testWidgets(
      'ohne bekannten Stand ist das Ja gesperrt und sieht auch so aus '
      '(E-480)',
      (WidgetTester tester) async {
        await app().pump(
          tester,
          home: Material(
            child: PlaceConsentCard(
              questionKey: (account: anna, factId: fact),
              status: null,
            ),
          ),
        );
        final Finder agree = find.byKey(PlaceConsentCard.agreeKey);
        expect(tester.widget<PlacePrimaryButton>(agree).onPressed, isNull);
        expect(
          tester
              .widget<Opacity>(
                find.ancestor(of: agree, matching: find.byType(Opacity)).first,
              )
              .opacity,
          0.45,
        );
      },
    );

    testWidgets('eine Fassung, die diese App nicht kennt, kann niemand '
        'annehmen (G4)', (WidgetTester tester) async {
      await app().pump(tester);
      server.consentVersion = 2;
      await send(tester);
      expect(sentence('newVersion'), findsOneWidget);
      expect(sentence('consent'), findsNothing);
      expect(find.byKey(PlaceConsentCard.agreeKey), findsNothing);
      expect(fieldText(tester), ask);
    });

    testWidgets('widerrufen, während die Frage läuft: Antwort und Karte, '
        'Gekauftes wird genannt (G5)', (WidgetTester tester) async {
      await server.giveExtra(anna, 2);
      await app().pump(tester);
      final Completer<void> model = server.holdModel();
      await write(tester);
      await tester.tap(arrow());
      await tester.pump();
      server.accounts[anna]!.consentVersion = 0;
      model.complete();
      await tester.pumpAndSettle();
      expect(find.text(server.answerText), findsOneWidget);
      expect(find.byType(PlaceConsentCard), findsOneWidget);
      expect(
        find.text(
          'Deine 2 gekauften Fragen bleiben, falls du es dir anders überlegst.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('in den Einstellungen: einschalten zeigt erst den Text, '
        'ausschalten geht sofort (G5)', (WidgetTester tester) async {
      server.accounts[anna]!.consentVersion = 0;
      await app().pump(tester, home: const Center(child: PlaceConsentSwitch()));
      bool isOn() => tester.widget<Switch>(find.byType(Switch)).value;
      expect(isOn(), isFalse);
      await tapOn(tester, find.byType(Switch));
      expect(sentence('consent'), findsOneWidget);
      await tapOn(tester, sentence('decline'));
      expect((isOn(), server.consentCalls.length), (false, 0));
      await tapOn(tester, find.byType(Switch));
      await tapOn(tester, find.byKey(PlaceConsentDialog.agreeKey));
      expect(isOn(), isTrue);
      expect(server.accounts[anna]!.consentVersion, 1);
      await tapOn(tester, find.byType(Switch));
      expect(isOn(), isFalse);
      expect(server.accounts[anna]!.consentVersion, 0);
    });
  });

  group('Feld (G6)', () {
    testWidgets('zwei Zeichen zu, drei auf, 300 auf, 301 zu, mit Zähler', (
      WidgetTester tester,
    ) async {
      await app().pump(tester);
      for (final (String text, bool isOpen) in <(String, bool)>[
        ('ab', false),
        ('abc', true),
        ('ä' * 300, true),
        ('ä' * 301, false),
        ('   ', false),
        ('👨‍👩‍👧‍👦', true),
      ]) {
        await write(tester, text);
        expect(canSend(tester), isOpen, reason: text);
      }
      await write(tester, 'ä' * 249);
      expect(find.byKey(PlaceQuestionField.counterKey), findsNothing);
      await write(tester, 'ä' * 301);
      expect(find.text('301/300'), findsOneWidget);
    });

    testWidgets('der Wochentag kommt vom Server, auch wenn die Uhr des Handys '
        'falsch geht', (WidgetTester tester) async {
      await (app()..clockError = const Duration(days: 400)).pump(tester);
      expect(find.text('5 Fragen übrig, neue ab Montag'), findsOneWidget);
    });

    testWidgets('während die KI schreibt, ist das Feld zu und es wird '
        'angesagt', (WidgetTester tester) async {
      await app().pump(tester);
      final Completer<void> model = server.holdModel();
      await write(tester);
      await tester.tap(arrow());
      await tester.pump();
      expect(tester.widget<TextField>(field()).enabled, isFalse);
      expect(sentence('wait'), findsOneWidget);
      model.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field()).enabled, isTrue);
      expect(fieldText(tester), '');
    });
  });

  group('Vorrat (G7)', () {
    testWidgets('eine freie und zwei gekaufte: danach zwei übrig', (
      WidgetTester tester,
    ) async {
      server.freePerWeek = 1;
      await server.giveExtra(anna, 2);
      await app().pump(tester);
      expect(find.text('3 Fragen übrig, neue ab Montag'), findsOneWidget);
      await send(tester);
      expect(find.text('2 Fragen übrig, neue ab Montag'), findsOneWidget);
    });

    testWidgets('keine mehr: der Satz, der Weg zum Kiosk, der Entwurf bleibt', (
      WidgetTester tester,
    ) async {
      server.freePerWeek = 1;
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      await send(tester);
      expect(
        find.text('Keine Fragen mehr. Neue gibt es ab Montag.'),
        findsOneWidget,
      );
      await write(tester, 'Und wann?');
      expect(canSend(tester), isFalse);
      expect(fieldText(tester), 'Und wann?');
      await tapOn(tester, find.byKey(PlaceQuestionSection.kioskKey));
      expect(page.kioskVisits, 1);
    });

    testWidgets('verkauft der Kiosk diese Woche keine mehr, führt kein Weg '
        'hin', (WidgetTester tester) async {
      server.freePerWeek = 0;
      server.accounts[anna]!.packsLeft = 0;
      await app().pump(tester);
      expect(find.byKey(PlaceQuestionSection.kioskKey), findsNothing);
    });

    testWidgets('Pause: der Satz, und nichts geht hinaus', (
      WidgetTester tester,
    ) async {
      server.isPaused = true;
      await app().pump(tester);
      await write(tester);
      expect(sentence('paused'), findsOneWidget);
      expect(canSend(tester), isFalse);
    });
  });

  group('verloren (G9, G10)', () {
    testWidgets('„Noch einmal holen“ und „Verwerfen“', (
      WidgetTester tester,
    ) async {
      server.loseNextAnswer();
      await app().pump(tester);
      await send(tester);
      expect(sentence('lost'), findsOneWidget);
      expect(tester.widget<TextField>(field()).enabled, isFalse);
      await tapOn(tester, find.byKey(PlaceQuestionSection.fetchAgainKey));
      expect(find.text(server.answerText), findsOneWidget);
      expect(server.asked[1].operationId, server.asked[0].operationId);

      server.loseNextAnswer();
      await send(tester, 'Und wann?');
      await tapOn(tester, find.byKey(PlaceQuestionSection.discardKey));
      expect(fieldText(tester), '');
      expect(tester.widget<TextField>(field()).enabled, isTrue);
    });

    testWidgets('neu gestartet: dieselbe Frage lässt sich noch holen', (
      WidgetTester tester,
    ) async {
      server.loseNextAnswer();
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      await send(tester);
      await tester.pumpWidget(const SizedBox());
      await (app()..device = page.device).pump(tester);
      expect(fieldText(tester), ask);
      await tapOn(tester, find.byKey(PlaceQuestionSection.fetchAgainKey));
      expect(find.text(server.answerText), findsOneWidget);
    });

    testWidgets('eine offene Frage behauptet nie, sie sei nicht gezählt', (
      WidgetTester tester,
    ) async {
      server.loseNextAnswer();
      await app().pump(tester);
      await send(tester);
      server.failNext['ask'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.upstreamDown),
      ];
      await tapOn(tester, find.byKey(PlaceQuestionSection.fetchAgainKey));
      expect(sentence('lost'), findsOneWidget);
      expect(find.text(de.text('wallet.askFailed')), findsNothing);
    });
  });

  group('Umblättern (G11)', () {
    testWidgets('die Antwort gehört zur Geschichte und steht beim '
        'Zurückblättern da', (WidgetTester tester) async {
      final int neighbour = fact + 1;
      server.sheets.add(neighbour);
      await server.collect(anna, neighbour);
      final PlaceQuestionApp page = app();
      await page.pump(tester, inBook: true);
      final Completer<void> model = server.holdModel();
      await write(tester);
      await tester.tap(arrow());
      await tester.pump();
      await tester.tap(find.byKey(LibraryReaderFooter.nextKey));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(page.turnedTo, <int>[neighbour]);
      expect(fieldText(tester), '');
      model.complete();
      await tester.pumpAndSettle();
      expect(find.text(server.answerText), findsNothing);
      await tester.tap(find.byKey(LibraryReaderFooter.previousKey));
      await tester.pumpAndSettle();
      expect(find.text(server.answerText), findsOneWidget);
    });

    testWidgets('ein Tipp neben das Feld blättert nicht um', (
      WidgetTester tester,
    ) async {
      final PlaceQuestionApp page = app();
      await page.pump(tester, inBook: true);
      final Rect section = tester.getRect(find.byType(PlaceQuestionSection));
      await tester.tapAt(section.bottomRight - const Offset(6, 4));
      await tester.pumpAndSettle();
      expect(page.turnedTo, isEmpty);
    });
  });

  group('jeder Grund ein Satz, der Entwurf bleibt (G12)', () {
    for (final (PlaceQuestionFailureKind kind, String text)
        in <(PlaceQuestionFailureKind, String)>[
          (
            PlaceQuestionFailureKind.offline,
            'Fragen brauchen Netz. Dein Text bleibt hier stehen.',
          ),
          (
            PlaceQuestionFailureKind.upstreamDown,
            'Gerade kommt keine Antwort. Versuch es später noch einmal, deine Frage wurde nicht gezählt.',
          ),
          (
            PlaceQuestionFailureKind.unexpected,
            'Gerade kommt keine Antwort. Versuch es später noch einmal, deine Frage wurde nicht gezählt.',
          ),
          (
            PlaceQuestionFailureKind.paused,
            'Die Ortsfragen machen gerade Pause. Deine Fragen bleiben dir.',
          ),
          (
            PlaceQuestionFailureKind.alreadyAnswered,
            'Diese Frage ist schon beantwortet. Stell sie bitte neu.',
          ),
          (
            PlaceQuestionFailureKind.noSheet,
            'Diese Geschichte wurde gerade überarbeitet. Fragen gehen bald wieder.',
          ),
          (
            PlaceQuestionFailureKind.signInRequired,
            'Du bist nicht mehr angemeldet. Dein Text bleibt hier stehen.',
          ),
        ]) {
      testWidgets(kind.name, (WidgetTester tester) async {
        await app().pump(tester);
        server.failNext['ask'] = <PlaceQuestionFailure>[
          PlaceQuestionFailure(kind),
        ];
        if (kind == PlaceQuestionFailureKind.noSheet) {
          server.sheets.clear();
        }
        await send(tester);
        expect(find.text(text), findsOneWidget);
        expect(fieldText(tester), ask);
        expect(tester.widget<TextField>(field()).enabled, isTrue);
      });
    }

    testWidgets('nichts gefunden', (WidgetTester tester) async {
      server.next(ModelOutcome.unanswered);
      await app().pump(tester);
      await send(tester);
      expect(sentence('nothing'), findsOneWidget);
      expect(find.text('5 Fragen übrig, neue ab Montag'), findsOneWidget);
      expect(fieldText(tester), ask);
    });

    for (final (Duration wait, String text) in <(Duration, String)>[
      (const Duration(minutes: 59, seconds: 1), 'heute um'),
      (const Duration(hours: 20), 'morgen um'),
    ]) {
      testWidgets('zu viele, weiter $text', (WidgetTester tester) async {
        await app().pump(tester);
        server.failNext['ask'] = <PlaceQuestionFailure>[
          PlaceQuestionFailure(
            PlaceQuestionFailureKind.limitReached,
            retryAfter: wait,
          ),
        ];
        await send(tester);
        final DateTime at = server.now
            .toLocal()
            .add(wait)
            .add(const Duration(seconds: 59));
        final String time =
            '${at.hour.toString().padLeft(2, '0')}:'
            '${at.minute.toString().padLeft(2, '0')}';
        expect(
          find.text('Das waren viele Fragen. Weiter geht es $text $time.'),
          findsOneWidget,
        );
      });
    }
  });

  group('Antwort', () {
    testWidgets('„KI-Antwort“ zuerst, jede Quelle einmal, die Überschrift in '
        'ihrer Sprache (G13)', (WidgetTester tester) async {
      server
        ..answerText = 'The tower was finished in 1488.'
        ..sources = <AnswerSource>[
          AnswerSource(
            isSheet: true,
            heading: 'Bau des Turms',
            languageCode: 'de',
            name: 'Stadtarchiv',
            link: Uri.parse('https://example.org/turm'),
          ),
          const AnswerSource(
            isSheet: true,
            heading: 'Die Glocken',
            languageCode: 'de',
            name: 'Pfarrchronik 1912',
          ),
          const AnswerSource(
            isSheet: false,
            heading: 'Der Turm',
            languageCode: 'en',
          ),
        ];
      final PlaceQuestionApp page = app()..language = AppLanguage.en;
      await page.pump(tester);
      await send(tester, 'When was it finished?');

      expect(find.text('“When was it finished?”'), findsOneWidget);
      final SemanticsData answer = tester
          .getSemantics(find.text(server.answerText))
          .getSemanticsData();
      expect(answer.label, 'AI answer\n${server.answerText}');
      expect(answer.flagsCollection.isLiveRegion, isTrue);

      final Finder heading = find.text(
        'From: place notes, Bau des Turms',
        findRichText: true,
      );
      expect(heading, findsOneWidget);
      final Iterable<StringAttribute> attributes = tester
          .getSemantics(heading)
          .getSemanticsData()
          .attributedLabel
          .attributes;
      final LocaleStringAttribute german = attributes
          .whereType<LocaleStringAttribute>()
          .single;
      expect(german.locale, const Locale('de'));
      expect(
        german.range.textInside('From: place notes, Bau des Turms'),
        'Bau des Turms',
      );
      expect(find.text('From: this story'), findsOneWidget);
      expect(find.text('Pfarrchronik 1912'), findsOneWidget);
      expect(
        find.widgetWithText(PlaceTextButton, 'Stadtarchiv'),
        findsOneWidget,
      );

      await tapOn(tester, find.widgetWithText(PlaceTextButton, 'Stadtarchiv'));
      expect(page.opened, <Uri>[Uri.parse('https://example.org/turm')]);
      page.linksOpen = false;
      await tapOn(tester, find.widgetWithText(PlaceTextButton, 'Stadtarchiv'));
      expect(find.text(en.text('placeQuestions.linkFailed')), findsOneWidget);
    });

    testWidgets('nach einem Neustart wird sie nicht mehr angesagt (G15)', (
      WidgetTester tester,
    ) async {
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      await send(tester);
      await tester.pumpWidget(const SizedBox());
      await (app()..device = page.device).pump(tester);
      expect(
        tester
            .getSemantics(find.text(server.answerText))
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isFalse,
      );
    });

    testWidgets('melden: Hinweis, Grund, „Danke“, danach „Schon gemeldet“ '
        '(G14)', (WidgetTester tester) async {
      final PlaceQuestionApp page = app();
      await page.pump(tester);
      await send(tester);
      await tapOn(tester, find.byKey(PlaceAnswerCard.reportKey));
      expect(sentence('reportIntro'), findsOneWidget);
      for (final String reason in <String>[
        'Stimmt nicht',
        'Passt nicht zur Quelle',
        'Unangemessen',
        'Anderer Grund',
      ]) {
        expect(find.text(reason), findsOneWidget);
      }
      // P121, E-694: beim Schreiben bleibt alles über der Tastatur.
      final Finder details = find.byKey(AnswerReportSheet.detailsKey);
      await tester.ensureVisible(details);
      await tester.tap(details);
      await openKeyboard(tester);
      expectAboveKeyboard(tester, details);
      expectAboveKeyboard(tester, find.byKey(AnswerReportSheet.sendKey));
      expectAboveKeyboard(tester, find.text('Abbrechen'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      // Ohne Grund geht nichts.
      await tapOn(tester, find.byKey(AnswerReportSheet.sendKey));
      expect(server.reports, isEmpty);
      await tapOn(
        tester,
        find.byKey(AnswerReportSheet.reasonKey(AnswerReportReason.notInSource)),
      );
      server.failNext['report'] = <PlaceQuestionFailure>[
        const PlaceQuestionFailure(PlaceQuestionFailureKind.offline),
      ];
      await tapOn(tester, find.byKey(AnswerReportSheet.sendKey));
      expect(sentence('reportFailed'), findsOneWidget);
      await tapOn(tester, find.byKey(AnswerReportSheet.sendKey));
      expect(find.byType(AnswerReportSheet), findsNothing);
      expect(sentence('reported'), findsOneWidget);
      expect(server.reports.single.$2, AnswerReportReason.notInSource);

      await tester.pumpWidget(const SizedBox());
      await (app()..device = page.device).pump(tester);
      expect(sentence('alreadyReported'), findsOneWidget);
      expect(find.byKey(PlaceAnswerCard.reportKey), findsNothing);
    });
  });

  group('Größe und Lesbarkeit (G15)', () {
    final AnswerSource linked = AnswerSource(
      isSheet: true,
      heading: 'Bau des Turms',
      languageCode: 'de',
      name: 'Bayerische Staatsbibliothek',
      link: Uri.parse('https://example.org/turm'),
    );

    for (final AppLanguage language in AppLanguage.values) {
      for (final bool isDark in <bool>[false, true]) {
        for (final bool inBook in <bool>[false, true]) {
          testWidgets('320 dp, Schrift 3.0, ${language.code}, '
              '${isDark ? 'dunkel' : 'hell'}, '
              '${inBook ? 'Buchseite' : 'Akte'}', (WidgetTester tester) async {
            server
              ..sources = <AnswerSource>[linked]
              ..accounts[anna]!.consentVersion = 0;
            final PlaceQuestionApp page = app()
              ..language = language
              ..isDark = isDark;
            await page.pump(
              tester,
              size: const Size(320, 568),
              textScale: 3,
              inBook: inBook,
            );
            expectFits(tester);
            await send(tester, 'Und wer hat das alles bezahlt? ' * 9);
            expect(find.byType(PlaceConsentCard), findsOneWidget);
            expectFits(tester);
            await tapOn(tester, find.byKey(PlaceConsentCard.agreeKey));
            expect(find.text(server.answerText), findsOneWidget);
            expectFits(tester);
            await tapOn(tester, find.byKey(PlaceAnswerCard.reportKey));
            expectFits(tester);
          });
        }
      }
    }

    testWidgets('der Dialog in den Einstellungen bei 320 dp und Schrift 3.0', (
      WidgetTester tester,
    ) async {
      server.accounts[anna]!.consentVersion = 0;
      await app().pump(
        tester,
        size: const Size(320, 568),
        textScale: 3,
        home: const Center(child: PlaceConsentSwitch()),
      );
      await tapOn(tester, find.byType(Switch));
      expect(find.byType(PlaceConsentDialog), findsOneWidget);
      expectFits(tester);
    });

    for (final bool isDark in <bool>[false, true]) {
      for (final bool inBook in <bool>[false, true]) {
        testWidgets('Kontrast, Tippflächen und Schriftgröße, '
            '${isDark ? 'dunkel' : 'hell'}, ${inBook ? 'Buchseite' : 'Akte'}', (
          WidgetTester tester,
        ) async {
          server
            ..sources = <AnswerSource>[linked]
            ..accounts[anna]!.consentVersion = 0;
          await (app()..isDark = isDark).pump(tester, inBook: inBook);
          await send(tester);
          await expectMeetsGuidelines(tester);
          await tapOn(tester, find.byKey(PlaceConsentCard.agreeKey));
          await expectMeetsGuidelines(tester);
          await write(tester, 'ä' * 301);
          await expectMeetsGuidelines(tester);
          server.loseNextAnswer();
          await send(tester);
          await expectMeetsGuidelines(tester);
          final Set<String> shown = <String>{
            for (final Text text in tester.widgetList<Text>(
              find.descendant(
                of: find.byType(PlaceQuestionSection),
                matching: find.byType(Text),
              ),
            ))
              ?text.data,
          };
          expect(textsSmallerThan(11).where(shown.contains), isEmpty);
          await tapOn(tester, find.byKey(PlaceAnswerCard.reportKey));
          await expectMeetsGuidelines(tester);
        });
      }
    }

    testWidgets('ohne Bewegung steht der Kreis still', (
      WidgetTester tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await app().pump(tester);
      final Completer<void> model = server.holdModel();
      await write(tester);
      await tester.tap(arrow());
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .value,
        isNotNull,
      );
      model.complete();
      await tester.pumpAndSettle();
    });
  });
}
