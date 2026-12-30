import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/daily/map_daily_composition.dart';
import 'package:fact_app/app/discover/discover_composition.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/live_content.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/sealed_fact_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/daily/fake_daily_repository.dart';
import '../../support/app_fonts.dart';
import '../../support/fake_notifiers.dart';

/// Echter Inhalt auf „Entdecken“ (P171): Städte aus dem Katalog, Geschichten
/// der Stadt, der Titel der Geschichte des Tages.
void main() {
  setUpAll(loadAppFonts);

  final DateTime now = DateTime(2026, 12, 29, 12);

  const City munich = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
    names: <String, String>{'en': 'Munich'},
    center: CityPoint(latitude: 48.14, longitude: 11.57),
  );
  const City vienna = City(
    id: CityId('w'),
    slug: 'wien',
    name: 'Wien',
    names: <String, String>{'en': 'Vienna'},
    center: CityPoint(latitude: 48.2, longitude: 16.37),
  );

  const City empty = City(id: CityId('e'), slug: 'rom', name: 'Rom');

  Fact fact(
    int id, {
    String city = 'm',
    bool approved = true,
    bool archived = false,
    String? picture,
    String? title,
  }) => Fact(
    id: FactId(id),
    content: FactText(title: title ?? 'Geschichte $id'),
    translations: <String, FactText>{'en': FactText(title: 'Story $id')},
    city: FactCity(city == 'm' ? 'München' : 'Wien', id: CityId(city)),
    isApproved: approved,
    isArchived: archived,
    coordinates: const FactCoordinates(latitude: 48.14, longitude: 11.57),
    media: picture == null ? null : FactMedia(imageUrl: picture),
  );

  DailyFeed feed({
    DailyRecord? record,
    DailyFormat format = DailyFormat.city,
    String? cityId,
  }) => DailyFeed(
    serverDay: FakeDailyRepository.day,
    today: DailyEntry(
      question: DailyQuestion(
        storyId: 's1',
        versionId: 'v1',
        format: format,
        cityId: cityId,
        teaser: 'Wo stand ein Elefant?',
        question: 'Welche Stadt?',
      ),
      record: record,
      reveal: record == null
          ? null
          : const DailyReveal(
              title: 'Der Elefant von Wien',
              body: '',
              source: '',
            ),
    ),
  );

  late FakeDailyRepository daily;
  late InMemoryCollectedFactsStore collected;

  setUp(() {
    daily = FakeDailyRepository(feed());
    collected = InMemoryCollectedFactsStore();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    List<Fact>? facts,
    Future<List<Fact>> Function()? loadFacts,
    Future<List<City>> Function()? loadCities,
    Set<int> sealed = const <int>{},
    Set<NewFeature> on = const <NewFeature>{NewFeature.discover},
    City? current = munich,
    NotifierProvider<_Chosen, City>? chosen,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 3000),
    double textScale = 1,
    String? location,
    bool stays = false,
    DiscoverRepository repository = const SampleDiscoverRepository(),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          newFeaturesProvider.overrideWithValue(on),
          discoverRepositoryProvider.overrideWithValue(repository),
          discoverLiveProvider.overrideWith(discoverLiveOf),
          // Wie in der App: die Karte lädt den Feed, „Entdecken“ liest mit.
          mapDailyInviteProvider.overrideWith(mapDailyInviteOf),
          discoverMixStoreProvider.overrideWithValue(
            InMemoryDiscoverMixStore(DiscoverMix(number: 0, seenAt: now)),
          ),
          discoverClockProvider.overrideWithValue(() => now),
          dailyRepositoryProvider.overrideWithValue(daily),
          citiesProvider.overrideWith(
            (ref) => loadCities?.call() ?? Future.value(<City>[munich, vienna]),
          ),
          if (chosen == null)
            currentCityProvider.overrideWithValue(current)
          else
            currentCityProvider.overrideWith((ref) => ref.watch(chosen)),
          sealedFactsProvider.overrideWithValue(<int, int>{
            for (final int id in sealed) id: 1,
          }),
          allFactsProvider.overrideWith(
            (ref) =>
                loadFacts?.call() ??
                Future.value(facts ?? <Fact>[fact(90), fact(91, city: 'w')]),
          ),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          collectedFactsStoreProvider.overrideWithValue(collected),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(FactApp)),
    );
    if (location != null) {
      container.read(appRouterProvider).go(location);
      await tester.pumpAndSettle();
    } else if (!stays) {
      container.read(discoverSheetStageProvider.notifier).show(SheetStage.full);
      await tester.pumpAndSettle();
    }
    return container;
  }

  Finder row(DiscoverRowKind kind) => find.byKey(DiscoverRow.rowKey(kind));

  Finder tile(DiscoverRowKind kind, String id) => find.descendant(
    of: row(kind),
    matching: find.byKey(DiscoverRow.tileKey(id)),
  );

  Finder inStage(String id, String text) => find.descendant(
    of: find.byKey(DiscoverStage.cardKey(id)),
    matching: find.text(text),
  );

  String path(ProviderContainer container) => container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;

  group('Zum Reinlesen', () {
    testWidgets('zeigt Geschichten der gewählten Stadt, sonst keine', (
      tester,
    ) async {
      await collected.collectFact(const FactId(2));
      await pumpApp(
        tester,
        facts: <Fact>[
          fact(1),
          fact(2),
          fact(3, approved: false),
          fact(4, archived: true),
          fact(5, city: 'w'),
          fact(6),
        ],
        sealed: <int>{6},
      );

      expect(tile(DiscoverRowKind.reading, 'story-1'), findsOneWidget);
      expect(find.text('Geschichte 1'), findsOneWidget);
      for (final int id in <int>[2, 3, 4, 5, 6]) {
        expect(find.text('Geschichte $id'), findsNothing, reason: '$id');
      }
      expect(tile(DiscoverRowKind.reading, 'read-gates'), findsNothing);
    });

    testWidgets('ein Tipp öffnet die Geschichte', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        facts: <Fact>[fact(1)],
      );

      await tester.tap(tile(DiscoverRowKind.reading, 'story-1'));
      await tester.pumpAndSettle();

      expect(path(container), '/map/story/1');

      // Zurück geht es dorthin, wo man war: ins volle Blatt.
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      expect(path(container), '/map');
      expect(
        tile(DiscoverRowKind.reading, 'story-1').hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('zeigt das Bild der Geschichte, ohne Bild den Verlauf', (
      tester,
    ) async {
      await pumpApp(
        tester,
        facts: <Fact>[
          fact(1, picture: 'https://example.invalid/a.jpg'),
          fact(2),
        ],
      );

      Finder picture(int id) => find.descendant(
        of: tile(DiscoverRowKind.reading, 'story-$id'),
        matching: find.byType(Image),
      );
      expect(picture(1), findsOneWidget);
      expect(picture(2), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('eine Stadt ohne Geschichten zeigt keine fremden', (
      tester,
    ) async {
      await pumpApp(tester, facts: <Fact>[fact(1)], current: vienna);

      expect(row(DiscoverRowKind.reading), findsNothing);
    });

    testWidgets('ohne gewählte Stadt stehen dort keine Beispiele', (
      tester,
    ) async {
      await pumpApp(tester, facts: <Fact>[fact(1)], current: null);

      expect(row(DiscoverRowKind.reading), findsNothing);
    });

    testWidgets('ohne Fakten bleibt das Beispiel', (tester) async {
      await pumpApp(tester, facts: const <Fact>[]);

      expect(tile(DiscoverRowKind.reading, 'read-gates'), findsOneWidget);
    });

    testWidgets('kommen die Fakten später, springt darunter nichts', (
      tester,
    ) async {
      final Completer<List<Fact>> facts = Completer<List<Fact>>();
      await pumpApp(tester, loadFacts: () => facts.future);
      expect(tile(DiscoverRowKind.reading, 'read-gates'), findsOneWidget);
      final double before = tester.getTopLeft(row(DiscoverRowKind.cities)).dy;

      facts.complete(<Fact>[
        fact(1, title: 'Ein langer Titel über drei ganze Zeilen hinweg'),
        fact(2, picture: 'https://example.invalid/a.jpg'),
        fact(3, city: 'w'),
      ]);
      await tester.pumpAndSettle();

      expect(tile(DiscoverRowKind.reading, 'story-1'), findsOneWidget);
      expect(tester.getTopLeft(row(DiscoverRowKind.cities)).dy, before);
    });

    testWidgets('ein Sprachwechsel zieht die Reihen nach', (tester) async {
      final ProviderContainer container = await pumpApp(
        tester,
        facts: <Fact>[
          fact(1),
          fact(5, city: 'w'),
        ],
      );

      await container.read(appLanguageProvider.notifier).select(AppLanguage.en);
      await tester.pumpAndSettle();

      expect(find.text('Story 1'), findsOneWidget);
      expect(find.text('Vienna'), findsWidgets);
    });
  });

  testWidgets('beim Stadtwechsel steht der alte Inhalt, bis der neue da ist', (
    tester,
  ) async {
    final NotifierProvider<_Chosen, City> chosen =
        NotifierProvider<_Chosen, City>(() => _Chosen(munich));
    final _SlowVienna repository = _SlowVienna();
    final ProviderContainer container = await pumpApp(
      tester,
      chosen: chosen,
      repository: repository,
    );

    container.read(chosen.notifier).choose(vienna);
    await tester.pump();

    expect(find.byType(DiscoverStage), findsOneWidget);
    expect(row(DiscoverRowKind.themes), findsOneWidget);
    repository.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverStage), findsOneWidget);
  });

  testWidgets('ein Stadtwechsel zieht die Reihen nach', (tester) async {
    final NotifierProvider<_Chosen, City> chosen =
        NotifierProvider<_Chosen, City>(() => _Chosen(munich));
    final ProviderContainer container = await pumpApp(
      tester,
      facts: <Fact>[
        fact(1),
        fact(5, city: 'w'),
      ],
      chosen: chosen,
    );
    expect(tile(DiscoverRowKind.reading, 'story-1'), findsOneWidget);

    container.read(chosen.notifier).choose(vienna);
    await tester.pumpAndSettle();

    expect(tile(DiscoverRowKind.reading, 'story-1'), findsNothing);
    expect(tile(DiscoverRowKind.reading, 'story-5'), findsOneWidget);
    expect(tile(DiscoverRowKind.cities, 'muenchen'), findsOneWidget);
    expect(tile(DiscoverRowKind.cities, 'wien'), findsNothing);
  });

  group('Städte', () {
    testWidgets('aus dem Katalog, ohne die gewählte, mit Stadtbild', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(tile(DiscoverRowKind.cities, 'wien'), findsOneWidget);
      expect(tile(DiscoverRowKind.cities, 'muenchen'), findsNothing);
      expect(tile(DiscoverRowKind.cities, 'salzburg'), findsNothing);
      expect(
        find.descendant(
          of: tile(DiscoverRowKind.cities, 'wien'),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      await tester.dragUntilVisible(
        find.byKey(DiscoverStage.cardKey('city')),
        find.byType(PageView),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();
      expect(inStage('city', 'Wien'), findsOneWidget);
    });

    testWidgets('eine Stadt ohne Geschichten wird nicht angeboten', (
      tester,
    ) async {
      await pumpApp(
        tester,
        loadCities: () async => <City>[munich, vienna, empty],
      );

      expect(tile(DiscoverRowKind.cities, 'wien'), findsOneWidget);
      expect(tile(DiscoverRowKind.cities, 'rom'), findsNothing);
      // Auch die Bühnenkarte nimmt sie nicht.
      for (int mix = 0; mix < 2; mix++) {
        await tester.dragUntilVisible(
          find.byKey(DiscoverStage.cardKey('city')),
          find.byType(PageView),
          const Offset(-300, 0),
        );
        expect(inStage('city', 'Rom'), findsNothing);
      }
    });

    testWidgets('gibt es nirgends Geschichten, bleibt das Beispiel', (
      tester,
    ) async {
      await pumpApp(tester, facts: const <Fact>[]);

      expect(tile(DiscoverRowKind.cities, 'salzburg'), findsOneWidget);
    });
  });

  group('ohne Netz', () {
    final Finder note = find.byKey(DiscoverContentView.missingKey);

    void expectNothingOfTheThree(WidgetTester tester) {
      expect(row(DiscoverRowKind.reading), findsNothing);
      expect(row(DiscoverRowKind.cities), findsNothing);
      expect(find.byKey(DiscoverStage.cardKey('city')), findsNothing);
      expect(find.text('Regensburg'), findsNothing);
      // Der Rest der Seite steht.
      expect(row(DiscoverRowKind.themes), findsOneWidget);
      expect(find.byType(DiscoverStage), findsOneWidget);
    }

    testWidgets('scheitern die Fakten, steht eine Zeile mit „Nochmal“', (
      tester,
    ) async {
      bool isOnline = false;
      await pumpApp(
        tester,
        loadFacts: () async => isOnline
            ? <Fact>[fact(1), fact(5, city: 'w')]
            : throw StateError('kein Netz'),
      );

      expectNothingOfTheThree(tester);
      expect(
        find.descendant(
          of: note,
          matching: find.textContaining('Die Geschichten laden gerade nicht'),
        ),
        findsOneWidget,
      );

      isOnline = true;
      await tester.tap(find.byKey(DiscoverContentView.retryKey));
      await tester.pumpAndSettle();

      expect(note, findsNothing);
      expect(tile(DiscoverRowKind.reading, 'story-1'), findsOneWidget);
      expect(tile(DiscoverRowKind.cities, 'wien'), findsOneWidget);
    });

    testWidgets('lädt die Geschichte des Tages nicht, fehlt ihre Karte', (
      tester,
    ) async {
      daily.feedFailure = const DailyUnavailable();
      await pumpApp(tester, facts: <Fact>[fact(1)]);

      expect(find.byKey(DiscoverStage.cardKey('story')), findsNothing);
      expect(find.byKey(DiscoverStage.cardKey('quiz')), findsNothing);
      expect(find.byType(DiscoverStage), findsOneWidget);
      // Städte und Geschichten sind da, also keine Zeile.
      expect(note, findsNothing);
    });

    testWidgets('die Zeile steht ganz oben, vor der Bühne', (tester) async {
      await pumpApp(
        tester,
        size: const Size(390, 844),
        loadFacts: () => Future<List<Fact>>.error(StateError('kein Netz')),
      );

      final Rect line = tester.getRect(note);
      expect(
        line.top,
        greaterThanOrEqualTo(
          tester.getRect(find.byKey(DiscoverContentView.cityKey)).bottom,
        ),
      );
      expect(
        line.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(DiscoverStage)).top),
      );
    });

    testWidgets('scheitert der Katalog, ebenso', (tester) async {
      bool isOnline = false;
      await pumpApp(
        tester,
        current: null,
        loadCities: () async =>
            isOnline ? <City>[munich, vienna] : throw StateError('kein Netz'),
      );

      expectNothingOfTheThree(tester);
      expect(
        find.descendant(
          of: note,
          matching: find.textContaining('Die Städte lassen sich'),
        ),
        findsOneWidget,
      );

      isOnline = true;
      await tester.tap(find.byKey(DiscoverContentView.retryKey));
      await tester.pumpAndSettle();

      expect(note, findsNothing);
      expect(tile(DiscoverRowKind.cities, 'wien'), findsOneWidget);
    });

    testWidgets('solange geladen wird, bleibt das Beispiel', (tester) async {
      final Completer<List<Fact>> facts = Completer<List<Fact>>();
      await pumpApp(tester, loadFacts: () => facts.future);

      expect(note, findsNothing);
      expect(tile(DiscoverRowKind.reading, 'read-gates'), findsOneWidget);
      expect(tile(DiscoverRowKind.cities, 'salzburg'), findsOneWidget);
      facts.complete(const <Fact>[]);
    });
  });

  group('Geschichte des Tages', () {
    testWidgets('trägt vor der Antwort nur den Teaser', (tester) async {
      await pumpApp(tester);

      expect(inStage('story', 'Wo stand ein Elefant?'), findsOneWidget);
      expect(find.text('Der Elefant von Wien'), findsNothing);
      expect(find.byKey(DiscoverStage.cardKey('quiz')), findsNothing);
      // Die Stadt ist das Rätsel: kein Bild, das sie verrät oder vortäuscht.
      expect(
        find.descendant(
          of: find.byKey(DiscoverStage.cardKey('story')),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
    });

    testWidgets('trägt nach der Antwort den Titel', (tester) async {
      daily = FakeDailyRepository(
        feed(
          record: DailyRecord(
            storyId: 's1',
            versionId: 'v1',
            action: DailyAction.read,
            day: FakeDailyRepository.day,
          ),
        ),
      );
      await pumpApp(tester);

      expect(inStage('story', 'Der Elefant von Wien'), findsOneWidget);
    });

    testWidgets('zeigt das Bild der Stadt, wenn sie nicht das Rätsel ist', (
      tester,
    ) async {
      daily = FakeDailyRepository(
        feed(format: DailyFormat.trueFalse, cityId: 'w'),
      );
      await pumpApp(tester);

      expect(
        find.descendant(
          of: find.byKey(DiscoverStage.cardKey('story')),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
    });

    testWidgets('steht auch bei „Weiter“, und es bleibt ein Abruf', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: const DiscoverTourRoute(id: 'old-town').location,
      );

      expect(
        find.descendant(
          of: find.byKey(const Key('discover-entry-daily')),
          matching: find.text('Wo stand ein Elefant?'),
        ),
        findsOneWidget,
      );
      expect(daily.excludes, hasLength(1));
    });

    test('wird einmal geladen, auch wenn danach die Karte fragt', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            NewFeature.discover,
          }),
          discoverLiveProvider.overrideWith(discoverLiveOf),
          mapDailyInviteProvider.overrideWith(mapDailyInviteOf),
          dailyRepositoryProvider.overrideWithValue(daily),
          citiesProvider.overrideWith((ref) async => <City>[]),
          currentCityProvider.overrideWithValue(null),
          allFactsProvider.overrideWith((ref) async => <Fact>[]),
        ],
      );
      addTearDown(container.dispose);
      final ProviderSubscription<DiscoverLive> live = container.listen(
        discoverLiveProvider('de'),
        (_, _) {},
      );
      await Future<void>.delayed(Duration.zero);

      container.listen(mapDailyInviteProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);

      expect(live.read().daily!.title, 'Wo stand ein Elefant?');
      expect(daily.excludes, hasLength(1));
    });

    testWidgets('steht auch da, wenn die App mit der alten Adresse aufwacht', (
      tester,
    ) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/discover';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      final ProviderContainer container = await pumpApp(tester, stays: true);

      expect(path(container), '/map');
      expect(find.byType(MapPage), findsOneWidget);
      expect(inStage('story', 'Wo stand ein Elefant?'), findsOneWidget);
      // Karte und Blatt fragen zusammen einmal.
      expect(daily.excludes, hasLength(1));
    });
  });

  test('ohne den Schalter liest die Quelle nichts', () {
    int asked = 0;
    final ProviderContainer container = ProviderContainer(
      overrides: [
        newFeaturesProvider.overrideWithValue(<NewFeature>{}),
        discoverLiveProvider.overrideWith(discoverLiveOf),
        citiesProvider.overrideWith((ref) async {
          asked++;
          return <City>[];
        }),
        allFactsProvider.overrideWith((ref) async {
          asked++;
          return <Fact>[];
        }),
      ],
    );
    addTearDown(container.dispose);

    final DiscoverLive live = container.read(discoverLiveProvider('de'));

    expect(live.cities, isEmpty);
    expect(asked, 0);
  });

  test('die App setzt die echten Quellen ein', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        ...productionOverrides(
          preferences: InMemoryKeyValueStore(),
          passwordResetLinks: PasswordResetLinkInbox(),
        ),
        authSessionProvider.overrideWith(SignedOutSession.new),
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          NewFeature.discover,
        }),
        citiesProvider.overrideWith((ref) async => <City>[vienna]),
        currentCityProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    final ProviderSubscription<DiscoverLive> live = container.listen(
      discoverLiveProvider('de'),
      (_, _) {},
    );

    await container.read(citiesProvider.future);

    expect(live.read().cities, hasLength(1));
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('Schrift 2 auf 320 Pixel, ${language.code}', (tester) async {
      await pumpApp(
        tester,
        language: language,
        size: const Size(320, 640),
        textScale: 2,
        facts: <Fact>[
          fact(1, title: 'Donaudampfschifffahrtsgesellschaft am Hafen'),
          fact(2, picture: 'https://example.invalid/a.jpg'),
          fact(91, city: 'w'),
        ],
      );

      for (int i = 0; i < 12; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -400));
        await tester.pumpAndSettle();
      }

      expect(tester.takeException(), isNull);
      expect(row(DiscoverRowKind.cities), findsOneWidget);
    });
  }
}

/// Die gewählte Stadt, im Test umschaltbar.
class _Chosen extends Notifier<City> {
  _Chosen(this._first);

  final City _first;

  @override
  City build() => _first;

  void choose(City city) => state = city;
}

/// Antwortet für Wien erst, wenn der Test es sagt.
class _SlowVienna implements DiscoverRepository {
  final Completer<void> gate = Completer<void>();

  static const DiscoverRepository _sample = SampleDiscoverRepository();

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async {
    if (citySlug == 'wien') {
      await gate.future;
    }
    return _sample.load(citySlug: citySlug, languageCode: languageCode);
  }

  @override
  Future<List<DiscoverItem>> loadStoryNext({required String languageCode}) =>
      _sample.loadStoryNext(languageCode: languageCode);

  @override
  Future<TourDetail?> loadTour(String id, {required String languageCode}) =>
      _sample.loadTour(id, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadTopic(String id, {required String languageCode}) =>
      _sample.loadTopic(id, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) => _sample.loadDistrict(id, languageCode: languageCode);
}
