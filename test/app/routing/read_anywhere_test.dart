import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';

/// Der Schalter `read-anywhere` an der Route der Akte (Entscheidung vom
/// 25.12.2026): jede Geschichte überall ganz lesen, einsammeln nur vor Ort.
///
/// Die Akte selbst prüft `fact_page_test.dart`. Hier geht es darum, dass die
/// Route den Schalter fragt und hineinreicht, und dass ohne ihn alles bleibt.
void main() {
  setUpAll(loadAppFonts);

  const FactId id = FactId(1);
  const String second = 'Der zweite Absatz mit genug Text, um zu zählen.';
  final AppStrings strings = AppStrings.of(AppLanguage.de);

  /// Die Akte eines nicht gesammelten Fakts, ohne Ortung und damit fern.
  Future<void> pump(WidgetTester tester, {required bool on}) async {
    tester.view
      ..physicalSize = const Size(390, 844) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      initialLocation: const FactRoute(factId: 1).location,
      routes: <RouteBase>[
        GoRoute(
          path: '/map',
          builder: (_, _) => const Text('KARTE'),
          routes: <RouteBase>[
            GoRoute(
              path: 'fact/:factId',
              builder: (BuildContext context, GoRouterState state) => Scaffold(
                body: const FactRoute(factId: 1).build(context, state),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (on) NewFeature.readAnywhere,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(const <FactId>[]),
          ),
          audioModeStoreProvider.overrideWithValue(InMemoryAudioModeStore()),
          factByIdProvider(id).overrideWith(
            (Ref ref) => const Fact(
              id: id,
              content: FactText(
                title: 'Der Markt',
                body: 'Der erste Absatz.',
                bodyExtra: second,
              ),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ohne den Schalter: fern nur der erste Absatz', (tester) async {
    await pump(tester, on: false);

    expect(find.text('Der erste Absatz.'), findsOneWidget);
    expect(find.byKey(FactPage.moreToggleKey), findsNothing);
    expect(find.text(strings.text('fact.teaserRest')), findsOneWidget);
    expect(find.text(second), findsNothing);
  });

  testWidgets('mit dem Schalter: fern der ganze Text, gesammelt wird nicht', (
    tester,
  ) async {
    await pump(tester, on: true);

    expect(find.text(strings.text('fact.teaserRest')), findsNothing);
    final Finder more = find.byKey(FactPage.moreToggleKey);
    await tester.ensureVisible(more);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text(second), findsOneWidget);

    // Der Knopf unten bleibt gesperrt, und nichts ist gesammelt.
    expect(
      tester.getSemantics(find.byKey(FactPage.collectButtonKey)),
      isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
    );
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(FactPage)),
    );
    expect(container.read(collectedFactsProvider), isEmpty);
  });
}
