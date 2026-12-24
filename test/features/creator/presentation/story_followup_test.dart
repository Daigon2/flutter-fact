import 'dart:convert';
import 'dart:ui' show CheckedState;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/my_story_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_profile_hint.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import 'creator_harness.dart';

/// Was nach dem Schreiben geschieht (P121, E-653 bis E-668).
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  setUp(() => phone = CreatorHarness());

  const String story =
      'Im Hof hinter der Nummer 9 stand jahrelang ein Klavier. Jeden Abend '
      'hat jemand darauf gespielt, immer dasselbe Lied.';
  final StoryTakedown takedown = (
    at: DateTime.utc(2026, 12, 23),
    reason: 'Das Haus ist privat.',
  );

  Map<String, Object?> sent() =>
      jsonDecode(phone.server.payloads.last) as Map<String, Object?>;

  group('heruntergenommen (E-653)', () {
    MySubmission row({StoryTakedown? takenDown}) => MySubmission(
      id: 's9',
      state: SubmissionState.approved,
      createdAt: DateTime.utc(2026, 12, 19),
      title: 'Das Klavier im Hof',
      isReadable: true,
      takenDown: takenDown,
    );

    Widget stories() =>
        MyStoriesSection(onOpen: (_) {}, onRevise: (_) {}, onContinue: (_) {});

    testWidgets('die Zeile sagt es und nennt den Grund', (tester) async {
      phone.server.list = <MySubmission>[row(takenDown: takedown)];
      await phone.pump(tester, child: stories());
      expect(find.text('Nicht mehr auf der Karte'), findsOneWidget);
      expect(find.text('Das Haus ist privat.'), findsOneWidget);
      expect(find.text('Freigegeben'), findsNothing);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('auf Englisch, und ohne Grund steht keiner da', (tester) async {
      phone.server.list = <MySubmission>[
        row(takenDown: (at: null, reason: null)),
      ];
      await phone.pump(tester, child: stories(), language: AppLanguage.en);
      expect(find.text('No longer on the map'), findsOneWidget);
      expect(find.textContaining('null'), findsNothing);
    });

    testWidgets('auf der Karte bleibt alles, wie es war', (tester) async {
      phone.server.list = <MySubmission>[row()];
      await phone.pump(tester, child: stories());
      expect(find.text('Freigegeben'), findsOneWidget);
      expect(find.text('Nicht mehr auf der Karte'), findsNothing);
    });

    testWidgets('die Seite sagt, was das heißt, und warum', (tester) async {
      phone.server.stories['s9'] = MyStory(
        id: 's9',
        state: SubmissionState.approved,
        title: 'Das Klavier im Hof',
        body: story,
        takenDown: takedown,
      );
      await phone.pump(tester, child: _page(phone));
      await tester.pumpAndSettle();
      expect(find.text('Nicht mehr auf der Karte'), findsOneWidget);
      expect(
        find.text(
          'Die Redaktion hat sie heruntergenommen. Wer sie schon gesammelt '
          'hat, kann sie weiter lesen.',
        ),
        findsOneWidget,
      );
      expect(find.text('Das schreibt die Redaktion'), findsOneWidget);
      expect(find.text('Das Haus ist privat.'), findsOneWidget);
      expect(find.textContaining('steht sie auf der Karte'), findsNothing);
    });
  });

  group('die erschienene Fassung (E-659)', () {
    void store({PublishedStory? published}) =>
        phone.server.stories['s9'] = MyStory(
          id: 's9',
          state: SubmissionState.approved,
          title: 'Klavir im Hof',
          body: story,
          source: 'Oma',
          published: published,
        );

    testWidgets('gezeigt wird, was alle lesen', (tester) async {
      store(
        published: (
          title: 'Klavier im Hof',
          body: '$story Bis 1987.',
          source: 'Erzählt von einer Anwohnerin',
          categoryId: 'myth',
        ),
      );
      await phone.pump(tester, child: _page(phone));
      await tester.pumpAndSettle();
      expect(find.text('Klavier im Hof'), findsOneWidget);
      expect(find.text('Klavir im Hof'), findsNothing);
      expect(find.textContaining('Bis 1987.'), findsOneWidget);
      expect(find.textContaining('Anwohnerin'), findsOneWidget);
      expect(
        find.text(
          'So steht sie auf der Karte. Die Redaktion hat den Text etwas '
          'geändert.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('unverändert steht nichts von einer Änderung', (tester) async {
      store(
        published: (
          title: 'Klavir im Hof',
          body: story,
          source: 'Oma',
          categoryId: 'myth',
        ),
      );
      await phone.pump(tester, child: _page(phone));
      await tester.pumpAndSettle();
      expect(find.text('So steht sie auf der Karte.'), findsOneWidget);
    });

    testWidgets(
      'ein Server vor P121 kennt sie nicht, dann gilt der alte Satz',
      (tester) async {
        store();
        await phone.pump(tester, child: _page(phone));
        await tester.pumpAndSettle();
        expect(find.text('Klavir im Hof'), findsOneWidget);
        expect(
          find.textContaining('Einzelne Wörter kann die Redaktion'),
          findsOneWidget,
        );
      },
    );
  });

  group('Schreiben und Abschicken', () {
    testWidgets('reicht der Text, steht da, was nicht hineingehört (E-661)', (
      tester,
    ) async {
      const String care =
          'Bitte keine Telefonnummern oder Adressen von Privatleuten, und '
          'stell niemanden bloß.';
      phone.write(step: StoryStep.write, body: 'Kurz.');
      await phone.pump(tester);
      await tester.pumpAndSettle();
      expect(find.text(care), findsNothing);
      await tester.enterText(find.byKey(CreatorWrite.bodyKey), story);
      await tester.pumpAndSettle();
      expect(find.text(care), findsOneWidget);
      expect(find.byKey(CreatorWrite.nextKey), findsOneWidget);
    });

    for (final AppLanguage language in AppLanguage.values) {
      for (final (double scale, double keyboard, bool isShown)
          in <(double, double, bool)>[
            (1, 0, true),
            (1, 250, false),
            (2, 0, false),
            (2, 250, false),
          ]) {
        testWidgets('auf 320 Punkten bleibt neben dem Satz Platz zum '
            'Schreiben, ${language.code}, Schrift $scale, Tastatur $keyboard', (
          tester,
        ) async {
          phone.write(step: StoryStep.write, body: story);
          await phone.pump(
            tester,
            language: language,
            size: const Size(320, 568),
            textScale: scale,
            keyboard: keyboard,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byKey(CreatorWrite.bodyKey)).height,
            greaterThanOrEqualTo(48),
          );
          final Finder care = find.textContaining(
            language == AppLanguage.de
                ? 'keine Telefonnummern'
                : 'phone numbers',
          );
          if (isShown) {
            expect(care, findsOneWidget);
          }
          if (scale == 2) {
            // Kein Platz neben dem Text: dann steht er in der Vorschau.
            expect(care, findsNothing);
            phone.write(step: StoryStep.preview, title: 'K', body: story);
            await tester.pumpWidget(const SizedBox());
            await phone.pump(
              tester,
              language: language,
              size: const Size(320, 568),
              textScale: scale,
            );
            await tester.pumpAndSettle();
            expect(care, findsOneWidget);
          }
        });
      }
    }

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets(
        'der leere Titel passt neben die Tastatur, auch bei doppelter '
        'Schrift, ${language.code} (E-666)',
        (tester) async {
          phone.write(step: StoryStep.title, body: story);
          await phone.pump(
            tester,
            language: language,
            size: const Size(320, 568),
            textScale: 2,
            keyboard: 250,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byKey(CreatorName.titleKey)).height,
            greaterThanOrEqualTo(48),
          );
          expect(find.byKey(CreatorName.nextKey).hitTestable(), findsOneWidget);
        },
      );
    }

    testWidgets('nach dem Abschicken steht da, wie es weitergeht (E-660)', (
      tester,
    ) async {
      phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
      await phone.pump(tester);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Unsere Redaktion liest sie als Nächstes. Danach erscheint sie auf '
          'der Karte, oder sie kommt mit einem Hinweis zu dir zurück. Was '
          'daraus wurde, steht im Reisebuch unter „Meine Geschichten“. Eine '
          'Nachricht bekommst du nicht.',
        ),
        findsOneWidget,
      );
    });

    for (final (SubmissionFailureKind kind, String words)
        in <(SubmissionFailureKind, String)>[
          (
            SubmissionFailureKind.limitReached,
            'Heute hast du schon viele Geschichten geschickt. Diese bleibt '
                'hier gespeichert, schick sie morgen ab.',
          ),
          (
            SubmissionFailureKind.tooShort,
            'Deine Geschichte ist noch zu kurz zum Senden. Erzähl ein bisschen '
                'mehr.',
          ),
        ]) {
      testWidgets('Absage ${kind.name}: eigener Satz, der Entwurf bleibt, und '
          'eine Änderung geht danach mit (E-656)', (tester) async {
        phone.server.failSubmit = kind;
        phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
        await phone.pump(tester);
        await tester.tap(find.byKey(CreatorPreview.sendKey));
        await tester.pumpAndSettle();
        expect(find.text(words), findsOneWidget);
        expect(phone.store.read('anna')?['body'], story);

        phone.server.failSubmit = null;
        await tester.tap(find.byKey(CreatorPreview.sendKey));
        await tester.pumpAndSettle();
        expect(phone.server.created, 1);
        expect(find.text('Deine Geschichte ist unterwegs.'), findsOneWidget);
      });
    }

    testWidgets('über 10000 Zeichen sagt es die App vor dem Senden', (
      tester,
    ) async {
      phone.write(
        step: StoryStep.preview,
        title: 'Klavier',
        body: 'a' * (creatorMaxBody + 1),
      );
      await phone.pump(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Dein Text ist zu lang'), findsOneWidget);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(phone.server.calls, isEmpty);
    });
  });

  group('die Sprache der Geschichte (E-663)', () {
    bool isChosen(WidgetTester tester, String code) =>
        tester
            .getSemantics(find.byKey(CreatorName.languageKey(code)))
            .flagsCollection
            .isChecked ==
        CheckedState.isTrue;

    testWidgets('steht auf der Sprache der App und lässt sich umstellen', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      phone.write(step: StoryStep.title, title: 'Klavier', body: story);
      await phone.pump(tester, language: AppLanguage.en);
      await tester.pumpAndSettle();
      expect(find.text('What language is it written in?'), findsOneWidget);
      expect(isChosen(tester, 'en'), isTrue);
      expect(isChosen(tester, 'de'), isFalse);
      await tester.ensureVisible(find.byKey(CreatorName.languageKey('de')));
      await tester.tap(find.byKey(CreatorName.languageKey('de')));
      await tester.pumpAndSettle();
      expect(isChosen(tester, 'de'), isTrue);
      expect(phone.store.read('anna')?['language_code'], 'de');
      await tester.tap(find.byKey(CreatorName.nextKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(
        ((sent()['texts']! as List<Object?>).single!
            as Map<String, Object?>)['language_code'],
        'de',
      );
      handle.dispose();
    });
  });

  group('der angefangene Entwurf im Profil (E-662)', () {
    Widget hint() => CreatorProfileHint(onOpen: () => phone.events.add('open'));

    testWidgets('mit Titel nennt die Karte ihn', (tester) async {
      phone.write(step: StoryStep.title, title: 'Das Klavier', body: story);
      await phone.pump(tester, child: hint());
      expect(find.text('Noch nicht abgeschickt'), findsOneWidget);
      expect(
        find.text(
          'Deine Geschichte „Das Klavier“ wartet auf dich. Schreib sie zu '
          'Ende.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Noch nicht abgeschickt'));
      expect(phone.events, <String>['open']);
    });

    testWidgets('ohne Titel, auf Englisch', (tester) async {
      phone.write(step: StoryStep.write, body: 'Es war');
      await phone.pump(tester, child: hint(), language: AppLanguage.en);
      expect(
        find.text(
          'The story you started is waiting for you. Finish it whenever you '
          'like.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('nur ein Ort ist noch keine Geschichte', (tester) async {
      phone.write();
      await phone.pump(tester, child: hint());
      expect(find.text('Hier weiß ich was'), findsOneWidget);
    });
  });

  group('der Name der Stelle (E-658)', () {
    testWidgets('geht mit, wenn der Server ihn kennt', (tester) async {
      phone.server.termsAnswer = const StoryTerms(
        canShowName: false,
        approvalCoins: 0,
        takesPlaceName: true,
      );
      phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
      await phone.pump(tester);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(sent()['place_name'], 'Klenzestraße');
    });

    testWidgets('und sonst nicht, denn dort scheiterte die Freigabe', (
      tester,
    ) async {
      phone.write(step: StoryStep.preview, title: 'Klavier', body: story);
      await phone.pump(tester);
      await tester.tap(find.byKey(CreatorPreview.sendKey));
      await tester.pumpAndSettle();
      expect(sent().containsKey('place_name'), isFalse);
    });

    test('was schon unterwegs war, ändert eine spätere Auskunft nicht', () {
      StoryDraft draft({SubmissionAttempt? attempt}) => StoryDraft(
        title: 'Klavier',
        body: story,
        languageCode: 'de',
        place: const StoryPlace(
          latitude: 48.1,
          longitude: 11.5,
          name: 'Klenzestraße',
        ),
        attempt: attempt,
      );
      SubmissionAttempt sentWith({required bool isKnown}) => SubmissionAttempt(
        payload: jsonEncode(
          draft().payload(languageCode: 'de', canNamePlace: isKnown),
        ),
        saveOperation: 'a',
        submitOperation: 'b',
      );
      for (final bool was in <bool>[true, false]) {
        expect(
          draft(
            attempt: sentWith(isKnown: was),
          ).payload(languageCode: 'de', canNamePlace: !was)['place_name'],
          was ? 'Klenzestraße' : null,
        );
      }
    });
  });

  test('„Erstellt“ zählt nur, was auf der Karte steht (E-664)', () {
    MySubmission row(SubmissionState state, {StoryTakedown? takenDown}) =>
        MySubmission(
          id: '${state.name}$takenDown',
          state: state,
          createdAt: DateTime.utc(2026, 12, 19),
          takenDown: takenDown,
        );
    expect(
      publishedCount(<MySubmission>[
        for (final SubmissionState state in SubmissionState.values) row(state),
        row(SubmissionState.approved, takenDown: takedown),
      ]),
      1,
    );
    expect(publishedCount(null), isNull);
  });
}

Widget _page(CreatorHarness phone) => MyStoryPage(
  submissionId: 's9',
  preview: (MyStory story, String? author) => FactStoryPreview(
    author: author,
    title: story.title,
    body: story.body,
    source: story.source,
    categoryId: story.categoryId,
  ),
  onClose: () {},
  onRevise: () {},
  onContinue: () {},
  onOpen: (_) {},
);
