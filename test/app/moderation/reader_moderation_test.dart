import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/moderation/fake_moderation_repository.dart';
import '../../support/app_fonts.dart';

/// Melden und Blockieren im Leser des Reisebuchs (P97, E-259).
///
/// Durch die echte Komposition: dieselben Knöpfe, Blätter und Dialoge wie in
/// der Akte (P84), und nach einem Block lädt das Reisebuch neu, ohne die
/// Geschichten der Person. Der Server lässt sie dann in `public.facts` weg;
/// der Test spielt das nach, indem die veröffentlichte Liste sie verliert.
void main() {
  setUpAll(loadAppFonts);

  /// Eine Geschichte aus der Community im Kapitel „Historisch“.
  final Fact story = Fact(
    id: const FactId(1),
    categoryId: 'hist',
    content: const FactText(title: 'Die Nachbarin', body: 'Sie wusste alles.'),
    city: FactCity('München'),
    isUserCreated: true,
  );

  /// Ein redaktioneller Fakt im Kapitel „Mythos“.
  final Fact editorial = Fact(
    id: const FactId(2),
    categoryId: 'myth',
    content: const FactText(title: 'Der Teufelstritt', body: 'Ein Fußabdruck.'),
    city: FactCity('München'),
  );

  late FakeModerationRepository repository;
  late List<Fact> published;
  String? account;

  setUp(() {
    account = null;
    repository = FakeModerationRepository();
    published = <Fact>[story, editorial];
  });

  Future<GoRouter> pumpTravelBook(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 1400) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      initialLocation: '/collection',
      routes: <RouteBase>[
        GoRoute(
          path: '/collection',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            body: Consumer(
              builder: (BuildContext context, WidgetRef ref, Widget? child) =>
                  CollectionPage(
                    moderation: (Fact fact) => readerStoryModerationActions(
                      ref,
                      fact,
                      account: account,
                      onSignIn: () {},
                    ),
                  ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          allFactsProvider.overrideWith((ref) async => published),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(const <FactId>[FactId(1), FactId(2)]),
          ),
          moderationRepositoryProvider.overrideWithValue(repository),
          moderationSignedInProvider.overrideWithValue(true),
        ],
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> openChapter(WidgetTester tester, String categoryKey) async {
    await tester.tap(find.byKey(LibraryBookSpine.spineKey('muenchen')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryChaptersView.chapterKey(categoryKey)));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryReaderView), findsOneWidget);
  }

  Future<void> tapAction(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('eine Nutzer-Geschichte: melden und Verfasser blockieren', (
    tester,
  ) async {
    await pumpTravelBook(tester);
    await openChapter(tester, 'hist');

    expect(find.text('Geschichte melden'), findsOneWidget);
    expect(find.text('Verfasser blockieren'), findsOneWidget);
  });

  testWidgets('die eigene Geschichte: keins von beiden (P104)', (tester) async {
    account = 'user-a';
    published = <Fact>[
      story.copyWith(isMine: true, mineFor: 'user-a'),
      editorial,
    ];
    await pumpTravelBook(tester);
    await openChapter(tester, 'hist');

    expect(find.byType(ModerationActions), findsNothing);
  });

  testWidgets('ein redaktioneller Fakt: nur melden', (tester) async {
    await pumpTravelBook(tester);
    await openChapter(tester, 'myth');

    expect(find.text('Geschichte melden'), findsOneWidget);
    expect(find.byKey(ModerationActions.blockButtonKey), findsNothing);
  });

  testWidgets('melden im Leser schickt die Geschichte dieser Seite', (
    tester,
  ) async {
    await pumpTravelBook(tester);
    await openChapter(tester, 'hist');

    await tapAction(tester, ModerationActions.reportButtonKey);
    await tester.tap(find.text('Werbung oder Spam'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
    await tester.tap(find.byKey(ModerationActions.sendButtonKey));
    await tester.pumpAndSettle();

    expect(repository.reports.single.$1, const StoryTarget(1));
    expect(repository.reports.single.$2, ReportReason.spam);
    expect(
      find.text('Danke für deine Meldung. Wir sehen sie uns an.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    // Melden lässt die Seite stehen.
    expect(find.text('Die Nachbarin'), findsOneWidget);
  });

  testWidgets('nach dem Block fehlt die Geschichte im Reisebuch, '
      'und der Reiter bleibt, wo er ist', (tester) async {
    final GoRouter router = await pumpTravelBook(tester);
    await openChapter(tester, 'hist');

    await tapAction(tester, ModerationActions.blockButtonKey);
    expect(find.text('Verfasser blockieren?'), findsOneWidget);
    // Was der Server danach liefert: die Geschichte fehlt in `public.facts`.
    published = <Fact>[editorial];
    await tester.tap(find.byKey(ModerationActions.confirmBlockKey));
    await tester.pumpAndSettle();
    expect(repository.blocks, <ModerationTarget>[const StoryTarget(1)]);

    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();

    expect(find.text('Die Nachbarin'), findsNothing);
    expect(find.byType(LibraryReaderView), findsNothing);
    expect(find.byKey(LibraryChaptersView.headerKey), findsOneWidget);
    expect(find.byKey(LibraryChaptersView.chapterKey('hist')), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/collection');
  });
}
