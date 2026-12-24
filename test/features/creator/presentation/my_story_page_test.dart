import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/my_story_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_name_card.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_remove.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import 'creator_harness.dart';

/// Eine eigene Geschichte lesen (P107, Teil 2).
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  setUp(() => phone = CreatorHarness());

  void store(
    SubmissionState state, {
    StorySuccessor? revisedBy,
    int? factId,
    bool isNamed = false,
    String note = 'Wann war das?',
  }) => phone.server.stories['s9'] = MyStory(
    factId: factId,
    showsAuthorName: isNamed,
    revisedBy: revisedBy,
    id: 's9',
    state: state,
    title: 'Das Klavier im Hof',
    body: 'Hier stand ein Klavier. ' * 30,
    languageCode: 'de',
    categoryId: 'myth',
    reviewNote: state == SubmissionState.rejected ? note : null,
  );

  Widget page() => MyStoryPage(
    submissionId: 's9',
    conversation: (int factId, String? categoryId) =>
        Text('KOMMENTARE $factId $categoryId'),
    preview: (MyStory story, String? author) => FactStoryPreview(
      author: author,
      title: story.title,
      body: story.body,
      source: story.source,
      categoryId: story.categoryId,
    ),
    onClose: () => phone.events.add('close'),
    onRevise: () => phone.events.add('revise'),
    onContinue: () => phone.events.add('continue'),
    onOpen: (String id) => phone.events.add('open $id'),
  );

  testWidgets('bei der Redaktion: Text und Stand, kein Überarbeiten', (
    tester,
  ) async {
    store(SubmissionState.submitted);
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.text('Das Klavier im Hof'), findsOneWidget);
    expect(find.text('Wird geprüft'), findsOneWidget);
    expect(find.byKey(MyStoryPage.reviseKey), findsNothing);
    await tester.tap(find.byKey(CreatorTopBar.backKey));
    expect(phone.events, <String>['close']);
  });

  testWidgets('eine lange Adresse im Hinweis bricht um und macht ihn nicht '
      'winzig (P121, E-696)', (WidgetTester tester) async {
    final String note = 'Siehe https://example.org/${'archiv/' * 20}';
    store(SubmissionState.rejected, note: note);
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    // Höher als eine Zeile heißt: umgebrochen statt verkleinert.
    expect(tester.getRect(find.text(note)).height, greaterThan(3 * 16));
  });

  testWidgets('erst freigegeben und nur mit Fakt stehen die Kommentare '
      'darunter (P129d)', (tester) async {
    store(SubmissionState.approved, factId: 12);
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.text('KOMMENTARE 12 myth'), findsOneWidget);
    for (final (SubmissionState state, int? factId)
        in <(SubmissionState, int?)>[
          (SubmissionState.approved, null),
          (SubmissionState.submitted, 12),
        ]) {
      phone = CreatorHarness();
      store(state, factId: factId);
      await tester.pumpWidget(const SizedBox());
      await phone.pump(tester, child: page());
      await tester.pumpAndSettle();
      expect(find.textContaining('KOMMENTARE'), findsNothing);
    }
  });

  testWidgets('zurückgegeben: der Hinweis und „Überarbeiten“', (tester) async {
    store(SubmissionState.rejected);
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.text('Wann war das?'), findsOneWidget);
    await tester.tap(find.byKey(MyStoryPage.reviseKey));
    expect(phone.events, <String>['revise']);
  });

  testWidgets('schon überarbeitet: der Knopf führt zur neueren Fassung', (
    tester,
  ) async {
    store(
      SubmissionState.rejected,
      revisedBy: (id: 's10', state: SubmissionState.submitted),
    );
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.text('Wann war das?'), findsOneWidget);
    expect(find.byKey(MyStoryPage.reviseKey), findsNothing);
    expect(
      find.text('Dazu gibt es schon eine neuere Fassung von dir.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(MyStoryPage.newerKey));
    expect(phone.events, <String>['open s10']);
  });

  testWidgets('ist die neuere verworfen, geht „Überarbeiten“ wieder', (
    tester,
  ) async {
    phone.server.isOffline = false;
    await phone.store.writeDiscarded('anna', <String>{'s10'});
    store(
      SubmissionState.rejected,
      revisedBy: (id: 's10', state: SubmissionState.draft),
    );
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.byKey(MyStoryPage.newerKey), findsNothing);
    await tester.tap(find.byKey(MyStoryPage.reviseKey));
    expect(phone.events, <String>['revise']);
  });

  testWidgets('nie abgeschickt: weiterschreiben oder löschen', (tester) async {
    store(SubmissionState.draft);
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.byKey(MyStoryPage.removeKey), findsOneWidget);
    await tester.tap(find.byKey(MyStoryPage.continueKey));
    expect(phone.events, <String>['continue']);
  });

  testWidgets('nach dem Löschen geht die Seite zu', (tester) async {
    store(SubmissionState.draft);
    phone.server.put('s9', SubmissionState.draft);
    await phone.pump(tester, child: page(), isRouted: true);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MyStoryPage.removeKey));
    await tester.pumpAndSettle();
    expect(phone.events, isEmpty);
    await tester.tap(find.byKey(removeStoryConfirmKey));
    await tester.pumpAndSettle();
    expect(phone.events, <String>['close']);
    expect(phone.server.stateOf('s9'), SubmissionState.withdrawn);
  });

  group('Der Name an der erschienenen Geschichte (P111)', () {
    Future<void> open(
      WidgetTester tester, {
      SubmissionState state = SubmissionState.approved,
      int? factId = 7,
      bool isNamed = false,
      bool canShowName = true,
    }) async {
      phone.server.termsAnswer = StoryTerms(
        canShowName: canShowName,
        approvalCoins: 50,
      );
      store(state, factId: factId, isNamed: isNamed);
      await phone.pump(tester, child: page());
      await tester.pumpAndSettle();
    }

    Future<void> flip(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(StoryNameCard.switchKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StoryNameCard.switchKey));
      await tester.pumpAndSettle();
    }

    bool isOn(WidgetTester tester) =>
        tester.widget<Switch>(find.byType(Switch)).value;

    testWidgets('lässt sich ein- und wieder ausschalten', (tester) async {
      await open(tester);
      expect(isOn(tester), isFalse);
      expect(find.textContaining('Du kannst das jederzeit'), findsOneWidget);
      // Hier gilt es sofort, darum steht die Folge schon vorher da.
      expect(find.textContaining('Blockiert dich jemand'), findsOneWidget);
      // Die Geschichte ist schon frei: kein Versprechen mehr.
      expect(find.textContaining(RegExp('Coin|Münz')), findsNothing);

      await flip(tester);
      expect(phone.server.namesShown, <int, bool>{7: true});
      expect(isOn(tester), isTrue);
      expect(find.text('Erzählt von anna_9'), findsNWidgets(2));

      await flip(tester);
      expect(phone.server.namesShown, <int, bool>{7: false});
      expect(find.text('Erzählt von anna_9'), findsNothing);
    });

    testWidgets('ohne Antwort sagt die Seite es und bietet noch einen '
        'Versuch an', (tester) async {
      await open(tester);
      phone.server.failName = SubmissionFailureKind.unavailable;
      await flip(tester);
      expect(isOn(tester), isTrue);
      expect(
        find.text('Das ist vielleicht noch nicht angekommen.'),
        findsOneWidget,
      );
      phone.server.failName = null;
      await tester.ensureVisible(find.byKey(StoryNameCard.retryKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(StoryNameCard.retryKey));
      await tester.pumpAndSettle();
      expect(find.byKey(StoryNameCard.retryKey), findsNothing);
      expect(isOn(tester), isTrue);
    });

    testWidgets('lehnt der Server ab, steht der Schalter wieder wie vorher', (
      tester,
    ) async {
      await open(tester);
      phone.server.failName = SubmissionFailureKind.account;
      await flip(tester);
      expect(isOn(tester), isFalse);
      expect(
        find.text('Das hat nicht geklappt. Es bleibt, wie es war.'),
        findsOneWidget,
      );
      expect(find.byKey(StoryNameCard.retryKey), findsNothing);
    });

    testWidgets('in der Prüfung zeigt sie die Wahl, ändern geht noch nicht', (
      tester,
    ) async {
      await open(
        tester,
        state: SubmissionState.submitted,
        factId: null,
        isNamed: true,
      );
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Erzählt von anna_9'), findsOneWidget);
    });

    testWidgets('kennt der Server den Namen nicht, fehlt alles davon', (
      tester,
    ) async {
      await open(tester, canShowName: false, isNamed: true);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('Erzählt von'), findsNothing);
    });

    testWidgets('fehlt nur die Auskunft, lässt sich ein sichtbarer Name '
        'trotzdem ausschalten', (tester) async {
      store(SubmissionState.approved, factId: 7, isNamed: true);
      await phone.pump(tester, child: page());
      await tester.pumpAndSettle();
      expect(isOn(tester), isTrue);
      await flip(tester);
      expect(phone.server.namesShown, <int, bool>{7: false});
      expect(isOn(tester), isFalse);
    });

    group('Ist der Benutzername inzwischen gesperrt (E-313)', () {
      testWidgets('steht er auch auf der eigenen Seite nicht, der Schalter '
          'bleibt an und lässt sich ausschalten', (tester) async {
        phone.facts = _Published(() => null);
        final SemanticsHandle semantics = tester.ensureSemantics();
        await open(tester, isNamed: true);
        expect(isOn(tester), isTrue);
        expect(find.textContaining('Erzählt von'), findsNothing);
        expect(find.text('Ohne Namen'), findsOneWidget);
        // Der Schalter allein sagte einem Vorleser das Gegenteil.
        expect(find.bySemanticsLabel(RegExp('Ohne Namen')), findsOneWidget);
        // Und warum (J118).
        const String reason =
            'Dein Benutzername ist nicht mehr erlaubt, deshalb steht er hier '
            'nicht.';
        expect(find.text(reason), findsOneWidget);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
        await flip(tester);
        expect(phone.server.namesShown, <int, bool>{7: false});
        expect(find.text('Ohne Namen'), findsOneWidget);
        // Jetzt fehlt der Name, weil er aus ist.
        expect(find.text(reason), findsNothing);
        semantics.dispose();
      });

      testWidgets('auch auf Englisch steht der Grund da', (tester) async {
        phone.facts = _Published(() => null);
        store(SubmissionState.approved, factId: 7, isNamed: true);
        await phone.pump(tester, child: page(), language: AppLanguage.en);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Your username is no longer allowed, so it isn’t shown here.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('zeigt auch das Einschalten, was andere sehen', (
        tester,
      ) async {
        phone.facts = _Published(() => null);
        await open(tester);
        await flip(tester);
        expect(isOn(tester), isTrue);
        expect(find.textContaining('Erzählt von'), findsNothing);
      });

      testWidgets('ein erlaubter Name steht da, gleich nach dem Einschalten', (
        tester,
      ) async {
        phone.facts = _Published(
          () => phone.server.namesShown[7] ?? false ? 'anna_9' : null,
        );
        await open(tester);
        await flip(tester);
        expect(find.text('Erzählt von anna_9'), findsNWidgets(2));
        await flip(tester);
        expect(find.textContaining('Erzählt von'), findsNothing);
        await flip(tester);
        expect(find.text('Erzählt von anna_9'), findsNWidgets(2));
      });

      testWidgets('findet der Server den Fakt nicht, behauptet die Seite '
          'nichts', (tester) async {
        phone.facts = _Published(() => null, isGone: true);
        await open(tester, isNamed: true);
        expect(find.text('Erzählt von anna_9'), findsNWidgets(2));
      });
    });

    testWidgets('ohne Fakt gibt es nichts zu schalten', (tester) async {
      await open(tester, factId: null);
      expect(find.byType(Switch), findsNothing);
    });
  });

  testWidgets('ohne Netz: Hinweis und noch ein Versuch', (tester) async {
    store(SubmissionState.submitted);
    phone.server.isOffline = true;
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    expect(find.textContaining('ließ sich nicht laden'), findsOneWidget);
    phone.server.isOffline = false;
    await tester.tap(find.byKey(MyStoryPage.retryKey));
    await tester.pumpAndSettle();
    expect(find.text('Das Klavier im Hof'), findsOneWidget);
  });

  testWidgets('nach dem Abmelden steht nichts mehr da', (tester) async {
    store(SubmissionState.submitted);
    await phone.pump(tester, child: page());
    await tester.pumpAndSettle();
    await phone.signIn(tester, null);
    await tester.pumpAndSettle();
    expect(find.text('Das Klavier im Hof'), findsNothing);
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    for (final (AppLanguage language, Size size, double scale)
        in <(AppLanguage, Size, double)>[
          (AppLanguage.de, const Size(390, 844), 1),
          (AppLanguage.en, const Size(320, 568), 2),
        ]) {
      testWidgets('$name, ${language.code}, Schrift $scale: passt und ist '
          'zugänglich', (tester) async {
        store(SubmissionState.rejected);
        await phone.pump(
          tester,
          child: page(),
          theme: theme,
          language: language,
          size: size,
          textScale: scale,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      });

      testWidgets('$name, ${language.code}, Schrift $scale: der Schalter '
          'passt auch', (tester) async {
        phone.server.termsAnswer = const StoryTerms(
          canShowName: true,
          approvalCoins: 50,
        );
        store(SubmissionState.approved, factId: 7, isNamed: true);
        await phone.pump(
          tester,
          child: page(),
          theme: theme,
          language: language,
          size: size,
          textScale: scale,
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(StoryNameCard.switchKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      });

      testWidgets('$name, ${language.code}, Schrift $scale: nie abgeschickt '
          'passt auch', (tester) async {
        store(SubmissionState.draft);
        await phone.pump(
          tester,
          child: page(),
          theme: theme,
          language: language,
          size: size,
          textScale: scale,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(MyStoryPage.removeKey).hitTestable(), findsOneWidget);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      });
    }
  }
}

/// Der Fakt aus der Geschichte, wie `public.facts` ihn allen zeigt.
class _Published implements FactRepository {
  _Published(this.author, {this.isGone = false});

  final String? Function() author;
  final bool isGone;

  @override
  Future<FactBatch> fetchFactById(FactId id) async => isGone
      ? FactBatch.empty
      : FactBatch(
          facts: <Fact>[
            Fact(
              id: id,
              content: const FactText(title: 'Klavier', body: 'Text'),
              isUserCreated: true,
              isMine: true,
              authorName: author(),
            ),
          ],
          report: FactImportReport.clean,
        );

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) =>
      fetchFactById(const FactId(7));

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnsupportedError('nicht gebraucht');
}
