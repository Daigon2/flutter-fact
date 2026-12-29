import 'dart:async';
import 'dart:ui' as ui;

import 'package:fact_app/app/routing/swipe_back.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/creator_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/fake_location.dart';
import '../fake_photos.dart';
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

  /// Fotos (P127): `null` heißt Schalter aus, wie ab Werk. Siehe [withPhotos].
  FakePhotoPreparer? preparer;
  final FakePhotoSource camera = FakePhotoSource();
  final FakePhotoFiles files = FakePhotoFiles();
  late final FakeSubmissionPhotoRepository photos =
      FakeSubmissionPhotoRepository(server);

  /// Schaltet Fotos ein. [picture] ist das Bild, das Kamera und Auswahl liefern.
  void withPhotos(ui.Image picture, {int width = 1600, int height = 1200}) =>
      preparer = FakePhotoPreparer(picture, width: width, height: height);

  /// Der Satz unter dem Suchfeld, der den Suchdienst nennt (P109).
  String searchCredit = photonCreditKey;

  /// Was die Seite nach außen meldet.
  final List<String> events = <String>[];

  /// Ob die Karte fuhr (`true`) oder sprang.
  final List<bool> rides = <bool>[];

  /// Wie spät es ist.
  DateTime now = DateTime.utc(2026, 12, 22, 12);

  /// Wer angemeldet ist, siehe [signIn].
  String? who;

  /// Meldet jemanden an oder ab, während die Seite offen ist.
  Future<void> signIn(WidgetTester tester, String? account) async {
    who = account;
    ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).last),
    ).invalidate(creatorAccountProvider);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Der eigene Benutzername.
  AsyncValue<String?> username = const AsyncData<String?>('anna_9');

  /// Woher die erschienenen Fakten kommen, `null` ohne Netz.
  FactRepository? facts;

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
    bool isNamed = false,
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
        showsAuthorName: isNamed,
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
    CreatorEntry? entry,
    MapHost? host,
    bool isRouted = false,
    bool isNormalPage = false,
  }) async {
    who = account;
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      ..viewInsets = FakeViewPadding(bottom: keyboard * 3);
    addTearDown(tester.view.reset);
    Widget scaled(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: stillness,
      ),
      child: child!,
    );
    final Widget shown = child == null ? _page() : Scaffold(body: child);
    // Dialoge schließen mit `context.pop()` (ADR-004) und brauchen den Router.
    final GoRouter? router = isRouted
        ? GoRouter(
            routes: <RouteBase>[GoRoute(path: '/', builder: (_, _) => shown)],
          )
        : null;
    if (router != null) {
      addTearDown(router.dispose);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          creatorAccountProvider.overrideWith((ref) => who),
          creatorEntryProvider.overrideWith(() => _FirstEntry(entry)),
          creatorClockProvider.overrideWithValue(() => now),
          creatorPhotosAreOnProvider.overrideWithValue(preparer != null),
          submissionPhotoRepositoryProvider.overrideWithValue(photos),
          photoFilesProvider.overrideWithValue(files),
          photoSourceProvider.overrideWithValue(camera),
          if (preparer case final FakePhotoPreparer preparer)
            photoPreparerProvider.overrideWithValue(preparer),
          creatorPhotoSettingsProvider.overrideWithValue(
            () async => events.add('settings'),
          ),
          if (host != null) mapHostProvider.overrideWithValue(host),
          submissionRepositoryProvider.overrideWithValue(server),
          creatorUsernameProvider.overrideWithValue(username),
          if (facts case final FactRepository facts)
            factRepositoryProvider.overrideWithValue(facts),
          creatorDraftStoreProvider.overrideWithValue(store),
          locationServiceProvider.overrideWithValue(gps),
          locationPermissionServiceProvider.overrideWithValue(permission),
          creatorMapStartProvider.overrideWithValue(start),
          creatorCitiesKnownProvider.overrideWithValue(citiesKnown),
          placeSearchProvider.overrideWithValue(hasSearch ? search : null),
          placeSearchCreditProvider.overrideWithValue(searchCredit),
          creatorCityAtProvider.overrideWithValue(
            (double lat, double lng) =>
                lat > 40 ? (cityId: 'muc', name: 'München') : null,
          ),
        ],
        child: isNormalPage
            // Wie in der App (P169): die Seite mit Übergang und Zurückwischen.
            ? MaterialApp(
                theme: theme ?? FactTheme.light(),
                builder: scaled,
                home: Navigator(
                  pages: <Page<void>>[
                    const MaterialPage<void>(
                      child: Scaffold(body: Text('davor')),
                    ),
                    NormalPage(isStill: false, child: shown),
                  ],
                  onDidRemovePage: (_) {},
                ),
              )
            : router == null
            ? MaterialApp(
                theme: theme ?? FactTheme.light(),
                builder: scaled,
                onGenerateRoute: (_) => null,
                onGenerateInitialRoutes: (_) => <Route<void>>[
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('davor')),
                  ),
                  MaterialPageRoute<void>(builder: (_) => shown),
                ],
              )
            : MaterialApp.router(
                theme: theme ?? FactTheme.light(),
                builder: scaled,
                routerConfig: router,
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
    preview: (StoryDraft draft, String? author) => FactStoryPreview(
      author: author,
      title: draft.title.trim(),
      body: draft.body.trim(),
      source: draft.source.trim(),
      categoryId: draft.categoryId,
      picture: switch (draft.photo?.file) {
        final String file when preparer != null => CreatorPhotoPicture(file),
        _ => null,
      },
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

class _FirstEntry extends CreatorEntries {
  _FirstEntry(this.first);

  final CreatorEntry? first;

  @override
  CreatorEntry? build() => first;
}

/// Eine Hauptkarte, auf die man lange drücken kann. Ein Grad ist
/// [pointsPerDegree] Punkte, die Mitte liegt bei 200 | 400.
class FakePressMap implements MapHost {
  FakePressMap({this.zoom = 16});

  static const double pointsPerDegree = 1000;
  double zoom;
  double latitude = 48.1;
  double longitude = 11.5;

  final StreamController<MapPosition> _presses =
      StreamController<MapPosition>.broadcast();
  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();
  final StreamController<MapOverlayPointTap> _taps =
      StreamController<MapOverlayPointTap>.broadcast();
  final StreamController<MapOverlayGroupTap> _groups =
      StreamController<MapOverlayGroupTap>.broadcast();

  Future<void> press(
    WidgetTester tester, {
    double latitude = 48.1,
    double longitude = 11.5,
  }) async {
    _presses.add(MapPosition(latitude: latitude, longitude: longitude));
    await tester.pumpAndSettle();
  }

  Future<void> tapFact(WidgetTester tester) => tapPoint(tester, '7');

  Future<void> tapPoint(
    WidgetTester tester,
    String id, {
    String overlay = 'discovery.facts',
  }) async {
    _taps.add(
      MapOverlayPointTap(
        overlayId: overlay,
        pointId: id,
        position: const MapPosition(latitude: 48.1, longitude: 11.5),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapCluster(WidgetTester tester) async {
    _groups.add(
      const MapOverlayGroupTap(
        overlayId: 'discovery.facts',
        position: MapPosition(latitude: 48.1, longitude: 11.5),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> moveTo(
    WidgetTester tester, {
    double? latitude,
    double? zoom,
  }) async {
    this.latitude = latitude ?? this.latitude;
    this.zoom = zoom ?? this.zoom;
    _cameras.add(camera);
    await tester.pumpAndSettle();
  }

  @override
  MapCameraView get camera =>
      CreatorHarness.cameraAt(latitude, longitude, zoom);

  @override
  Stream<MapPosition> get longPresses => _presses.stream;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  @override
  Stream<MapOverlayPointTap> get pointTaps => _taps.stream;

  @override
  Stream<MapOverlayGroupTap> get groupTaps => _groups.stream;

  /// Im Geräteraster, wie das SDK: das Telefon hat Faktor 3.
  @override
  Future<List<MapScreenPoint?>> projectToScreen(
    List<MapPosition> positions,
  ) async {
    projections++;
    return <MapScreenPoint?>[
      for (final MapPosition p in positions)
        MapScreenPoint(
          xInScreenPixels:
              (200 + (p.longitude - longitude) * pointsPerDegree) * 3,
          yInScreenPixels:
              (400 - (p.latitude - latitude) * pointsPerDegree) * 3,
          isInFrontOfCamera: true,
        ),
    ];
  }

  /// Wie oft jemand Bildschirmlagen wollte.
  int projections = 0;

  /// Was in der Karte liegt, und welche Bilder sie kennt.
  final Map<String, MapOverlay> overlays = <String, MapOverlay>{};
  final Set<String> images = <String>{};
  int overlayCalls = 0;

  @override
  void registerOverlayImages(List<MapOverlayImage> images) => this.images
      .addAll(<String>[for (final MapOverlayImage i in images) i.styleId]);

  @override
  void setOverlay(MapOverlay overlay) {
    overlayCalls++;
    overlays[overlay.id] = overlay;
  }

  @override
  void removeOverlay(String overlayId) => overlays.remove(overlayId);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => widget.harness.events.add('map-tap'),
    child: ColoredBox(
      color: context.factColors.mapBg,
      child: const SizedBox.expand(),
    ),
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
