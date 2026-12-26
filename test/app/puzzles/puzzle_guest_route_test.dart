import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';

const Puzzle _puzzle = Puzzle(
  id: 'p1',
  versionId: 'v1',
  languageCode: 'de',
  question: 'Welche Hausnummer steht hier?',
  type: 'inschrift',
);

/// Der Weg eines Gastes vom Rätsel zum Konto (P121, Fund 5), im echten Router.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('führt zuerst zur Registrierung und von dort zurück', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // P157: hier geht es um „Spielen“.
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          factPuzzlesProvider.overrideWith(
            (ref, key) async => <Puzzle>[_puzzle],
          ),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(FactApp)),
    );
    container
        .read(appRouterProvider)
        .go(FactPuzzleRoute(factId: 7, puzzleId: _puzzle.id).location);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(PuzzleView.signInKey));
    await tester.pumpAndSettle();
    expect(find.byType(SignupPage), findsOneWidget);
    expect(find.text('Anmelden'), findsWidgets);
  });
}
