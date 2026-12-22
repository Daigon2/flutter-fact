import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/creator_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_location.dart';
import '../fake_submission_repository.dart';

/// Der Creator auf einem erfundenen Telefon (P107): Karte, Suche, Ortung und
/// Server sind Stellvertreter, alles andere ist echt.
class CreatorHarness {
  final FakeSubmissionRepository server = FakeSubmissionRepository();
  final StreamingFakeLocationService gps = StreamingFakeLocationService();
  final FakeLocationPermissionService permission =
      FakeLocationPermissionService();
  final InMemoryCreatorDraftStore store = InMemoryCreatorDraftStore();
  final FakePlaceSearch search = FakePlaceSearch();

  /// Was die Seite nach außen meldet.
  final List<String> events = <String>[];

  /// Ob die Karte fuhr (`true`) oder sprang.
  final List<bool> rides = <bool>[];

  /// Wie die Karte die Stelle nennt.
  MapSpotName? spotName;

  late MapSpotPicker picker;

  /// Die Karte beginnt hier, wenn noch kein Ort gewählt ist.
  static final MapCameraView start = cameraAt(41.9, 12.5, 13);

  static MapCameraView cameraAt(double lat, double lng, [double zoom = 17]) =>
      MapCameraView(
        center: MapPosition(latitude: lat, longitude: lng),
        zoom: zoom,
        bearing: 0,
        pitch: 0,
      );

  /// Legt einen Entwurf ab, bevor die Seite aufgeht.
  void write({
    StoryStep step = StoryStep.place,
    String title = '',
    String body = '',
    String? category,
    String source = '',
    StoryPlace? place = const StoryPlace(
      latitude: 48.1,
      longitude: 11.5,
      name: 'Klenzestraße',
    ),
  }) => unawaited(
    store.write(
      'anna',
      StoryDraft(
        step: step,
        title: title,
        body: body,
        categoryId: category,
        source: source,
        place: place,
      ).toJson(),
    ),
  );

  StoryPlace? get storedPlace =>
      StoryPlace.fromJson(store.read('anna')?['place']);

  /// Die Karte wird mit dem Finger geschoben und kommt zur Ruhe.
  Future<void> drag(WidgetTester tester, MapCameraView to) async {
    picker
      ..handleMove(to)
      ..handleIdle();
    await tester.pumpAndSettle();
  }

  void locate(double lat, double lng, {double accuracy = 12}) => gps.emit(
    DevicePosition(
      latitude: lat,
      longitude: lng,
      accuracyInMeters: accuracy,
      measuredAtUtc: DateTime.utc(2026, 12, 22),
    ),
  );

  Future<void> pump(
    WidgetTester tester, {
    Widget? child,
    String? account = 'anna',
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    double keyboard = 0,
    bool stillness = false,
    bool hasSearch = true,
    bool citiesKnown = true,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      ..viewInsets = FakeViewPadding(bottom: keyboard * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          creatorAccountProvider.overrideWith((ref) => account),
          submissionRepositoryProvider.overrideWithValue(server),
          creatorDraftStoreProvider.overrideWithValue(store),
          locationServiceProvider.overrideWithValue(gps),
          locationPermissionServiceProvider.overrideWithValue(permission),
          creatorMapStartProvider.overrideWithValue(start),
          creatorCitiesKnownProvider.overrideWithValue(citiesKnown),
          placeSearchProvider.overrideWithValue(hasSearch ? search : null),
          creatorCityAtProvider.overrideWithValue(
            (double lat, double lng) =>
                lat > 40 ? (cityId: 'muc', name: 'München') : null,
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: stillness,
            ),
            child: child!,
          ),
          onGenerateRoute: (_) => null,
          onGenerateInitialRoutes: (_) => <Route<void>>[
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('davor')),
            ),
            MaterialPageRoute<void>(
              builder: (_) => child == null ? _page() : Scaffold(body: child),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Widget _page() => CreatorPage(
    map: (MapSpotPicker p) {
      picker = p;
      return FakeSpotMap(harness: this, picker: p);
    },
    attribution: const MapAttribution(),
    preview: (StoryDraft draft) => FactStoryPreview(
      title: draft.title.trim(),
      body: draft.body.trim(),
      source: draft.source.trim(),
      categoryId: draft.categoryId,
      balloon: CreatorBalloon(
        headSize: 84,
        category: switch (draft.categoryId) {
          final String id => FactCategory.ofId(id),
          null => null,
        },
        hasGround: false,
      ),
    ),
    onClose: () => events.add('close'),
    onSignIn: () => events.add('sign-in'),
    onShowStories: () => events.add('stories'),
  );

  /// Die Zurück-Geste des Systems.
  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }
}

/// Eine Karte, die sofort da ist, wo man sie hinschickt.
class FakeSpotMap extends StatefulWidget {
  const FakeSpotMap({required this.harness, required this.picker, super.key});

  final CreatorHarness harness;
  final MapSpotPicker picker;

  @override
  State<FakeSpotMap> createState() => _FakeSpotMapState();
}

class _FakeSpotMapState extends State<FakeSpotMap> implements MapSpotDriver {
  @override
  void initState() {
    super.initState();
    widget.picker.attach(this);
  }

  @override
  Future<void> show(MapCameraView view, {required bool animated}) async {
    widget.harness.rides.add(animated);
    widget.picker
      ..handleMove(view)
      ..handleIdle();
  }

  @override
  Future<MapSpotName?> nameAt(
    MapPosition at, {
    required String languageCode,
    required bool Function() isCurrent,
  }) async => widget.harness.spotName;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.factColors.mapBg,
    child: const SizedBox.expand(),
  );
}

/// Ein Suchdienst, der antwortet, was der Test will.
class FakePlaceSearch implements PlaceSearch {
  final List<PlaceQuery> asked = <PlaceQuery>[];
  List<FoundPlace> answer = const <FoundPlace>[
    FoundPlace(
      name: 'Kloster Andechs',
      detail: 'Bergstraße 2, 82346 Andechs',
      kind: FoundPlaceKind.spot,
      latitude: 47.97444,
      longitude: 11.18313,
    ),
    FoundPlace(
      name: 'Andechs',
      detail: 'Landkreis Starnberg, Deutschland',
      kind: FoundPlaceKind.city,
      latitude: 47.9786,
      longitude: 11.1832,
    ),
  ];
  PlaceSearchFailureKind? fails;

  @override
  PlaceSearchCall find(PlaceQuery query) {
    asked.add(query);
    return _FakeCall(
      fails == null
          ? Future<List<FoundPlace>>.value(answer)
          : Future<List<FoundPlace>>.error(PlaceSearchFailure(fails!)),
    );
  }
}

class _FakeCall implements PlaceSearchCall {
  _FakeCall(this.places);

  @override
  final Future<List<FoundPlace>> places;

  @override
  void cancel() => places.ignore();
}
