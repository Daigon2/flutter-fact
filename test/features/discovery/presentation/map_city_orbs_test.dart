import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/map_city_orbs.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';

/// Die Stadtkugeln unter Zoom 11 (P65, `screen-map.jsx:3090-3118`,
/// `:3641-3675`).
const City _munich = City(
  id: CityId('m'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{'en': 'Munich'},
  countryCode: 'DE',
  center: CityPoint(latitude: 48.1351, longitude: 11.582),
);

const City _vienna = City(
  id: CityId('w'),
  slug: 'wien',
  name: 'Wien',
  names: <String, String>{'en': 'Vienna'},
  countryCode: 'AT',
  center: CityPoint(latitude: 48.2082, longitude: 16.3738),
);

/// Ohne Mittelpunkt: keine Kugel, wohin sollte sie fliegen.
const City _dachau = City(id: CityId('d'), slug: 'dachau', name: 'Dachau');

void main() {
  setUpAll(loadAppFonts);

  group('Die Regeln', () {
    test('sichtbar nur unter Zoom 11, der Grenze der Ballons', () {
      expect(cityOrbMaxZoom, factOverlayMinZoom);
      expect(cityOrbsShownAt(10.99), isTrue);
      expect(cityOrbsShownAt(11), isFalse);
      expect(cityOrbsShownAt(14), isFalse);
    });

    test('Größe nach Zahl der Geschichten, `:3095-3096`', () {
      expect(cityOrbSizeFor(1), (diameter: 50.0, fontSize: 18.0));
      expect(cityOrbSizeFor(99), (diameter: 50.0, fontSize: 18.0));
      expect(cityOrbSizeFor(100), (diameter: 58.0, fontSize: 20.0));
      expect(cityOrbSizeFor(199), (diameter: 58.0, fontSize: 20.0));
      expect(cityOrbSizeFor(200), (diameter: 64.0, fontSize: 22.0));
    });

    test(
      'eine Kugel je Stadt mit Mittelpunkt und mindestens einer Geschichte',
      () {
        final List<CityOrb> orbs = cityOrbsOf(<CityOverviewEntry>[
          const CityOverviewEntry(city: _munich, storyCount: 120),
          const CityOverviewEntry(city: _vienna, storyCount: 0),
          const CityOverviewEntry(city: _dachau, storyCount: 7),
          const CityOverviewEntry(city: _vienna, storyCount: null),
        ], languageCode: 'en');

        expect(orbs, hasLength(1));
        expect(orbs.single.slug, 'muenchen');
        expect(orbs.single.name, 'Munich');
        expect(orbs.single.flag, '🇩🇪');
        expect(orbs.single.count, 120);
        expect(
          orbs.single.position,
          const MapPosition(latitude: 48.1351, longitude: 11.582),
        );
      },
    );
  });

  group('Auf der Karte', () {
    late _FakeMapHost host;
    setUp(() => host = _FakeMapHost());
    tearDown(() async => host.close());

    Future<ProviderContainer> pump(
      WidgetTester tester, {
      List<CityOverviewEntry> entries = const <CityOverviewEntry>[
        CityOverviewEntry(city: _munich, storyCount: 120),
        CityOverviewEntry(city: _vienna, storyCount: 1),
      ],
      ThemeData? theme,
      bool disableAnimations = false,
      AppLanguage language = AppLanguage.de,
    }) async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          mapHostProvider.overrideWithValue(host),
          cityOverviewProvider.overrideWithValue(
            AsyncValue<List<CityOverviewEntry>>.data(entries),
          ),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: theme ?? FactTheme.light(),
            // Nur den Schalter ändern, Skalierungsfaktor 3 bleibt.
            home: Builder(
              builder: (BuildContext context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: disableAnimations),
                child: const Stack(
                  fit: StackFit.expand,
                  children: <Widget>[MapCityOrbs()],
                ),
              ),
            ),
          ),
        ),
      );
      return container;
    }

    Future<void> cameraAt(WidgetTester tester, double zoom) async {
      host.emit(
        MapCameraView(
          center: const MapPosition(latitude: 48.5, longitude: 12),
          zoom: zoom,
          bearing: 0,
          pitch: 0,
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('über Zoom 11 nichts und keine Projektion', (tester) async {
      host.projectionAnswer = _twoPoints;
      await pump(tester);
      await cameraAt(tester, 13);

      expect(find.byType(CityOrbView), findsNothing);
      expect(host.projected, isEmpty);
    });

    testWidgets('unter Zoom 11 je Stadt Kugel, Zahl, Flagge und Name', (
      tester,
    ) async {
      host.projectionAnswer = _twoPoints;
      await pump(tester);
      await cameraAt(tester, 8);

      expect(find.byType(CityOrbView), findsNWidgets(2));
      expect(find.text('120'), findsOneWidget);
      expect(find.text('🇩🇪 München'), findsOneWidget);
      expect(find.text('🇦🇹 Wien'), findsOneWidget);
      // Die Mitte des Elements sitzt auf der Stadt, `anchor: 'center'`:
      // Gerätepixel 300 / 600 bei Faktor 3 sind logisch 100 / 200.
      final Rect munich = tester.getRect(
        find.byKey(const ValueKey<String>('city-orb-muenchen')),
      );
      expect(munich.center.dx, closeTo(100, 0.5));
      expect(munich.center.dy, closeTo(200, 0.5));
    });

    testWidgets('kommt die Städteliste erst nach dem Herauszoomen, stehen '
        'die Kugeln dann da', (tester) async {
      host.projectionAnswer = _twoPoints;
      final ProviderContainer container = ProviderContainer(
        overrides: [
          mapHostProvider.overrideWithValue(host),
          cityOverviewProvider.overrideWith((ref) => ref.watch(_lateEntries)),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: FactTheme.light(),
            home: const Stack(
              fit: StackFit.expand,
              children: <Widget>[MapCityOrbs()],
            ),
          ),
        ),
      );
      await cameraAt(tester, 8);
      expect(find.byType(CityOrbView), findsNothing);

      container.read(_lateEntries.notifier).arrive(const <CityOverviewEntry>[
        CityOverviewEntry(city: _munich, storyCount: 120),
        CityOverviewEntry(city: _vienna, storyCount: 1),
      ]);
      await tester.pump();
      await tester.pump();

      expect(find.byType(CityOrbView), findsNWidgets(2));
    });

    testWidgets('wieder hineingezoomt verschwinden sie', (tester) async {
      host.projectionAnswer = _twoPoints;
      await pump(tester);
      await cameraAt(tester, 8);
      await cameraAt(tester, 12);

      expect(find.byType(CityOrbView), findsNothing);
    });

    testWidgets('ein Tipp fliegt in die Stadt', (tester) async {
      host.projectionAnswer = _twoPoints;
      final ProviderContainer container = await pump(tester);
      await cameraAt(tester, 8);

      await tester.tap(find.text('🇦🇹 Wien'));

      final MapFlightRequest? flight = container.read(mapFlightRequestProvider);
      expect(flight, isA<MapFlightToPlace>());
      expect(
        flight!.position,
        const MapPosition(latitude: 48.2082, longitude: 16.3738),
      );
    });

    testWidgets('die Kugel atmet, außer bei „Bewegung reduzieren“', (
      tester,
    ) async {
      host.projectionAnswer = _twoPoints;
      await pump(tester);
      await cameraAt(tester, 8);
      expect(tester.hasRunningAnimations, isTrue);

      await pump(tester, disableAnimations: true);
      await cameraAt(tester, 8);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('Vorlesetext nennt Stadt, Zahl und Ziel', (tester) async {
      host.projectionAnswer = _twoPoints;
      await pump(tester, language: AppLanguage.en);
      await cameraAt(tester, 8);

      expect(
        find.bySemanticsLabel('Vienna, 1 story. Tap to fly there'),
        findsOneWidget,
      );
    });

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('$name: Kontrast und Tippflächen', (tester) async {
        host.projectionAnswer = _twoPoints;
        await pump(tester, theme: theme(), disableAnimations: true);
        await cameraAt(tester, 8);
        await expectMeetsGuidelines(tester);
      });
    }
  });
}

