import 'package:fact_app/app/shell/app_shell.dart';
import 'package:fact_app/app/shell/branch_cross_fade.dart';
import 'package:fact_app/app/shell/planning_mode.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_location.dart';
import '../../support/fake_speech.dart';
import '../../support/recording_map_host.dart';
import '../../support/step_flow.dart';

/// Die echte Shell mit der echten Kartenseite. Darüber liegt der Testablauf,
/// solange am Umschalter „Rundgang“ gewählt ist: so schließt S3 den richtigen
/// an.
class PlanningApp {
  final FakeSpeech speech = FakeSpeech();
  late GoRouter router;
  late ProviderContainer container;

  static const Key mapKey = Key('map-surface');

  void select(MapMode mode) =>
      container.read(mapModeProvider.notifier).select(mode);

  bool get isPlanning => container.read(planningModeProvider);

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double top = 0,
    double bottom = 0,
    double textScale = 1,
    bool reduceMotion = false,
    FlowPage first = FlowPage.wish,
    ThemeData? theme,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(top: top, bottom: bottom)
      ..viewPadding = FakeViewPadding(top: top, bottom: bottom);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    addTearDown(speech.close);

    router = GoRouter(
      initialLocation: '/map',
      routes: <RouteBase>[
        StatefulShellRoute(
          builder: (_, _, StatefulNavigationShell shell) =>
              AppShell(navigationShell: shell),
          navigatorContainerBuilder:
              (_, StatefulNavigationShell shell, List<Widget> children) =>
                  BranchCrossFade(
                    currentIndex: shell.currentIndex,
                    children: children,
                  ),
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/map',
                  builder: (_, _) => _map(first),
                  routes: <RouteBase>[
                    GoRoute(
                      path: 'story',
                      builder: (_, _) => const Center(child: Text('Akte')),
                    ),
                  ],
                ),
              ],
            ),
            for (final ShellTab tab in ShellTab.values.skip(1))
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/${tab.name}',
                    builder: (_, _) => Center(child: Text('Seite ${tab.name}')),
                  ),
                ],
              ),
          ],
        ),
        GoRoute(
          path: '/signed-out',
          builder: (_, _) => const Center(child: Text('Abgemeldet')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          mapHostProvider.overrideWithValue(RecordingMapHost()),
          locationServiceProvider.overrideWithValue(
            StreamingFakeLocationService(),
          ),
          locationPermissionServiceProvider.overrideWithValue(
            FakeLocationPermissionService(),
          ),
          speechServiceProvider.overrideWithValue(speech),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          citiesProvider.overrideWith((ref) async => const <City>[]),
          // Ohne Rundgang gibt es keinen Umschalter.
          tourIsOnProvider.overrideWithValue(true),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: theme ?? FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    container = ProviderScope.containerOf(tester.element(find.byType(MapPage)));
    await tester.pumpAndSettle();
  }

  Widget _map(FlowPage first) => Consumer(
    builder: (BuildContext context, WidgetRef ref, _) {
      final bool isOpen = ref.watch(mapModeProvider) == MapMode.tour;
      return MapPage(
        mapSurface: const ColoredBox(key: mapKey, color: Color(0xFFB9C7A8)),
        isPlanning: ref.watch(planningModeProvider),
        onShowCities: () {},
        tourOverlay: PlanningModeScope(
          isPlanning: isOpen,
          child: isOpen
              ? StepFlow(
                  first: first,
                  mapTop: MapTopChrome.planningMapTop,
                  onClose: () => select(MapMode.factFinder),
                )
              : const SizedBox.shrink(),
        ),
      );
    },
  );
}
