import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/my_story_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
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

  void store(SubmissionState state) => phone.server.stories['s9'] = MyStory(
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
    }
  }
}
