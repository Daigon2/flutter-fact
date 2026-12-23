import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/my_story_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_remove.dart';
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

  void store(SubmissionState state, {StorySuccessor? revisedBy}) =>
      phone.server.stories['s9'] = MyStory(
        revisedBy: revisedBy,
        id: 's9',
        state: state,
        title: 'Das Klavier im Hof',
        body: 'Hier stand ein Klavier. ' * 30,
        languageCode: 'de',
        categoryId: 'myth',
        reviewNote: state == SubmissionState.rejected ? 'Wann war das?' : null,
      );

  Widget page() => MyStoryPage(
    submissionId: 's9',
    preview: (MyStory story) => FactStoryPreview(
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