/// München bei 300 / 600, Wien bei 900 / 600 Gerätepixeln.
const List<MapScreenPoint?> _twoPoints = <MapScreenPoint?>[
  MapScreenPoint(
    xInScreenPixels: 300,
    yInScreenPixels: 600,
    isInFrontOfCamera: true,
  ),
  MapScreenPoint(
    xInScreenPixels: 900,
    yInScreenPixels: 600,
    isInFrontOfCamera: true,
  ),
];

class _FakeMapHost implements MapHost {
  @override
  Stream<MapPosition> get longPresses => const Stream<MapPosition>.empty();

  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();

  MapCameraView? _camera;

  void emit(MapCameraView view) {
    _camera = view;
    _cameras.add(view);
  }

  Future<void> close() => _cameras.close();

  @override
  bool get followsUser => true;

  @override
  MapCameraView? get camera => _camera;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  @override
  Stream<void> get cameraFreedByUser => const Stream<void>.empty();

  @override
  MapViewport? get viewport => null;

  @override
  Stream<MapOverlayGroupTap> get groupTaps => const Stream.empty();

  @override
  Stream<MapOverlayPointTap> get pointTaps => const Stream.empty();

  @override
  void submitIntent(MapCameraIntent intent) {}

  @override
  void registerOverlayImages(List<MapOverlayImage> images) {}

  @override
  void setOverlay(MapOverlay overlay) {}

  @override
  void removeOverlay(String overlayId) {}

  @override
  void setRouteLine(MapRouteLine line) {}

  @override
  void removeRouteLine(String lineId) {}

  final List<List<MapPosition>> projected = <List<MapPosition>>[];

  List<MapScreenPoint?>? projectionAnswer;

  @override
  Future<List<MapScreenPoint?>> projectToScreen(List<MapPosition> positions) {
    projected.add(positions);
    return Future<List<MapScreenPoint?>>.value(
      projectionAnswer ?? List<MapScreenPoint?>.filled(positions.length, null),
    );
  }
}

/// Eine Liste, die erst auf Zuruf kommt.
final NotifierProvider<_LateEntries, AsyncValue<List<CityOverviewEntry>>>
_lateEntries =
    NotifierProvider<_LateEntries, AsyncValue<List<CityOverviewEntry>>>(
      _LateEntries.new,
    );

class _LateEntries extends Notifier<AsyncValue<List<CityOverviewEntry>>> {
  @override
  AsyncValue<List<CityOverviewEntry>> build() =>
      const AsyncValue<List<CityOverviewEntry>>.loading();

  void arrive(List<CityOverviewEntry> entries) =>
      state = AsyncValue<List<CityOverviewEntry>>.data(entries);
}
