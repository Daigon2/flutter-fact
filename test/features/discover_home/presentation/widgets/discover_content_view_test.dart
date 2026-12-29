import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';

/// Der Inhalt von „Entdecken“ ohne eigenes Gerüst (P173, S1): wer ihn
/// einbaut, bringt den Rollbalken mit und sagt, ob er zu sehen ist.
void main() {
  setUpAll(loadAppFonts);

  final DateTime start = DateTime(2026, 12, 27, 12);
  late DateTime now;
  late InMemoryDiscoverMixStore store;
  late ScrollController scroll;

  setUp(() {
    now = start;
    store = InMemoryDiscoverMixStore();
    scroll = ScrollController();
    addTearDown(scroll.dispose);
  });

  Future<void> pumpView(WidgetTester tester, {bool isShown = true}) async {
    tester.view
      ..physicalSize = const Size(390, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          discoverRepositoryProvider.overrideWithValue(
            const SampleDiscoverRepository(),
          ),
          discoverMixStoreProvider.overrideWithValue(store),
          discoverClockProvider.overrideWithValue(() => now),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: DiscoverContentView(
              scrollController: scroll,
              isShown: isShown,
              citySlug: null,
              cityName: null,
              onOpenCities: () {},
              onOpen: (_) {},
              pictureOf: (_) => null,
              hasGames: false,
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('rollt im übergebenen Controller', (tester) async {
    await pumpView(tester);

    expect(scroll.hasClients, isTrue);
    await tester.dragFrom(const Offset(195, 500), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('zählt als verlassen, wenn verdeckt gemeldet', (tester) async {
    await pumpView(tester);
    expect(store.read(), DiscoverMix(number: 0, seenAt: start));

    now = start.add(const Duration(minutes: 10));
    await pumpView(tester, isShown: false);
    expect(store.read(), DiscoverMix(number: 0, seenAt: now));

    // Wer lange genug weg war, bekommt beim Wiedersehen neu gemischt.
    now = now.add(const Duration(minutes: 30));
    await pumpView(tester);
    expect(store.read(), DiscoverMix(number: 1, seenAt: now));
  });
}
