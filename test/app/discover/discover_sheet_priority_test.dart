import 'dart:math' as math;

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/kiosk/kiosk_nudge_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_invite.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_card.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_circle.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/fake_location.dart';
import '../../support/recording_map_host.dart';

/// Auf der Karte liegt unten nie mehr als eine Sache (P173, S4).
void main() {
  setUpAll(loadAppFonts);

  const MapPosition home = MapPosition(latitude: 48.1374, longitude: 11.5755);
  const City munich = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
    countryCode: 'DE',
    center: CityPoint(latitude: 48.1374, longitude: 11.5755),
  );
  final MapDailyInvite invite = MapDailyInvite(
    headline: 'Die Geschichte von heute',
    eligible: true,
    day: DateTime.utc(2026, 12, 29),
  );

  MapPosition northOf(double meters) => MapPosition(
    latitude: home.latitude + meters * 180 / (math.pi * 6371000),
    longitude: home.longitude,
  );

  final Finder sheet = find.byKey(DiscoverSheet.surfaceKey);
  final Finder pill = find.byKey(DiscoverSheet.pillKey);
  final Finder card = find.byType(FactTeaserCard);
  final Finder credit = find.byType(MapAttribution);

  late RecordingMapHost host;
  late StreamingFakeLocationService location;
  late ProviderContainer container;
  final List<String> platformCalls = <String>[];

  setUp(() {
    host = RecordingMapHost();
    location = StreamingFakeLocationService();
    platformCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call.method);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
  });

  bool leftTheApp() => platformCalls.contains('SystemNavigator.pop');

  tearDown(() => location.close());

  /// Die Karte zum Sammeln bewegt sich ohne Ende, deshalb feste Schritte.
  Future<void> rest(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> locate(
    WidgetTester tester,
    double metersNorth, {
    double? speed,
  }) async {
    final MapPosition at = northOf(metersNorth);
    location.emit(
      DevicePosition(
        latitude: at.latitude,
        longitude: at.longitude,
        accuracyInMeters: 5,
        measuredAtUtc: DateTime.utc(2026, 12, 29, 12),
        speedInMetersPerSecond: speed,
      ),
    );
    await rest(tester);
  }

  /// Die App mit einem Fakt am Ursprung. Der Nutzer steht [userAt] Meter
  /// nördlich davon.
  Future<void> pumpApp(
    WidgetTester tester, {
    bool isOn = true,
    double userAt = 400,
    MapDailyInvite? daily,
    double textScale = 1,
    double? secondAt,
    List<Override> more = const <Override>[],
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final DateTime now = DateTime(2026, 12, 29, 12);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: <Override>[
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (isOn) NewFeature.discover,
          }),
          discoverRepositoryProvider.overrideWithValue(
            const SampleDiscoverRepository(),
          ),
          discoverMixStoreProvider.overrideWithValue(
            InMemoryDiscoverMixStore(DiscoverMix(number: 0, seenAt: now)),
          ),
          discoverClockProvider.overrideWithValue(() => now),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith(
            (ref) async => <Fact>[
              const Fact(
                id: FactId(7),
                categoryId: 'hist',
                content: FactText(title: 'Alter Peter', category: 'Geschichte'),
                coordinates: FactCoordinates(
                  latitude: 48.1374,
                  longitude: 11.5755,
                ),
              ),
              if (secondAt != null)
                Fact(
                  id: const FactId(8),
                  categoryId: 'hist',
                  content: const FactText(
                    title: 'Altes Rathaus',
                    category: 'Geschichte',
                  ),
                  coordinates: FactCoordinates(
                    latitude: northOf(secondAt).latitude,
                    longitude: home.longitude,
                  ),
                ),
            ],
          ),
          factOverlayProvider.overrideWith(
            (ref) async => MapOverlay(
              id: factOverlayId,
              points: <MapOverlayPoint>[
                MapOverlayPoint(
                  id: '7',
                  position: home,
                  styleId: factBalloonStyleId('hist', factNotCollectedState),
                  state: factNotCollectedState,
                ),
                if (secondAt != null)
                  MapOverlayPoint(
                    id: '8',
                    position: northOf(secondAt),
                    styleId: factBalloonStyleId('hist', factNotCollectedState),
                    state: factNotCollectedState,
                  ),
              ],
            ),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
          citiesProvider.overrideWith((ref) async => const <City>[munich]),
          mapHostProvider.overrideWithValue(host),
          locationServiceProvider.overrideWithValue(location),
          locationPermissionServiceProvider.overrideWithValue(
            FakeLocationPermissionService(),
          ),
          mapDailyInviteProvider.overrideWithValue(daily),
          ...more,
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(tester.element(find.byType(FactApp)));
    host.look(host.camera!);
    await tester.pumpAndSettle();
    await locate(tester, userAt);
  }

  Future<void> tapBalloon(WidgetTester tester) async {
    host.tap(
      const MapOverlayPointTap(
        overlayId: factOverlayId,
        pointId: '7',
        position: home,
      ),
    );
    await rest(tester);
  }

  Future<void> closeCard(WidgetTester tester) async {
    await tester.drag(card, const Offset(0, 80));
    await tester.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, SheetStage wanted) async {
    container.read(discoverSheetStageProvider.notifier).show(wanted);
    await tester.pumpAndSettle();
  }

  double scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(DiscoverSheet, skipOffstage: false),
              matching: find.byType(Scrollable, skipOffstage: false),
              skipOffstage: false,
            )
            .first,
      )
      .position
      .pixels;

  group('die Karte unten', () {
    testWidgets('Ballon antippen blendet das Blatt aus, Schließen holt es in '
        'alter Höhe und Rollstelle zurück', (tester) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);
      await tester.drag(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      final double before = scrolled(tester);
      final double top = tester.getTopLeft(sheet).dy;
      expect(before, greaterThan(100));

      await tapBalloon(tester);

      expect(card, findsOneWidget);
      expect(sheet, findsNothing);
      // Es bleibt im Baum.
      expect(find.byType(DiscoverSheet, skipOffstage: false), findsOneWidget);

      await closeCard(tester);

      expect(card, findsNothing);
      expect(tester.getTopLeft(sheet).dy, top);
      expect(scrolled(tester), before);
      expect(container.read(discoverSheetStageProvider), SheetStage.full);
    });

    for (final SheetStage before in SheetStage.values) {
      testWidgets('Zurück schließt erst sie, das Blatt kommt '
          '${before.name} wieder', (tester) async {
        await pumpApp(tester);
        await show(tester, before);
        await tapBalloon(tester);
        expect(card, findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(card, findsNothing);
        expect(sheet, findsOneWidget);
        expect(container.read(discoverSheetStageProvider), before);
        expect(leftTheApp(), isFalse);
      });
    }

    testWidgets('Zurück neben einer Geschichte: sie bleibt zu, das nächste '
        'Zurück verlässt die App', (tester) async {
      await pumpApp(tester, userAt: 20);
      expect(card, findsOneWidget);

      await tester.binding.handlePopRoute();
      await rest(tester);
      expect(card, findsNothing);
      expect(leftTheApp(), isFalse);

      await locate(tester, 21);
      expect(card, findsNothing);

      await tester.binding.handlePopRoute();
      await rest(tester);
      expect(leftTheApp(), isTrue);
    });

    testWidgets('Zurück nimmt auch den gezeigten Weg weg', (tester) async {
      await pumpApp(tester);
      await tapBalloon(tester);
      container
          .read(factWayProvider.notifier)
          .show(FactWay(factId: '7', target: home, style: _style));
      await rest(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(container.read(factWayProvider), isNull);
      expect(sheet, findsOneWidget);
      expect(leftTheApp(), isFalse);
    });

    testWidgets('ohne den Schalter verlässt Zurück die App wie bisher', (
      tester,
    ) async {
      await pumpApp(tester, isOn: false);
      await tapBalloon(tester);

      await tester.binding.handlePopRoute();
      await rest(tester);

      expect(leftTheApp(), isTrue);
    });

    testWidgets('ohne Fakt in der Nähe liegt unten nur das Blatt', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.byType(FactNextPill), findsNothing);
      expect(card, findsNothing);
      expect(sheet, findsOneWidget);
    });

    testWidgets('eine Geschichte in Sammelweite geht vor', (tester) async {
      // Schon beim Start daneben: die Karte steht, nichts springt auf.
      await pumpApp(tester, userAt: 20);

      expect(card, findsOneWidget);
      expect(sheet, findsNothing);

      await locate(tester, 400);

      expect(card, findsNothing);
      expect(sheet, findsOneWidget);
    });

    testWidgets('während des Sammelns bleibt das Blatt weg', (tester) async {
      await pumpApp(tester);

      // Ab 18 Metern sammelt es von selbst.
      final MapPosition at = northOf(10);
      location.emit(
        DevicePosition(
          latitude: at.latitude,
          longitude: at.longitude,
          accuracyInMeters: 5,
          measuredAtUtc: DateTime.utc(2026, 12, 29, 13),
        ),
      );
      for (int i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(container.read(collectedFactsProvider), isNotEmpty);
      expect(sheet, findsNothing);
      await rest(tester);
    });

    testWidgets('der Tageskreis und die Karte „Heute“ entfallen, die '
        'Geschichte steht im Blatt', (tester) async {
      await pumpApp(tester, daily: invite);

      expect(find.byType(MapDailyCircle), findsNothing);
      expect(find.byType(MapDailyCard), findsNothing);
      expect(find.byType(FactNextPill), findsNothing);
      expect(sheet, findsOneWidget);

      final Finder story = find.byKey(DiscoverStage.cardKey('story'));
      expect(story.hitTestable(), findsOneWidget);
      await tester.tap(story);
      await tester.pumpAndSettle();
      expect(find.byType(DailyPage), findsOneWidget);
    });
  });

  group('die Karte in Sammelweite ist keine Sackgasse', () {
    final Finder cross = find.byKey(FactTeaserCard.collapseTargetKey);

    Future<void> closeByCross(WidgetTester tester) async {
      await tester.tap(cross);
      await rest(tester);
    }

    testWidgets('das Kreuz schließt sie, das Blatt steht wie vorher', (
      tester,
    ) async {
      await pumpApp(tester);
      await show(tester, SheetStage.full);
      await tester.drag(
        find.byKey(DiscoverContentView.cityKey),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      final double before = scrolled(tester);
      final double top = tester.getTopLeft(sheet).dy;

      await locate(tester, 30);
      expect(card, findsOneWidget);
      final SemanticsHandle semantics = tester.ensureSemantics();
      expect(find.semantics.byLabel('Schließen'), findsOne);
      semantics.dispose();

      await closeByCross(tester);

      expect(card, findsNothing);
      expect(tester.getTopLeft(sheet).dy, top);
      expect(scrolled(tester), before);
    });

    testWidgets('Wegwischen schließt sie auch', (tester) async {
      await pumpApp(tester, userAt: 30);

      await tester.drag(card, const Offset(0, 80));
      await rest(tester);

      expect(card, findsNothing);
      expect(sheet, findsOneWidget);
    });

    testWidgets('bleibt zu, auch wenn die Ortung am Rand zittert', (
      tester,
    ) async {
      await pumpApp(tester, userAt: 30);
      await closeByCross(tester);

      for (final double meters in <double>[45, 55, 48, 59, 30]) {
        await locate(tester, meters);
        expect(card, findsNothing, reason: '$meters');
        expect(sheet, findsOneWidget, reason: '$meters');
      }
    });

    testWidgets('kommt wieder, wenn man sie klar verlassen hatte', (
      tester,
    ) async {
      await pumpApp(tester, userAt: 30);
      await closeByCross(tester);

      await locate(tester, 70);
      await locate(tester, 30);

      expect(card, findsOneWidget);
      expect(sheet, findsNothing);
    });

    testWidgets('eine andere Geschichte in Reichweite darf erscheinen', (
      tester,
    ) async {
      await pumpApp(tester, userAt: 30, secondAt: 70);
      await closeByCross(tester);

      // Die zweite ist 40 Meter weg.
      expect(card, findsOneWidget);
      await closeByCross(tester);

      expect(card, findsNothing);
      expect(sheet, findsOneWidget);
    });

    testWidgets('ein Tipp auf den Ballon öffnet sie immer', (tester) async {
      await pumpApp(tester);
      // Zu schnell: in Reichweite, der Tipp sammelt nicht.
      await locate(tester, 30, speed: 5);
      await closeByCross(tester);
      expect(card, findsNothing);

      await tapBalloon(tester);

      expect(card, findsOneWidget);
      expect(sheet, findsNothing);
      await closeByCross(tester);
      expect(sheet, findsOneWidget);
    });

    testWidgets('ohne den Schalter bleibt sie ohne Kreuz und lässt sich '
        'nicht wegwischen', (tester) async {
      await pumpApp(tester, isOn: false, userAt: 30);

      expect(card, findsOneWidget);
      expect(cross, findsNothing);
      await tester.drag(card, const Offset(0, 80));
      await rest(tester);
      expect(card, findsOneWidget);
    });
  });

  group('andere Lagen', () {
    final Map<String, Override Function(Provider<bool> flag)> lagen =
        <String, Override Function(Provider<bool>)>{
          'der einmalige Hinweis': (flag) =>
              kioskNudgeOnMapProvider.overrideWith((ref) => ref.watch(flag)),
          'das Planen': (flag) =>
              mapIsPlanningTourProvider.overrideWith((ref) => ref.watch(flag)),
          'ein Rundgang': (flag) =>
              tourUnderwayProvider.overrideWith((ref) => ref.watch(flag)),
          'eine Jagd': (flag) =>
              huntRunningProvider.overrideWith((ref) => ref.watch(flag)),
          'eine Runde mit Freunden': (flag) =>
              groupRoundRunningProvider.overrideWith((ref) => ref.watch(flag)),
        };

    for (final MapEntry<String, Override Function(Provider<bool>)> lage
        in lagen.entries) {
      testWidgets('${lage.key} blendet das Blatt aus, danach steht es wie '
          'vorher', (tester) async {
        final NotifierProvider<_Flag, bool> flag =
            NotifierProvider<_Flag, bool>(_Flag.new);
        final Provider<bool> read = Provider<bool>((ref) => ref.watch(flag));
        await pumpApp(tester, more: <Override>[lage.value(read)]);
        final double top = tester.getTopLeft(sheet).dy;

        container.read(flag.notifier).set(true);
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(pill, findsNothing);

        container.read(flag.notifier).set(false);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(sheet).dy, top);
      });
    }

    testWidgets('ein Weg zum Ziel blendet das Blatt aus', (tester) async {
      await pumpApp(tester);
      await tapBalloon(tester);
      // „Weg zeigen“ liegt auf der Karte, die Karte unten ist zu.
      container
          .read(factWayProvider.notifier)
          .show(FactWay(factId: '7', target: home, style: _style));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('das Tutorial stellt klein, danach gilt wieder die alte '
        'Stufe', (tester) async {
      final NotifierProvider<_Flag, bool> flag = NotifierProvider<_Flag, bool>(
        _Flag.new,
      );
      await pumpApp(
        tester,
        more: <Override>[
          tutorialDueProvider.overrideWith((ref) => ref.watch(flag)),
        ],
      );
      final double medium = tester.getTopLeft(sheet).dy;

      container.read(flag.notifier).set(true);
      await tester.pumpAndSettle();

      expect(pill, findsOneWidget);
      expect(tester.getTopLeft(sheet).dy, greaterThan(medium));
      expect(container.read(discoverSheetStageProvider), SheetStage.medium);

      container.read(flag.notifier).set(false);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(sheet).dy, medium);
    });
  });

  group('der Kartennachweis', () {
    for (final double textScale in <double>[1, 2]) {
      testWidgets('sitzt klein über der Pille, mittel an der Blattkante, '
          'Schrift $textScale', (tester) async {
        await pumpApp(tester, textScale: textScale);

        final double edge = tester.getTopLeft(sheet).dy;
        expect(tester.getRect(credit).bottom, lessThanOrEqualTo(edge));
        expect(tester.getRect(credit).bottom, greaterThan(edge - 12));

        await show(tester, SheetStage.small);
        final double pillTop = tester.getTopLeft(pill).dy;
        expect(tester.getRect(credit).bottom, lessThanOrEqualTo(pillTop));
        expect(tester.getRect(credit).bottom, greaterThan(pillTop - 16));

        await show(tester, SheetStage.medium);
        expect(tester.getRect(credit).bottom, lessThanOrEqualTo(edge));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('bleibt auch beim Ziehen nicht unter dem Blatt stehen', (
      tester,
    ) async {
      await pumpApp(tester);
      final TestGesture finger = await tester.startGesture(
        tester.getCenter(find.byKey(DiscoverSheet.gripKey)),
      );
      for (int i = 0; i < 5; i++) {
        await finger.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 16));

      expect(
        tester.getRect(credit).bottom,
        lessThanOrEqualTo(tester.getTopLeft(sheet).dy),
      );
      await finger.up();
      await tester.pumpAndSettle();
    });
  });

  group('die Einladung zur Stadt', () {
    List<Override> newcomer() => <Override>[
      positionCityProvider.overrideWithValue(munich),
      tutorialNewcomerProvider.overrideWithBuild((_, _) => true),
      mapSettledProvider.overrideWithBuild((_, _) => true),
    ];

    Future<void> wait(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }

    testWidgets('kommt nicht, solange das Blatt voll ist, danach schon', (
      tester,
    ) async {
      await pumpApp(tester, more: newcomer());
      await show(tester, SheetStage.full);
      await wait(tester);
      expect(find.byType(CityIntroInvite), findsNothing);

      await show(tester, SheetStage.medium);
      await wait(tester);
      expect(find.byType(CityIntroInvite), findsOneWidget);

      // Auch eine stehende Einladung liegt nie über dem vollen Blatt.
      await show(tester, SheetStage.full);
      expect(find.byType(CityIntroInvite), findsNothing);
    });
  });

  group('ohne den Schalter', () {
    testWidgets('stehen Tageskreis und Pille wie vorher', (tester) async {
      await pumpApp(tester, isOn: false);

      expect(find.byType(DiscoverSheet, skipOffstage: false), findsNothing);
      expect(find.byType(FactNextPill), findsOneWidget);
      // Knapp über der Leiste, wie vorher.
      expect(tester.getRect(credit).bottom, greaterThan(844 - 120));
    });

    testWidgets('steht auch die Geschichte des Tages wie vorher', (
      tester,
    ) async {
      await pumpApp(tester, isOn: false, daily: invite);

      expect(find.byType(MapDailyCircle), findsOneWidget);
      expect(
        find.byType(MapDailyCard).evaluate().length +
            find.byType(FactNextPill).evaluate().length,
        1,
      );
    });

    testWidgets('kommt die Einladung unabhängig von der Stufe', (tester) async {
      await pumpApp(
        tester,
        isOn: false,
        more: <Override>[
          positionCityProvider.overrideWithValue(munich),
          tutorialNewcomerProvider.overrideWithBuild((_, _) => true),
          mapSettledProvider.overrideWithBuild((_, _) => true),
        ],
      );
      await show(tester, SheetStage.full);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(find.byType(CityIntroInvite), findsOneWidget);
    });
  });
}

final FactCategoryStyle _style = unknownFactCategoryStyle;

class _Flag extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}
